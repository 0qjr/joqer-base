local ACCOUNTS = { cash = true, bank = true }

local function decode(value)
    if not value or value == '' then return nil end
    local ok, result = pcall(json.decode, value)
    return ok and result or nil
end

local function fromRow(row)
    return {
        id = row.id,
        firstname = row.firstname,
        lastname = row.lastname,
        birthdate = row.birthdate,
        sex = row.sex,
        position = decode(row.position),
        cash = row.cash,
        bank = row.bank,
        appearance = decode(row.appearance),
        hunger = row.hunger,
        thirst = row.thirst,
        isDead = row.is_dead == 1 or row.is_dead == true,
        inventory = decode(row.inventory) or {},
        meta = decode(row.meta) or {}
    }
end

function Joqer.GetCharacter(src)
    local player = Joqer.Players[src]
    return player and player.character
end

function Joqer.LoadCharacter(src, charId, anyAccount)
    local player = Joqer.Players[src]
    if not player or player.character or Joqer.GetPlayerByCharId(charId) then return nil end
    local row = MySQL.single.await('SELECT * FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not row or (row.license ~= player.license and not anyAccount) or player.character or Joqer.Players[src] ~= player then return nil end
    player.character = fromRow(row)
    TriggerEvent('joqer:core:characterLoaded', src, player.character)
    TriggerClientEvent('joqer:core:characterLoaded', src, player.character)
    return player.character
end

local function cleanName(value)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('^%s+', ''):gsub('%s+$', '')
    local length = utf8.len(value)
    if not length or length < 2 or length > 32 then return nil end
    return value
end

function Joqer.CreateCharacter(src, data)
    local player = Joqer.Players[src]
    if not player then return nil, 'no_player' end
    if player.character then return nil, 'exists' end
    if not Joqer.Personnages.CanCreate(Joqer.Personnages.List(player.license)) then return nil, 'slots' end
    if type(data) ~= 'table' then return nil, 'invalid' end
    local firstname, lastname = cleanName(data.firstname), cleanName(data.lastname)
    if not firstname or not lastname then return nil, 'invalid_name' end
    local birthdate = type(data.birthdate) == 'string' and data.birthdate or ''
    if not birthdate:match('^%d%d/%d%d/%d%d%d%d$') and not birthdate:match('^%d%d%d%d%-%d%d%-%d%d$') then
        return nil, 'invalid_birthdate'
    end
    local sex = data.sex == 'f' and 'f' or 'm'
    local appearance = type(data.appearance) == 'table' and json.encode(data.appearance) or nil
    local id = MySQL.insert.await('INSERT INTO `joqer_characters` (`license`, `firstname`, `lastname`, `birthdate`, `sex`, `cash`, `bank`, `appearance`, `inventory`, `meta`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        player.license, firstname, lastname, birthdate, sex,
        JoqerConfig.StartMoney.cash, JoqerConfig.StartMoney.bank, appearance, '{}', '{}'
    })
    return id and Joqer.LoadCharacter(src, id)
end

function Joqer.SaveCharacter(src)
    local player = Joqer.Players[src]
    local character = player and player.character
    if not character then return false end
    TriggerEvent('joqer:core:beforeSave', src, character)
    local ped = GetPlayerPed(tostring(src))
    if character.exterieur then
        character.position = character.exterieur
    elseif ped and ped ~= 0 then
        local coords = GetEntityCoords(ped)
        if coords.x ~= 0.0 or coords.y ~= 0.0 then
            character.position = { x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(ped) }
        end
    end
    MySQL.update.await('UPDATE `joqer_characters` SET `position` = ?, `cash` = ?, `bank` = ?, `appearance` = ?, `hunger` = ?, `thirst` = ?, `is_dead` = ?, `inventory` = ?, `meta` = ? WHERE `id` = ?', {
        character.position and json.encode(character.position) or nil,
        character.cash, character.bank,
        character.appearance and json.encode(character.appearance) or nil,
        character.hunger, character.thirst, character.isDead and 1 or 0,
        json.encode(character.inventory or {}), json.encode(character.meta or {}),
        character.id
    })
    return true
end

function Joqer.SaveAll()
    for src in pairs(Joqer.Players) do
        Joqer.SaveCharacter(src)
    end
end

local function syncMoney(src)
    local character = Joqer.GetCharacter(src)
    if not character then return end
    local money = { cash = character.cash, bank = character.bank }
    TriggerEvent('joqer:core:money', src, money)
    TriggerClientEvent('joqer:core:money', src, money)
end

local function cleanAmount(amount)
    amount = math.floor(tonumber(amount) or -1)
    if amount < 0 then return nil end
    return amount
end

function Joqer.GetMoney(src, account)
    local character = Joqer.GetCharacter(src)
    if not character or not ACCOUNTS[account] then return 0 end
    return character[account]
end

function Joqer.SetMoney(src, account, amount)
    local character = Joqer.GetCharacter(src)
    amount = cleanAmount(amount)
    if not character or not ACCOUNTS[account] or not amount then return false end
    if account == 'bank' and not Joqer.Banque.SetMainBalance(src, character, amount) then return false end
    character[account] = amount
    syncMoney(src)
    return true
end

function Joqer.AddMoney(src, account, amount)
    amount = cleanAmount(amount)
    if not amount then return false end
    return Joqer.SetMoney(src, account, Joqer.GetMoney(src, account) + amount)
end

function Joqer.RemoveMoney(src, account, amount)
    amount = cleanAmount(amount)
    if not amount or Joqer.GetMoney(src, account) < amount then return false end
    return Joqer.SetMoney(src, account, Joqer.GetMoney(src, account) - amount)
end

CreateThread(function()
    while true do
        Wait(JoqerConfig.SaveIntervalMs)
        Joqer.SaveAll()
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        Joqer.SaveAll()
    end
end)

local CRASH_WINDOW_SECONDS = 180
local CRASH_LIMIT = 2
local loadedAt = {}

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    loadedAt[src] = os.time()
    if (character.meta.plantages or 0) < CRASH_LIMIT then return end
    character.meta.plantages = nil
    local spawn = JoqerConfig.Spawn
    character.position = { x = spawn.x, y = spawn.y, z = spawn.z, h = spawn.w or spawn.h or 0.0 }
    Joqer.Log('core', '%s : replacé au point de départ après %d plantages de suite', src, CRASH_LIMIT)
    SetTimeout(20000, function()
        if Joqer.GetCharacter(src) == character then
            Joqer.Notify(src, '~o~Votre jeu plantait à votre ancienne position : vous êtes revenu au point de départ.', nil, 12000)
        end
    end)
end)

AddEventHandler('joqer:core:playerDropped', function(src, player, reason)
    local character, since = player.character, loadedAt[src]
    loadedAt[src] = nil
    if not character or not since then return end
    local crashed = tostring(reason):lower():find('crash', 1, true) and os.time() - since < CRASH_WINDOW_SECONDS
    character.meta.plantages = crashed and (character.meta.plantages or 0) + 1 or nil
end)
