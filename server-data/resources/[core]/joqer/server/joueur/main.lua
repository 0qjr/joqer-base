Joqer.Joueur = {}

local NEEDS = { hunger = true, thirst = true }
local MAX_SKIN_LENGTH = 30000
local MAX_TRAITS_LENGTH = 4000
local NATIONALITY_MAX_LENGTH = 64

local spawned = {}
local creating = {}
local deathAt = {}
local respawnAllowed = {}
local lastEmsCall = {}
local deadOnLeave = {}
local editing = {}
local lastDeath = {}

local function clamp(value)
    return math.max(0.0, math.min(100.0, value + 0.0))
end

local function syncState(src, character)
    local state = Player(src).state
    state:set('hunger', character.hunger, true)
    state:set('thirst', character.thirst, true)
    state:set('isDead', character.isDead == true, true)
end

function Joqer.Joueur.GetNeed(src, need)
    local character = Joqer.GetCharacter(src)
    if not character or not NEEDS[need] then return nil end
    return character[need]
end

function Joqer.Joueur.SetNeed(src, need, value)
    local character = Joqer.GetCharacter(src)
    value = tonumber(value)
    if not character or not NEEDS[need] or not value then return false end
    character[need] = clamp(value)
    syncState(src, character)
    return true
end

function Joqer.Joueur.AddNeed(src, need, amount)
    local current = Joqer.Joueur.GetNeed(src, need)
    amount = tonumber(amount)
    if not current or not amount then return false end
    return Joqer.Joueur.SetNeed(src, need, current + amount)
end

function Joqer.Joueur.IsDead(src)
    local character = Joqer.GetCharacter(src)
    return character ~= nil and character.isDead == true
end

local function revive(src, position)
    local character = Joqer.GetCharacter(src)
    if not character or not character.isDead then return false end
    character.isDead = false
    deathAt[src] = nil
    respawnAllowed[src] = nil
    lastEmsCall[src] = nil
    syncState(src, character)
    TriggerClientEvent('joqer:joueur:revive', src, position)
    Joqer.SaveCharacter(src)
    return true
end

function Joqer.Joueur.Revive(src)
    return revive(src)
end

function Joqer.Joueur.Heal(src)
    local character = Joqer.GetCharacter(src)
    if not character or character.isDead then return false end
    TriggerClientEvent('joqer:joueur:heal', src)
    return true
end

function Joqer.Joueur.GetLastDeath(src)
    return lastDeath[src]
end

function Joqer.Joueur.OpenEditor(src)
    local character = Joqer.GetCharacter(src)
    if not spawned[src] or not character or character.isDead then return false end
    editing[src] = true
    TriggerClientEvent('joqer:joueur:openEditor', src)
    return true
end

function Joqer.Joueur.SetPed(src, model, permanent)
    local character = Joqer.GetCharacter(src)
    if not character or Joqer.TriggerClientCallback(src, 'joqer:joueur:isPedModel', model) ~= true then return false end
    if permanent then
        character.appearance = type(character.appearance) == 'table' and character.appearance or {}
        character.appearance.model = model
        Joqer.SaveCharacter(src)
    end
    TriggerClientEvent('joqer:joueur:setPed', src, model)
    return true
end

local function keepClothes(skin, previous)
    previous = type(previous) == 'table' and previous or {}
    skin.drawables = type(skin.drawables) == 'table' and skin.drawables or {}
    skin.props = type(skin.props) == 'table' and skin.props or {}
    local categories = { decals = true }
    for _, slot in ipairs(JoqerConfig.Inventaire.Clothes) do
        if slot.category then categories[slot.category] = true end
    end
    for category in pairs(categories) do
        skin.drawables[category] = (previous.drawables or {})[category]
        skin.props[category] = (previous.props or {})[category]
    end
end

Joqer.RegisterCallback('joqer:joueur:saveSkin', function(src, skin)
    local character = Joqer.GetCharacter(src)
    if not editing[src] or not character then return false end
    editing[src] = nil
    if type(skin) ~= 'table' or #json.encode(skin) > MAX_SKIN_LENGTH then return false end
    character.appearance = type(character.appearance) == 'table' and character.appearance or {}
    keepClothes(skin, character.appearance.skin)
    character.appearance.skin = skin
    Joqer.SaveCharacter(src)
    return skin
end)

RegisterNetEvent('joqer:joueur:closeEditor', function()
    editing[source] = nil
end)

local function cleanText(value, max)
    if type(value) ~= 'string' or not utf8.len(value) then return nil end
    value = value:gsub('%c', ''):match('^%s*(.-)%s*$')
    if value == '' then return nil end
    if utf8.len(value) > max then
        value = value:sub(1, utf8.offset(value, max + 1) - 1)
    end
    return value
end

local function giveStarterKit(src)
    if Joqer.Inventaire and Joqer.Inventaire.AddItem then
        for _, entry in ipairs(JoqerConfig.Joueur.StarterItems) do
            if not Joqer.Inventaire.AddItem(src, entry.item, entry.count) then
                Joqer.Log('joueur', 'kit de départ : %s x%d non remis à %s', entry.item, entry.count, src)
            end
        end
    end
    Joqer.Notify(src, ('Kit de départ reçu : %d $ et quelques affaires.'):format(JoqerConfig.StartMoney.cash), 'success', 8000)
end

function Joqer.Joueur.Enter(src, charId, anyAccount)
    local character = Joqer.LoadCharacter(src, charId, anyAccount)
    if not character then return nil end
    creating[src] = nil
    spawned[src] = true
    SetPlayerRoutingBucket(tostring(src), 0)
    syncState(src, character)
    TriggerClientEvent('joqer:joueur:enter', src, character)
    return character
end

Joqer.RegisterCallback('joqer:joueur:select', function(src)
    local player = Joqer.GetPlayer(src)
    if not player or spawned[src] then return nil end
    local list, slots = Joqer.Personnages.List(player.license)
    if player.character or spawned[src] then return nil end
    if #list == 1 and slots == 1 and not list[1].locked and JoqerConfig.Personnages.ChoixAutomatique then
        return Joqer.Joueur.Enter(src, list[1].id) and { entered = true } or nil
    end
    SetPlayerRoutingBucket(tostring(src), src)
    return { choose = true }
end)

Joqer.RegisterCallback('joqer:joueur:characters', function(src)
    local player = Joqer.GetPlayer(src)
    if not player then return { characters = {}, canCreate = false } end
    local list, slots = Joqer.Personnages.List(player.license)
    local current, characters = player.character and player.character.id, {}
    for index, entry in ipairs(list) do
        characters[index] = {
            id = entry.id, firstName = entry.firstname, lastName = entry.lastname, mugshot = entry.mugshot, loaded = entry.id == current,
            locked = entry.locked, playtime = ('%d h'):format(entry.playtime // 60)
        }
    end
    return { characters = characters, canCreate = Joqer.Personnages.CanCreate(list, slots) }
end)

local function ownCharacter(src, charId)
    local player = Joqer.GetPlayer(src)
    for _, entry in ipairs(player and Joqer.Personnages.List(player.license) or {}) do
        if entry.id == charId then return entry end
    end
    return nil
end

Joqer.RegisterCallback('joqer:joueur:play', function(src, charId)
    local entry = ownCharacter(src, math.tointeger(tonumber(charId)))
    if not entry then return false end
    if entry.locked then
        Joqer.Notify(src, entry.staffLocked and '~r~Ce personnage est verrouillé par le staff.' or '~r~Personnage verrouillé : votre offre ne permet plus de le jouer.', nil, 7000)
        return false
    end
    local current = Joqer.GetCharacter(src)
    if current then
        if current.id == entry.id then return true end
        local refusal = Joqer.Personnages.SwitchRefusal(src)
        if refusal then
            Joqer.Notify(src, '~r~' .. refusal)
            return false
        end
        Joqer.Personnages.Unload(src, true)
    end
    if not Joqer.Joueur.Enter(src, entry.id) then return false end
    Joqer.Personnages.MarkSwitch(src)
    Joqer.Log('personnages', '%s : joue %s %s', src, entry.firstname, entry.lastname)
    return true
end)

Joqer.RegisterCallback('joqer:joueur:startCreate', function(src)
    local player = Joqer.GetPlayer(src)
    if not player or not Joqer.Personnages.CanCreate(Joqer.Personnages.List(player.license)) then return false end
    if player.character then
        local refusal = Joqer.Personnages.SwitchRefusal(src)
        if refusal then
            Joqer.Notify(src, '~r~' .. refusal)
            return false
        end
        Joqer.Personnages.Unload(src, true)
        Joqer.Personnages.MarkSwitch(src)
    end
    creating[src] = true
    SetPlayerRoutingBucket(tostring(src), src)
    return true
end)

RegisterNetEvent('joqer:joueur:deleteCharacter', function(charId)
    local src = source
    if not JoqerConfig.Personnages.SuppressionParJoueur then return Joqer.Notify(src, 'Demandez la suppression au staff.', 'error') end
    local entry = ownCharacter(src, math.tointeger(tonumber(charId)))
    local current = Joqer.GetCharacter(src)
    if not entry or entry.staffLocked then return end
    if current and current.id == entry.id then return Joqer.Notify(src, 'Changez d\'abord de personnage.', 'error') end
    if Joqer.Personnages.Delete(entry.id, src) then TriggerClientEvent('joqer:joueur:charactersChanged', src) end
end)

Joqer.RegisterCallback('joqer:joueur:create', function(src, data)
    if not creating[src] or type(data) ~= 'table' then return false end
    local sex = data.sexe == 'F' and 'f' or 'm'
    local firstname = cleanText(data.firstname, JoqerConfig.Joueur.NameMaxLength)
    local lastname = cleanText(data.lastname, JoqerConfig.Joueur.NameMaxLength)
    if not firstname or not lastname then
        Joqer.Notify(src, 'Nom et prénom obligatoires.', 'error', 6000)
        return false
    end
    if data.model ~= JoqerConfig.Joueur.Models[sex] or type(data.skin) ~= 'table' or #json.encode(data.skin) > MAX_SKIN_LENGTH then
        return false
    end
    local traits = type(data.medicTraits) == 'table' and #json.encode(data.medicTraits) <= MAX_TRAITS_LENGTH and data.medicTraits or nil
    local character = Joqer.CreateCharacter(src, {
        firstname = firstname,
        lastname = lastname,
        birthdate = cleanText(data.dateofbirth, 10),
        sex = sex,
        appearance = { model = data.model, skin = data.skin }
    })
    if not character then return false end
    character.meta.joueur = { nationality = cleanText(data.nationality, NATIONALITY_MAX_LENGTH), medicTraits = traits }
    Joqer.SaveCharacter(src)
    giveStarterKit(src)
    creating[src] = nil
    spawned[src] = true
    SetPlayerRoutingBucket(tostring(src), 0)
    syncState(src, character)
    Joqer.Log('joueur', '%s a créé %s %s', GetPlayerName(tostring(src)) or src, firstname, lastname)
    return { character = character }
end)

RegisterNetEvent('joqer:joueur:died', function(weapon, killer)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not spawned[src] or not character then return end
    killer = math.tointeger(tonumber(killer))
    lastDeath[src] = {
        at = os.time(),
        weapon = math.tointeger(tonumber(weapon)) or 0,
        killer = killer and killer ~= src and Joqer.GetPlayer(killer) and killer or nil
    }
    if not character.isDead then
        character.isDead = true
        syncState(src, character)
    end
    if deathAt[src] then return end
    local diedAt = deadOnLeave[character.id] or os.time()
    deadOnLeave[character.id] = nil
    deathAt[src] = diedAt
    respawnAllowed[src] = nil
    SetTimeout(JoqerConfig.Joueur.NoMedicRespawnSec * 1000, function()
        if deathAt[src] ~= diedAt or Joqer.Medecins.Available(src) then return end
        respawnAllowed[src] = true
        TriggerClientEvent('joqer:joueur:allowRespawn', src)
        Joqer.Notify(src, 'Aucun médecin en service : vous pouvez réapparaître.', 'warning')
    end)
end)

RegisterNetEvent('joqer:joueur:respawn', function()
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or not character.isDead or not deathAt[src] then return end
    local elapsed = os.time() - deathAt[src]
    if not respawnAllowed[src] and elapsed + 5 < JoqerConfig.Joueur.RespawnDelaySec then
        local left = JoqerConfig.Joueur.RespawnDelaySec - elapsed
        Joqer.Notify(src, ('Encore %d min %02d s avant de pouvoir réapparaître.'):format(left // 60, left % 60), 'warning', 5000)
        return
    end
    character.hunger = math.max(character.hunger, JoqerConfig.Joueur.RespawnNeeds + 0.0)
    character.thirst = math.max(character.thirst, JoqerConfig.Joueur.RespawnNeeds + 0.0)
    revive(src, JoqerConfig.Joueur.Hospital)
    local charId = character.id
    TriggerClientEvent('joqer:joueur:unfitToDrive', src, true)
    SetTimeout(JoqerConfig.Joueur.UnfitToDriveSec * 1000, function()
        local current = Joqer.GetCharacter(src)
        if current and current.id == charId then
            TriggerClientEvent('joqer:joueur:unfitToDrive', src, false)
        end
    end)
end)

RegisterNetEvent('joqer:joueur:callEms', function(details)
    local src = source
    local character = Joqer.GetCharacter(src)
    local now = os.time()
    if not character or not character.isDead or now - (lastEmsCall[src] or 0) < JoqerConfig.Joueur.EmsCallCooldownSec then return end
    lastEmsCall[src] = now
    if Joqer.Medecins.Call(src, details) then
        Joqer.Notify(src, 'Les secours sont prévenus.', 'success', 8000)
    else
        Joqer.Notify(src, 'Aucun secours n\'est en service.', 'warning', 8000)
    end
end)

AddEventHandler('joqer:core:playerDropped', function(src, player)
    local character = player and player.character
    if character and character.isDead and deathAt[src] then
        deadOnLeave[character.id] = deathAt[src]
    end
    spawned[src] = nil
    creating[src] = nil
    deathAt[src] = nil
    respawnAllowed[src] = nil
    lastEmsCall[src] = nil
    editing[src] = nil
    lastDeath[src] = nil
end)

CreateThread(function()
    while true do
        Wait(JoqerConfig.Joueur.NeedsTickMs)
        for src, player in pairs(Joqer.GetPlayers()) do
            local character = player.character
            if character and spawned[src] and not character.isDead then
                character.hunger = clamp(character.hunger - JoqerConfig.Joueur.HungerPerTick)
                character.thirst = clamp(character.thirst - JoqerConfig.Joueur.ThirstPerTick)
                syncState(src, character)
            end
        end
    end
end)
