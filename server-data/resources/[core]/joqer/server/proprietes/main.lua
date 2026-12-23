Joqer.Proprietes = Joqer.Proprietes or {}

local Config = JoqerConfig.Proprietes
local BUCKET_BASE = 20000
local INSIDE_REACH = 4.0
local EXIT_REACH = 6.0
local GARAGE_REACH = 7.0
local LEAVE_DISTANCE = 200.0
local BELL_SECONDS = 60
local DAY = 86400

local properties = {}
local inside = {}
local forced = {}
local bells = {}

local function decode(text)
    local ok, value = pcall(json.decode, type(text) == 'string' and text or 'null')
    return ok and type(value) == 'table' and value or nil
end

local function interiorOf(id)
    for _, interior in ipairs(JoqerConfig.Interieurs) do
        if interior.id == id then return interior end
    end
    return nil
end

function Joqer.Proprietes.Get(id)
    return properties[math.tointeger(tonumber(id)) or -1]
end

function Joqer.Proprietes.All()
    return properties
end

function Joqer.Proprietes.GarageName(id)
    return 'propriete-' .. id
end

local function isFree(property)
    return property.owner == nil and property.group == nil and not property.busy
end

local function isOwner(charId, property)
    if not charId then return false end
    if property.owner == charId then return true end
    return property.group ~= nil and Joqer.Jobs.HasPermission(property.group, charId, 'property.manage')
end

local function hasKey(charId, property)
    if not charId then return false end
    if isOwner(charId, property) or property.keys[charId] then return true end
    return property.group ~= nil and Joqer.Jobs.HasPermission(property.group, charId, 'property.access')
end
Joqer.Proprietes.HasKey = hasKey

local function charIdOf(src)
    local character = Joqer.GetCharacter(src)
    return character and character.id
end

local function isPoliceOpen(src, property)
    return (forced[property.id] or 0) > os.time() and Joqer.Jobs.Can(src, 'knowledge.police', true) ~= nil
end

local function publicView(property, src)
    local charId = charIdOf(src)
    return {
        id = property.id, name = property.name, interior = property.interior, entrance = property.entrance, garage = property.garage,
        price = property.price, rent = property.rent, free = isFree(property), locked = property.locked, rented = property.rented,
        owner = isOwner(charId, property), key = hasKey(charId, property), paidUntil = isOwner(charId, property) and property.rented and property.paidUntil or nil,
        back = isOwner(charId, property) and math.floor(property.paid * Config.RevendrePourcent / 100) or nil
    }
end

local function syncAll(src)
    if not Joqer.GetCharacter(src) then return end
    local list = {}
    for _, property in pairs(properties) do list[#list + 1] = publicView(property, src) end
    TriggerClientEvent('joqer:proprietes:all', src, list)
end

local function broadcast(property, removed)
    for src, player in pairs(Joqer.GetPlayers()) do
        if player.character then TriggerClientEvent('joqer:proprietes:set', src, property.id, not removed and publicView(property, src) or nil) end
    end
end

local function save(property)
    MySQL.update.await([[UPDATE `joqer_properties` SET `name` = ?, `interior` = ?, `entrance` = ?, `garage` = ?, `price` = ?, `rent` = ?, `owner_character_id` = ?, `owner_group_id` = ?,
        `rented` = ?, `paid_until` = ?, `paid_price` = ?, `locked` = ?, `agency_group_id` = ?, `slots` = ?, `weight` = ? WHERE `id` = ?]], {
        property.name, property.interior, json.encode(property.entrance), property.garage and json.encode(property.garage) or nil, property.price, property.rent, property.owner, property.group,
        property.rented and 1 or 0, property.paidUntil, property.paid, property.locked and 1 or 0, property.agency, property.slots, property.weight, property.id
    })
    broadcast(property)
end
Joqer.Proprietes.Save = save

local function nearDoor(src, property)
    if GetPlayerRoutingBucket(src) ~= 0 then return false end
    return #(GetEntityCoords(GetPlayerPed(src)) - vector3(property.entrance.x, property.entrance.y, property.entrance.z)) <= Config.Distance + 3.0
end

local function bucketOf(property)
    return BUCKET_BASE + property.id
end

local function enter(src, property, visit)
    local interior, character = interiorOf(property.interior), Joqer.GetCharacter(src)
    if not interior or not character then return end
    inside[src] = { id = property.id, visit = visit, since = os.time() }
    character.exterieur = { x = property.entrance.x, y = property.entrance.y, z = property.entrance.z, h = property.entrance.h }
    SetPlayerRoutingBucket(src, bucketOf(property))
    TriggerClientEvent('joqer:proprietes:enter', src, property.id, interior.id, visit)
end

local function leave(src, stay)
    local place = inside[src]
    if not place then return end
    inside[src] = nil
    local character, property = Joqer.GetCharacter(src), properties[place.id]
    local at = character and character.exterieur or property and property.entrance
    if character then character.exterieur = nil end
    if GetPlayerRoutingBucket(src) == BUCKET_BASE + place.id then SetPlayerRoutingBucket(src, 0) end
    TriggerClientEvent('joqer:proprietes:leave', src, not stay and at or nil)
end

local function occupants(property)
    local list = {}
    for src, place in pairs(inside) do
        if place.id == property.id then list[#list + 1] = src end
    end
    return list
end

local function tell(charId, text)
    local src = Joqer.Jobs.SourceOf(charId)
    if src then Joqer.Notify(src, text, nil, 8000) end
end

local function release(property)
    if property.busy then return end
    property.busy = true
    for _, src in ipairs(occupants(property)) do leave(src) end
    local key = 'property-' .. property.id
    if Joqer.Coffres.Exists(key) then Joqer.Coffres.Rename(key, ('archive-%d-%d'):format(property.id, os.time()), true) end
    MySQL.update.await('DELETE FROM `joqer_property_keys` WHERE `property_id` = ?', { property.id })
    MySQL.update.await('UPDATE `joqer_vehicles` SET `garage` = ? WHERE `garage` = ?', { JoqerConfig.Vehicules.Garages[1].name, Joqer.Proprietes.GarageName(property.id) })
    property.owner, property.group, property.rented, property.paidUntil, property.paid, property.locked, property.keys, property.busy = nil, nil, false, 0, 0, true, {}, nil
    save(property)
end
Joqer.Proprietes.Release = release

local function countOf(charId)
    local count = 0
    for _, property in pairs(properties) do
        if property.owner == charId then count = count + 1 end
    end
    return count
end

local function charge(charId, groupId, amount, reference)
    if amount <= 0 then return true end
    local account = groupId and Joqer.Banque.EnsureGroup(groupId)[1] or charId and Joqer.Banque.Default(charId)
    if not account or Joqer.Banque.LockReason(account) then return false end
    local balance = Joqer.Banque.Debit(account.id, amount)
    if not balance then return false end
    Joqer.Banque.AddTransaction(account.id, 'withdraw', amount, balance, 'Immobilier', reference)
    return true
end

local function payAgency(property, amount)
    local part = math.floor(amount * Config.CommissionPourcent / 100)
    local account = part > 0 and property.agency and Joqer.Groupes.Get(property.agency) and Joqer.Banque.EnsureGroup(property.agency)[1]
    if not account then return end
    local balance = Joqer.Banque.Credit(account.id, part)
    if balance then Joqer.Banque.AddTransaction(account.id, 'deposit', part, balance, property.name, 'commission') end
end

local function acquire(src, property, mode, groupId)
    local charId = charIdOf(src)
    if not charId or not isFree(property) then return Joqer.Notify(src, '~r~Cette propriété n\'est plus disponible.') end
    local group = groupId and Joqer.Groupes.Get(groupId)
    if groupId and (not group or not Joqer.Jobs.HasPermission(group.id, charId, 'property.manage')) then return end
    if not group and countOf(charId) >= Config.Maximum then return Joqer.Notify(src, ('~r~Vous avez déjà %d propriétés, c\'est le maximum.'):format(Config.Maximum)) end
    local amount = mode == 'rent' and property.rent or property.price
    if amount <= 0 then return end
    property.owner, property.group = not group and charId or nil, group and group.id or nil
    if not charge(charId, group and group.id, amount, ('%s %s'):format(mode == 'rent' and 'Loyer' or 'Achat', property.name)) then
        property.owner, property.group = nil, nil
        return Joqer.Notify(src, ('~r~Il manque de l\'argent sur le compte : %d$.'):format(amount))
    end
    property.rented, property.paidUntil, property.paid, property.locked = mode == 'rent', mode == 'rent' and os.time() + Config.LoyerJours * DAY or 0, mode == 'buy' and amount or 0, true
    save(property)
    payAgency(property, amount)
    Joqer.Notify(src, mode == 'rent' and ('~g~Vous louez %s pour %d$ tous les %d jours.'):format(property.name, amount, Config.LoyerJours) or ('~g~%s est à vous.'):format(property.name), nil, 8000)
    Joqer.Log('proprietes', '%s : %s la propriété #%d \'%s\' pour %d$%s', src, mode == 'rent' and 'loue' or 'achète', property.id, property.name, amount, group and (' (groupe #%d)'):format(group.id) or '')
end

local function sell(src, property)
    local back = not property.rented and math.floor(property.paid * Config.RevendrePourcent / 100) or 0
    local charId, groupId, rented = property.owner, property.group, property.rented
    release(property)
    if back > 0 then
        local account = groupId and Joqer.Banque.EnsureGroup(groupId)[1] or Joqer.Banque.Default(charId)
        local balance = account and Joqer.Banque.Credit(account.id, back)
        if balance then Joqer.Banque.AddTransaction(account.id, 'deposit', back, balance, 'Immobilier', 'Vente ' .. property.name) end
    end
    Joqer.Notify(src, rented and ('Location de %s terminée.'):format(property.name) or ('~g~%s vendue : +%d$.'):format(property.name, back), nil, 8000)
    Joqer.Log('proprietes', '%s : %s la propriété #%d (+%d$)', src, rented and 'quitte' or 'revend', property.id, back)
end

local function setLocked(property, locked)
    property.locked = locked
    MySQL.update('UPDATE `joqer_properties` SET `locked` = ? WHERE `id` = ?', { locked and 1 or 0, property.id })
    broadcast(property)
end

local DOOR = {}

function DOOR.enter(src, property, charId)
    if isFree(property) then return enter(src, property, true) end
    if property.locked and not hasKey(charId, property) and not isPoliceOpen(src, property) then return Joqer.Notify(src, '~r~C\'est fermé à clé.') end
    enter(src, property, false)
end

function DOOR.visit(src, property)
    if isFree(property) then enter(src, property, true) end
end

function DOOR.buy(src, property) acquire(src, property, 'buy') end
function DOOR.rent(src, property) acquire(src, property, 'rent') end
function DOOR.buyGroup(src, property, _, groupId) acquire(src, property, 'buy', groupId) end
function DOOR.rentGroup(src, property, _, groupId) acquire(src, property, 'rent', groupId) end

function DOOR.lock(src, property, charId)
    if not hasKey(charId, property) then return end
    setLocked(property, not property.locked)
    Joqer.Notify(src, property.locked and '~r~Porte verrouillée.' or '~g~Porte déverrouillée.')
end

function DOOR.bell(src, property, charId)
    if isFree(property) or not Joqer.Dispatch.Cooldown(src, 'sonnette', 10) then return end
    bells[property.id] = bells[property.id] or {}
    bells[property.id][src] = os.time()
    local heard = false
    for _, target in ipairs(occupants(property)) do
        heard = true
        Joqer.Notify(target, ('On sonne à la porte : %s.'):format(Joqer.Jobs.CharacterName(charId) or 'quelqu\'un'), nil, 8000)
        TriggerClientEvent('joqer:proprietes:bell', target)
    end
    Joqer.Notify(src, heard and 'Vous avez sonné.' or 'Personne ne semble répondre.')
end

function DOOR.force(src, property)
    if isFree(property) or not Joqer.Jobs.Can(src, 'knowledge.police', true) then return end
    Joqer.Action(src, Config.ForcerMs, { label = 'Vous forcez la porte...', canCancel = true, anim = { dict = 'missheistfbi3b_ig7', clip = 'lift_fibagent_loop', flag = 1 } }, function(player)
        return nearDoor(player, property) and Joqer.Jobs.Can(player, 'knowledge.police', true) ~= nil
    end, function(player)
        forced[property.id] = os.time() + Config.ForceeMinutes * 60
        setLocked(property, false)
        Joqer.Notify(player, ('~g~Porte forcée. Accès au coffre pendant %d minutes.'):format(Config.ForceeMinutes), nil, 8000)
        tell(property.owner, ('~r~La porte de %s a été forcée.'):format(property.name))
        Joqer.Log('proprietes', '%s : force la porte de la propriété #%d (police)', player, property.id)
    end)
end

RegisterNetEvent('joqer:proprietes:door', function(id, action, value)
    local src = source
    local property, charId = Joqer.Proprietes.Get(id), charIdOf(src)
    local run = type(action) == 'string' and DOOR[action]
    if not property or not charId or not run or inside[src] or Joqer.Joueur.IsDead(src) or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 or not nearDoor(src, property) then return end
    run(src, property, charId, value)
end)

local function insideOf(src, point, reach)
    local place = inside[src]
    local property = place and properties[place.id]
    if not property or GetPlayerRoutingBucket(src) ~= bucketOf(property) then return nil end
    if point and #(GetEntityCoords(GetPlayerPed(src)) - vector3(point[1], point[2], point[3])) > (reach or INSIDE_REACH) then return nil end
    return property, place.visit
end

RegisterNetEvent('joqer:proprietes:exit', function()
    local src = source
    local property = insideOf(src)
    local interior = property and interiorOf(property.interior)
    if interior and insideOf(src, { interior.x, interior.y, interior.z }, EXIT_REACH) then leave(src) end
end)

RegisterNetEvent('joqer:proprietes:answer', function(target)
    local src = source
    target = math.tointeger(tonumber(target)) or -1
    local property, visit = insideOf(src)
    local rung = property and bells[property.id] and bells[property.id][target]
    if visit or not rung or os.time() - rung > BELL_SECONDS or inside[target] or not Joqer.GetCharacter(target) then return end
    if not hasKey(charIdOf(src), property) then return Joqer.Notify(src, '~r~Vous n\'avez pas les clés.') end
    if not nearDoor(target, property) then return Joqer.Notify(src, 'La personne n\'est plus devant la porte.') end
    bells[property.id][target] = nil
    enter(target, property, false)
end)

RegisterNetEvent('joqer:proprietes:chest', function()
    local src = source
    local property = insideOf(src)
    local interior = property and interiorOf(property.interior)
    if not interior or not interior.coffre then return end
    local function allowed(player)
        local at, visit = insideOf(player, interior.coffre)
        return at == property and not visit and (hasKey(charIdOf(player), property) or isPoliceOpen(player, property) or Joqer.Admin.HasBypass(player))
    end
    if not allowed(src) then return Joqer.Notify(src, '~r~Vous n\'avez pas accès à ce coffre.') end
    local size = JoqerConfig.Coffres.Propriete
    Joqer.Coffres.Open(src, 'property-' .. property.id, { kind = 'property', label = property.name, slots = property.slots or size.slots, poids = property.weight or size.poids, check = allowed })
end)

local function atWardrobe(src)
    local property = insideOf(src)
    local interior = property and interiorOf(property.interior)
    local point = interior and interior.garderobe
    local at, visit = nil, true
    if point then at, visit = insideOf(src, point) end
    local charId = charIdOf(src)
    return at and not visit and charId and hasKey(charId, at) and charId or nil
end

Joqer.RegisterCallback('joqer:proprietes:outfits', function(src)
    local charId = atWardrobe(src)
    if not charId then return nil end
    local list = {}
    for _, outfit in ipairs(Joqer.Tenues.List('joueur', charId, Joqer.Tenues.ModelOf(src))) do list[#list + 1] = { id = outfit.id, name = outfit.name } end
    return list
end)

RegisterNetEvent('joqer:proprietes:outfit', function(action, value)
    local src = source
    local charId = atWardrobe(src)
    if not charId or not Joqer.Dispatch.Cooldown(src, 'garderobe', 1) then return end
    if action == 'save' then
        if #Joqer.Tenues.List('joueur', charId) >= Config.TenuesMaximum then return Joqer.Notify(src, ('~r~%d tenues au maximum.'):format(Config.TenuesMaximum)) end
        local outfit = Joqer.Tenues.Save(src, value, 'joueur', charId)
        return Joqer.Notify(src, outfit and ('~g~Tenue « %s » rangée.'):format(outfit.name) or '~r~Tenue non enregistrée : habillez-vous d\'abord.')
    end
    local outfit = Joqer.Tenues.Get(math.tointeger(tonumber(value)) or -1)
    if not outfit or outfit.kind ~= 'joueur' or outfit.ref ~= charId then return end
    if action == 'delete' then
        Joqer.Tenues.Delete(outfit.id)
    elseif action == 'wear' and Joqer.Tenues.Wear(src, outfit.id) then
        Joqer.Notify(src, ('~g~Tenue enfilée : %s'):format(outfit.name))
    end
end)

RegisterNetEvent('joqer:proprietes:garage', function(id)
    local src = source
    local property = Joqer.Proprietes.Get(id)
    if not property or not property.garage or inside[src] or GetPlayerRoutingBucket(src) ~= 0 then return end
    if not hasKey(charIdOf(src), property) then return Joqer.Notify(src, '~r~Vous n\'avez pas les clés.') end
    local at = property.garage
    local coords = vector3(at.x, at.y, at.z)
    if #(GetEntityCoords(GetPlayerPed(src)) - coords) > GARAGE_REACH then return end
    Joqer.Vehicules.OpenGarage(src, { key = Joqer.Proprietes.GarageName(property.id), name = property.name, coords = coords, reach = GARAGE_REACH, routing = 0, spawn = vector4(at.x, at.y, at.z, at.h) })
end)

local MANAGE = {}

function MANAGE.sell(src, property) sell(src, property) end

function MANAGE.giveKey(src, property)
    local target = Joqer.NearestPlayer(src, 4.0)
    local charId = target and charIdOf(target)
    if not charId then return Joqer.Notify(src, '~r~Personne à côté de vous.') end
    if hasKey(charId, property) then return Joqer.Notify(src, '~o~Cette personne a déjà les clés.') end
    local count = 0
    for _ in pairs(property.keys) do count = count + 1 end
    if count >= Config.ClesMaximum then return Joqer.Notify(src, ('~r~%d doubles au maximum.'):format(Config.ClesMaximum)) end
    property.keys[charId] = true
    MySQL.insert('INSERT IGNORE INTO `joqer_property_keys` (`property_id`, `character_id`) VALUES (?, ?)', { property.id, charId })
    broadcast(property)
    Joqer.Notify(src, ('~g~Clés données à %s.'):format(Joqer.Jobs.CharacterName(charId)))
    Joqer.Notify(target, ('~g~Vous avez reçu les clés de %s.'):format(property.name))
    Joqer.Log('proprietes', '%s : donne les clés de la propriété #%d au personnage #%d', src, property.id, charId)
end

function MANAGE.takeKey(src, property, value)
    local charId = math.tointeger(tonumber(value))
    if not charId or not property.keys[charId] then return end
    property.keys[charId] = nil
    MySQL.update('DELETE FROM `joqer_property_keys` WHERE `property_id` = ? AND `character_id` = ?', { property.id, charId })
    broadcast(property)
    Joqer.Log('proprietes', '%s : retire les clés de la propriété #%d au personnage #%d', src, property.id, charId)
end

function MANAGE.transfer(src, property)
    if property.rented then return Joqer.Notify(src, '~r~Une location ne se cède pas.') end
    local target = Joqer.NearestPlayer(src, 4.0)
    local charId = target and charIdOf(target)
    if not charId then return Joqer.Notify(src, '~r~Personne à côté de vous.') end
    if countOf(charId) >= Config.Maximum then return Joqer.Notify(src, '~r~Cette personne a déjà trop de propriétés.') end
    if not Joqer.TriggerClientCallback(target, 'joqer:proprietes:confirm', ('%s veut vous donner la propriété « %s ». Accepter ?'):format(Joqer.Jobs.CharacterName(charIdOf(src)), property.name)) then
        return Joqer.Notify(src, 'Proposition refusée.')
    end
    if not isOwner(charIdOf(src), property) or property.rented then return end
    property.owner, property.group = charId, nil
    save(property)
    Joqer.Notify(src, ('~g~%s cédée.'):format(property.name))
    Joqer.Log('proprietes', '%s : cède la propriété #%d au personnage #%d', src, property.id, charId)
end

RegisterNetEvent('joqer:proprietes:manage', function(id, action, value)
    local src = source
    local property = Joqer.Proprietes.Get(id)
    local run = type(action) == 'string' and MANAGE[action]
    if not property or property.busy or not run or not isOwner(charIdOf(src), property) or not Joqer.Dispatch.Cooldown(src, 'propriete', 1) then return end
    run(src, property, value)
end)

Joqer.RegisterCallback('joqer:proprietes:keys', function(src, id)
    local property = Joqer.Proprietes.Get(id)
    if not property or not (isOwner(charIdOf(src), property) or Joqer.HasGroup(src, 'admin')) then return nil end
    local list = {}
    for charId in pairs(property.keys) do list[#list + 1] = { charId = charId, name = Joqer.Jobs.CharacterName(charId) } end
    return list
end)

Joqer.RegisterCallback('joqer:proprietes:visitors', function(src)
    local property = insideOf(src)
    local list = {}
    for target, at in pairs(property and bells[property.id] or {}) do
        if os.time() - at <= BELL_SECONDS and Joqer.GetCharacter(target) and nearDoor(target, property) then list[#list + 1] = { id = target, name = Joqer.Jobs.CharacterName(charIdOf(target)) } end
    end
    return list
end)

Joqer.RegisterCallback('joqer:proprietes:groups', function(src)
    local list = {}
    for id in pairs(charIdOf(src) and Joqer.Jobs.JobsWith(charIdOf(src), 'property.manage') or {}) do list[#list + 1] = { id = id, name = Joqer.Groupes.Get(id).name } end
    return list
end)

function Joqer.Proprietes.Create(data)
    if not interiorOf(data.interior) then return nil end
    local id = MySQL.insert.await('INSERT INTO `joqer_properties` (`name`, `interior`, `entrance`, `price`, `rent`, `agency_group_id`, `created_by`) VALUES (?, ?, ?, ?, ?, ?, ?)', { data.name, data.interior, json.encode(data.entrance), data.price, data.rent, data.agency, data.author })
    if not id then return nil end
    properties[id] = { id = id, name = data.name, interior = data.interior, entrance = data.entrance, price = data.price, rent = data.rent, rented = false, paidUntil = 0, paid = 0, locked = true, agency = data.agency, keys = {} }
    broadcast(properties[id])
    return properties[id]
end

function Joqer.Proprietes.Delete(property)
    release(property)
    properties[property.id] = nil
    MySQL.update.await('DELETE FROM `joqer_properties` WHERE `id` = ?', { property.id })
    broadcast(property, true)
end

function Joqer.Proprietes.StaffEnter(src, property)
    if inside[src] then leave(src, true) end
    enter(src, property, false)
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_properties` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `name` VARCHAR(64) NOT NULL,
        `interior` VARCHAR(32) NOT NULL,
        `entrance` VARCHAR(160) NOT NULL,
        `garage` VARCHAR(160) NULL DEFAULT NULL,
        `price` INT NOT NULL DEFAULT 0,
        `rent` INT NOT NULL DEFAULT 0,
        `owner_character_id` INT UNSIGNED NULL DEFAULT NULL,
        `owner_group_id` INT UNSIGNED NULL DEFAULT NULL,
        `rented` TINYINT(1) NOT NULL DEFAULT 0,
        `paid_until` INT NOT NULL DEFAULT 0,
        `paid_price` INT NOT NULL DEFAULT 0,
        `locked` TINYINT(1) NOT NULL DEFAULT 1,
        `agency_group_id` INT UNSIGNED NULL DEFAULT NULL,
        `slots` INT NULL DEFAULT NULL,
        `weight` DOUBLE NULL DEFAULT NULL,
        `created_by` INT UNSIGNED NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `owner_character_id` (`owner_character_id`),
        CONSTRAINT `fk_properties_character` FOREIGN KEY (`owner_character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE SET NULL,
        CONSTRAINT `fk_properties_group` FOREIGN KEY (`owner_group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE SET NULL
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_property_keys` (
        `property_id` INT UNSIGNED NOT NULL,
        `character_id` INT UNSIGNED NOT NULL,
        PRIMARY KEY (`property_id`, `character_id`),
        CONSTRAINT `fk_property_keys_property` FOREIGN KEY (`property_id`) REFERENCES `joqer_properties` (`id`) ON DELETE CASCADE,
        CONSTRAINT `fk_property_keys_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_properties`') or {}) do
        local entrance = decode(row.entrance)
        if entrance then
            properties[row.id] = {
                id = row.id, name = row.name, interior = row.interior, entrance = entrance, garage = decode(row.garage), price = row.price, rent = row.rent, owner = row.owner_character_id, group = row.owner_group_id,
                rented = Joqer.Jobs.Flag(row.rented), paidUntil = tonumber(row.paid_until) or 0, paid = tonumber(row.paid_price) or 0, locked = Joqer.Jobs.Flag(row.locked), agency = row.agency_group_id, slots = row.slots, weight = tonumber(row.weight), keys = {}
            }
        end
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_property_keys`') or {}) do
        if properties[row.property_id] then properties[row.property_id].keys[row.character_id] = true end
    end
    for src in pairs(Joqer.GetPlayers()) do syncAll(src) end
end)

AddEventHandler('joqer:core:characterLoaded', function(src) syncAll(src) end)
AddEventHandler('joqer:groupes:refreshed', function(groupId)
    for _, property in pairs(properties) do
        if property.group == groupId then broadcast(property) end
    end
end)

AddEventHandler('joqer:core:playerDropped', function(src) inside[src] = nil end)

CreateThread(function()
    while true do
        Wait(3000)
        for src, place in pairs(inside) do
            local property = properties[place.id]
            local interior = property and interiorOf(property.interior)
            local ped = GetPlayerPed(src)
            if not interior or not Joqer.GetCharacter(src) then
                leave(src)
            elseif ped ~= 0 and os.time() - place.since > 10 and #(GetEntityCoords(ped) - vector3(interior.x, interior.y, interior.z)) > LEAVE_DISTANCE then
                leave(src, true)
            end
        end
    end
end)

function Joqer.Proprietes.CollectRents()
    local now = os.time()
    for _, property in pairs(properties) do
        if property.rented and not property.busy and not isFree(property) and property.paidUntil > 0 and now >= property.paidUntil then
            if charge(property.owner, property.group, property.rent, 'Loyer ' .. property.name) then
                property.paidUntil = math.max(property.paidUntil + Config.LoyerJours * DAY, now)
                save(property)
                payAgency(property, property.rent)
                tell(property.owner, ('Loyer de %s payé : -%d$.'):format(property.name, property.rent))
            elseif now >= property.paidUntil + Config.GraceJours * DAY then
                tell(property.owner, ('~r~Location de %s terminée : loyer impayé.'):format(property.name))
                Joqer.Log('proprietes', 'Location de la propriété #%d terminée : loyer impayé (personnage %s, groupe %s)', property.id, tostring(property.owner), tostring(property.group))
                release(property)
            else
                tell(property.owner, ('~o~Loyer de %s impayé : %d$ à prévoir sur votre compte.'):format(property.name, property.rent))
            end
        end
    end
end

CreateThread(function()
    while true do
        Wait(30 * 60000)
        Joqer.Proprietes.CollectRents()
    end
end)
