local Config = JoqerConfig.Persistance
local PLATE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789'
local PED_KEYS = { name = true, emote = true, weapon = true, alpha = true }

local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS `joqer_peds` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `model` VARCHAR(64) NOT NULL,
        `position` LONGTEXT NOT NULL,
        `character_id` INT UNSIGNED NULL DEFAULT NULL,
        `properties` LONGTEXT NULL DEFAULT NULL,
        `created_by` VARCHAR(64) NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_props` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `model` VARCHAR(64) NOT NULL,
        `position` LONGTEXT NOT NULL,
        `rotation` LONGTEXT NULL DEFAULT NULL,
        `character_id` INT UNSIGNED NULL DEFAULT NULL,
        `properties` LONGTEXT NULL DEFAULT NULL,
        `created_by` VARCHAR(64) NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]
}

local Peds = {}
local Props = {}

local function say(src, text)
    Joqer.Admin.Say(src, text)
end

local function decode(text)
    if type(text) ~= 'string' then return nil end
    local ok, value = pcall(json.decode, text)
    return ok and type(value) == 'table' and value or nil
end

local function cleanModel(model)
    model = type(model) == 'string' and model:lower() or nil
    return model and #model > 0 and #model <= 64 and model:match('^[%w_]+$') and model or nil
end

local function idOf(arg)
    return math.tointeger(tonumber(arg))
end

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

local function placeOf(src)
    local ped = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    return { x = coords.x, y = coords.y, z = coords.z, w = GetEntityHeading(ped), routing = GetPlayerRoutingBucket(src) }
end

local function goTo(src, position)
    local routing = math.tointeger(position.routing) or 0
    if GetPlayerRoutingBucket(src) ~= routing then SetPlayerRoutingBucket(src, routing) end
    Joqer.Admin.Teleport(src, position.x, position.y, position.z + 1.0)
end

local function licenseOf(src)
    local player = Joqer.GetPlayer(src)
    return player and player.license
end

local function characterExists(charId)
    return MySQL.scalar.await('SELECT 1 FROM `joqer_characters` WHERE `id` = ?', { charId }) ~= nil
end

local function savePed(ped)
    MySQL.update.await('UPDATE `joqer_peds` SET `model` = ?, `position` = ?, `character_id` = ?, `properties` = ? WHERE `id` = ?',
        { ped.modelName, json.encode(ped.position), ped.characterId, json.encode(ped.properties), ped.pedId })
    TriggerClientEvent('joqer:persistance:ped', -1, ped.pedId, ped)
end

local function saveProp(prop)
    MySQL.update.await('UPDATE `joqer_props` SET `model` = ?, `position` = ?, `rotation` = ?, `properties` = ? WHERE `id` = ?',
        { prop.modelName, json.encode(prop.position), json.encode(prop.rotation), json.encode(prop.properties), prop.propId })
    TriggerClientEvent('joqer:persistance:prop', -1, prop.propId, prop)
end

local function createProp(src, model, position, rotation, properties)
    local charId = Joqer.GetCharacter(src) and Joqer.GetCharacter(src).id or nil
    local id = MySQL.insert.await('INSERT INTO `joqer_props` (`model`, `position`, `rotation`, `character_id`, `properties`, `created_by`) VALUES (?, ?, ?, ?, ?, ?)',
        { model, json.encode(position), json.encode(rotation), charId, json.encode(properties), licenseOf(src) })
    if not id then return nil end
    local prop = { propId = id, modelName = model, characterId = charId, position = position, rotation = rotation, properties = properties }
    Props[id] = prop
    TriggerClientEvent('joqer:persistance:prop', -1, id, prop)
    return prop
end

local function removeProp(id)
    Props[id] = nil
    MySQL.update.await('DELETE FROM `joqer_props` WHERE `id` = ?', { id })
    TriggerClientEvent('joqer:persistance:prop', -1, id, nil)
end

local function pedById(src, arg)
    local ped = Peds[idOf(arg) or -1]
    if not ped then say(src, ('~r~Ped %s introuvable.'):format(tostring(arg))) end
    return ped
end

local function propById(src, arg)
    local prop = Props[idOf(arg) or -1]
    if not prop then say(src, ('~r~Prop %s introuvable.'):format(tostring(arg))) end
    return prop
end

local function vehicleRow(src, arg)
    local id = idOf(arg)
    local row = id and MySQL.single.await('SELECT `id`, `character_id`, `plate`, `model`, `props` FROM `joqer_vehicles` WHERE `id` = ?', { id })
    if not row then say(src, ('~r~Véhicule #%s introuvable.'):format(tostring(arg))) end
    return row
end

local function newPlate()
    while true do
        local chars = {}
        for i = 1, 8 do
            local index = math.random(1, #PLATE_CHARS)
            chars[i] = PLATE_CHARS:sub(index, index)
        end
        local plate = table.concat(chars)
        if not MySQL.scalar.await('SELECT 1 FROM `joqer_vehicles` WHERE `plate` = ?', { plate }) then return plate end
    end
end

local function vectorOf(args, from)
    local x, y, z = tonumber(args[from]), tonumber(args[from + 1]), tonumber(args[from + 2])
    return x and y and z and { x = x, y = y, z = z } or nil
end

Joqer.OnDatabaseReady(function()
    for _, statement in ipairs(SCHEMA) do
        MySQL.query.await(statement)
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_peds`') or {}) do
        Peds[row.id] = { pedId = row.id, modelName = row.model, characterId = row.character_id, createdBy = row.created_by, position = decode(row.position) or {}, properties = decode(row.properties) or {} }
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_props`') or {}) do
        Props[row.id] = { propId = row.id, modelName = row.model, characterId = row.character_id, position = decode(row.position) or {}, rotation = decode(row.rotation) or { x = 0.0, y = 0.0, z = 0.0 }, properties = decode(row.properties) or {} }
    end
    TriggerClientEvent('joqer:persistance:sync', -1, Peds, Props)
end)

AddEventHandler('joqer:core:characterLoaded', function(src)
    TriggerClientEvent('joqer:persistance:sync', src, Peds, Props)
end)

Joqer.RegisterCallback('joqer:persistance:bucket', function(src)
    return GetPlayerRoutingBucket(src)
end)

local function groupsWithKey(plate)
    local names = {}
    for _, groupId in ipairs(Joqer.Vehicules.KeysOf(plate).groups) do
        local group = Joqer.Groupes.Get(groupId)
        if group then names[#names + 1] = group.tag or group.name end
    end
    return names[1] and table.concat(names, ', ') or nil
end

Joqer.RegisterCallback('joqer:persistance:vehicles', function(src, term)
    if not isStaff(src) then return nil end
    local rows
    local id = type(term) == 'table' and idOf(term.id)
    local query = 'SELECT `id`, `character_id`, `plate`, `model`, `position`, `locked_sale`, `garage` FROM `joqer_vehicles`'
    if id then
        rows = MySQL.query.await(query .. ' WHERE `id` = ?', { id })
    elseif type(term) == 'table' and idOf(term.characterId) then
        rows = MySQL.query.await(query .. ' WHERE `character_id` = ? ORDER BY `id`', { idOf(term.characterId) })
    elseif type(term) == 'table' and type(term.plate) == 'string' then
        rows = MySQL.query.await(query .. ' WHERE `plate` LIKE ? ORDER BY `id` LIMIT ?', { '%' .. term.plate:sub(1, 8) .. '%', Config.VehiclesLimit })
    elseif type(term) == 'table' and type(term.modelName) == 'string' then
        rows = MySQL.query.await(query .. ' WHERE `model` LIKE ? ORDER BY `id` LIMIT ?', { '%' .. term.modelName:sub(1, 64) .. '%', Config.VehiclesLimit })
    else
        rows = MySQL.query.await(query .. ' ORDER BY `id` LIMIT ?', { Config.VehiclesLimit })
    end
    local list = {}
    for _, row in ipairs(rows or {}) do
        local position = decode(row.position)
        list[#list + 1] = {
            vehicleId = row.id,
            characterId = row.character_id,
            modelName = row.model,
            plate = row.plate,
            lockedSale = Joqer.Jobs.Flag(row.locked_sale),
            garage = row.garage,
            groups = id and groupsWithKey(row.plate) or nil,
            routing = position and position.routing or nil
        }
    end
    return { vehicles = list, total = MySQL.scalar.await('SELECT COUNT(*) FROM `joqer_vehicles`') or 0 }
end)

Joqer.Admin.Command('persistxvehicle', function(src, args)
    local vehicle = NetworkGetEntityFromNetworkId(idOf(args[1]) or 0)
    if vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return say(src, '~r~Véhicule introuvable.') end
    if Joqer.Vehicules.IsPersistent(vehicle) then return say(src, '~o~Ce véhicule est déjà persistant.') end
    local model = cleanModel(args[2])
    if not model or GetHashKey(model) ~= GetEntityModel(vehicle) then return say(src, '~r~Modèle du véhicule inconnu.') end
    local id, plate = Joqer.Vehicules.Persist(src, vehicle, model)
    if not id then return end
    say(src, ('~g~Véhicule rendu persistant : #%d (%s, %s)'):format(id, model, plate))
    Joqer.Log('persistance', '%s : véhicule %s rendu persistant -> #%d', src, model, id)
end, { group = 'owner', hidden = true })

Joqer.Admin.Command('xvehicleowner', function(src, args)
    local row = vehicleRow(src, args[1])
    if not row then return end
    local charId
    if args[2] == 'serverId' then
        local character = Joqer.GetCharacter(idOf(args[3]) or -1)
        if not character then return say(src, '~r~Le joueur visé n\'a pas de personnage chargé.') end
        charId = character.id
    else
        charId = idOf(args[3])
        if not charId or not characterExists(charId) then return say(src, ('~r~Personnage %s introuvable.'):format(tostring(args[3]))) end
    end
    MySQL.update.await('UPDATE `joqer_vehicles` SET `character_id` = ? WHERE `id` = ?', { charId, row.id })
    say(src, ('~g~Véhicule #%d : propriétaire -> %d'):format(row.id, charId))
    Joqer.Log('persistance', '%s : véhicule #%d attribué au personnage #%d', src, row.id, charId)
end, { hidden = true })

Joqer.Admin.Command('lockxvehicle', function(src, args)
    local row = vehicleRow(src, args[1])
    local vehicle = row and Joqer.Vehicules.Live(row.plate)
    if not vehicle then return end
    local locked = GetVehicleDoorLockStatus(vehicle) ~= 2
    SetVehicleDoorsLocked(vehicle, locked and 2 or 1)
    TriggerClientEvent('joqer:vehicules:lockFeedback', -1, NetworkGetNetworkIdFromEntity(vehicle), locked)
    say(src, locked and '~r~Véhicule verrouillé' or '~g~Véhicule déverrouillé')
end, { hidden = true })

Joqer.Admin.Command('enginexvehicle', function(src, args)
    local row = vehicleRow(src, args[1])
    local vehicle = row and Joqer.Vehicules.Live(row.plate)
    if not vehicle then return end
    local owner = NetworkGetEntityOwner(vehicle)
    TriggerClientEvent('joqer:persistance:engine', owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(vehicle))
end, { hidden = true })

Joqer.Admin.Command('duplicatexvehicle', function(src, args)
    local row = vehicleRow(src, args[1])
    if not row then return end
    local plate = newPlate()
    local id = MySQL.insert.await('INSERT INTO `joqer_vehicles` (`character_id`, `plate`, `model`, `props`, `stored`, `garage`) VALUES (?, ?, ?, ?, 0, ?)',
        { row.character_id, plate, row.model, row.props, JoqerConfig.Vehicules.Garages[1].name })
    if not id then return end
    local place = placeOf(src)
    if not Joqer.Vehicules.SpawnRow({ plate = plate, model = row.model, props = row.props }, { x = place.x, y = place.y, z = place.z, h = place.w, routing = place.routing }) then
        return say(src, '~r~Impossible de faire apparaître ce véhicule.')
    end
    say(src, ('~g~Véhicule #%d dupliqué : #%d (%s)'):format(row.id, id, plate))
end, { hidden = true })

Joqer.Admin.Command('savexvehicle', function(src, args)
    local row = vehicleRow(src, args[1])
    if not row then return end
    if not Joqer.Vehicules.SavePosition(row.plate) then return say(src, ('~r~Le véhicule #%d n\'est pas sorti.'):format(row.id)) end
    say(src, ('~g~Véhicule #%d : position sauvegardée'):format(row.id))
end, { hidden = true })

Joqer.Admin.Command('createped', function(src, args)
    local model = cleanModel(args[1])
    if not model then return say(src, '~r~Modèle invalide.') end
    local place = placeOf(src)
    local position = { x = place.x, y = place.y, z = place.z, w = place.w, routing = place.routing }
    local id = MySQL.insert.await('INSERT INTO `joqer_peds` (`model`, `position`, `properties`, `created_by`) VALUES (?, ?, ?, ?)',
        { model, json.encode(position), '{}', licenseOf(src) })
    if not id then return end
    Peds[id] = { pedId = id, modelName = model, createdBy = licenseOf(src), position = position, properties = {} }
    TriggerClientEvent('joqer:persistance:ped', -1, id, Peds[id])
    Joqer.Log('persistance', '%s : ped #%d \'%s\' créé', src, id, model)
end, { hidden = true })

Joqer.Admin.Command('deleteped', function(src, args)
    local ped = pedById(src, args[1])
    if not ped then return end
    Peds[ped.pedId] = nil
    MySQL.update.await('DELETE FROM `joqer_peds` WHERE `id` = ?', { ped.pedId })
    TriggerClientEvent('joqer:persistance:ped', -1, ped.pedId, nil)
    Joqer.Log('persistance', '%s : ped #%d supprimé', src, ped.pedId)
end, { hidden = true })

Joqer.Admin.Command('pedgoto', function(src, args)
    local ped = pedById(src, args[1])
    if ped then goTo(src, ped.position) end
end, { hidden = true })

Joqer.Admin.Command('pedhere', function(src, args)
    local ped = pedById(src, args[1])
    if not ped then return end
    local place = placeOf(src)
    ped.position = { x = place.x, y = place.y, z = place.z, w = place.w, routing = ped.position.routing or place.routing }
    savePed(ped)
end, { hidden = true })

Joqer.Admin.Command('pedinstance', function(src, args)
    local ped = pedById(src, args[1])
    local routing = idOf(args[2])
    if not ped or not routing or routing < 0 then return end
    ped.position.routing = routing
    savePed(ped)
end, { hidden = true })

Joqer.Admin.Command('pedprop', function(src, args)
    local ped = pedById(src, args[1])
    local key = args[2]
    if not ped or not PED_KEYS[key] then return end
    local value = args[3]
    if key == 'alpha' then
        value = math.tointeger(tonumber(value))
        value = value and math.max(0, math.min(255, value)) or nil
    elseif value then
        value = value:gsub('%c', ''):sub(1, 128)
        if value == '' then value = nil end
    end
    ped.properties[key] = value
    savePed(ped)
end, { hidden = true })

Joqer.Admin.Command('pedcharacter', function(src, args)
    local ped = pedById(src, args[1])
    local charId = idOf(args[2])
    if not ped or not charId then return end
    if charId <= 0 then
        ped.modelName = ped.properties.modelBeforeLink or ped.modelName
        ped.characterId, ped.properties.skin, ped.properties.modelBeforeLink = nil, nil, nil
        savePed(ped)
        return say(src, ('~g~Ped #%d : personnage délié.'):format(ped.pedId))
    end
    local row = MySQL.single.await('SELECT `firstname`, `lastname`, `sex`, `appearance` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not row then return say(src, ('~r~Personnage #%d introuvable.'):format(charId)) end
    local online = Joqer.GetPlayerByCharId(charId)
    local skin = online and online.character and online.character.appearance or decode(row.appearance)
    if type(skin) ~= 'table' then return say(src, ('~r~Le personnage #%d n\'a pas d\'apparence enregistrée.'):format(charId)) end
    ped.properties.modelBeforeLink = ped.properties.modelBeforeLink or ped.modelName
    ped.modelName = JoqerConfig.Joueur.Models[row.sex] or JoqerConfig.Joueur.Models.m
    ped.characterId = charId
    ped.properties.skin = skin
    savePed(ped)
    say(src, ('~g~Ped #%d : apparence de %s %s copiée.'):format(ped.pedId, row.firstname, row.lastname))
end, { hidden = true })

Joqer.Admin.Command('poserprop', function(src, args)
    local model = cleanModel(args[1])
    if not model then return say(src, '~r~Usage : /poserprop <modèle>') end
    local place = placeOf(src)
    local heading = math.rad(place.w)
    local position = { x = place.x - math.sin(heading) * 1.5, y = place.y + math.cos(heading) * 1.5, z = place.z - 1.0, routing = place.routing }
    local prop = createProp(src, model, position, { x = 0.0, y = 0.0, z = place.w }, {})
    if prop then say(src, ('~g~Prop %s persistant !'):format(prop.propId)) end
end)

Joqer.Admin.Command('deleteprop', function(src, args)
    local prop = propById(src, args[1])
    if not prop then return end
    removeProp(prop.propId)
    Joqer.Log('persistance', '%s : prop #%d supprimé', src, prop.propId)
end, { hidden = true })

Joqer.Admin.Command('propgoto', function(src, args)
    local prop = propById(src, args[1])
    if prop then goTo(src, prop.position) end
end, { hidden = true })

Joqer.Admin.Command('propmodel', function(src, args)
    local prop = propById(src, args[1])
    local model = cleanModel(args[2])
    if not prop or not model then return end
    prop.modelName = model
    saveProp(prop)
end, { hidden = true })

Joqer.Admin.Command('propcollision', function(src, args)
    local prop = propById(src, args[1])
    if not prop then return end
    prop.properties.noCollision = args[2] == '1' or nil
    saveProp(prop)
end, { hidden = true })

Joqer.Admin.Command('createpropat', function(src, args)
    local model, position, rotation = cleanModel(args[1]), vectorOf(args, 2), vectorOf(args, 5)
    if not model or not position or not rotation then return say(src, '~r~Modèle invalide.') end
    position.routing = GetPlayerRoutingBucket(src)
    local prop = createProp(src, model, position, rotation, {})
    if prop then say(src, ('~g~Prop n°%d posé.'):format(prop.propId)) end
end, { hidden = true })

Joqer.Admin.Command('propmove', function(src, args)
    local prop = propById(src, args[1])
    local position, rotation = vectorOf(args, 2), vectorOf(args, 5)
    if not prop or not position or not rotation then return end
    position.routing = prop.position.routing
    prop.position, prop.rotation = position, rotation
    saveProp(prop)
end, { hidden = true })

Joqer.Admin.Command('propduplicate', function(src, args)
    local prop = propById(src, args[1])
    local position = vectorOf(args, 2)
    if not prop or not position then return end
    position.routing = prop.position.routing
    local copy = createProp(src, prop.modelName, position, prop.rotation, { noCollision = prop.properties.noCollision })
    if copy then say(src, ('~g~Prop %s -> %s persistant !'):format(prop.propId, copy.propId)) end
end, { hidden = true })

Joqer.Admin.Command('propsradius', function(src, args)
    local radius = math.min(tonumber(args[1]) or 0, Config.PropsRadiusMax)
    if radius <= 0 then return end
    local place = placeOf(src)
    local center = vector3(place.x, place.y, place.z)
    local ids = {}
    for id, prop in pairs(Props) do
        local p = prop.position
        if (p.routing or 0) == place.routing and #(center - vector3(p.x, p.y, p.z)) <= radius then ids[#ids + 1] = id end
    end
    for _, id in ipairs(ids) do
        removeProp(id)
    end
    say(src, ('~g~%d prop(s) supprimé(s) dans un rayon de %d m.'):format(#ids, math.floor(radius)))
    Joqer.Log('persistance', '%s : %d props supprimés dans un rayon de %d m', src, #ids, math.floor(radius))
end, { hidden = true })

local function openStorage(src, row, kind)
    local size = Joqer.Coffres.VehicleSize(row.model, kind == 'trunk' and 'coffre' or 'gants')
    Joqer.Coffres.Open(src, kind .. '-' .. row.plate, {
        kind = kind, label = ('%s %s'):format(kind == 'trunk' and 'Coffre' or 'Boîte à gants', row.plate), slots = size.slots, poids = size.poids, persistent = true,
        check = function(player) return isStaff(player) end
    })
end

local VEHICLE_ACTIONS = {
    trunk = function(src, row) openStorage(src, row, 'trunk') end,
    glovebox = function(src, row) openStorage(src, row, 'glovebox') end,
    sale = function(src, row, value)
        MySQL.update.await('UPDATE `joqer_vehicles` SET `locked_sale` = ? WHERE `id` = ?', { value == '1' and 1 or 0, row.id })
        say(src, value == '1' and '~o~Revente bloquée.' or '~g~Revente autorisée.')
    end,
    card = function(src, row)
        local owner = MySQL.single.await('SELECT `id`, `firstname`, `lastname`, `birthdate`, `sex` FROM `joqer_characters` WHERE `id` = ?', { row.character_id })
        if owner then Joqer.IdCard.GiveRegistration(src, { id = row.id, plate = row.plate, model = row.model }, owner) end
    end,
    mycard = function(src, row) Joqer.IdCard.GiveRegistration(src, { id = row.id, plate = row.plate, model = row.model }) end,
    property = function(src, row, value)
        local garage = JoqerConfig.Vehicules.Garages[1].name
        if value ~= '' and value ~= '0' then
            local property = Joqer.Proprietes.Get(idOf(value))
            if not property then return say(src, '~r~Propriété introuvable.') end
            garage = Joqer.Proprietes.GarageName(property.id)
        end
        MySQL.update.await('UPDATE `joqer_vehicles` SET `garage` = ? WHERE `id` = ?', { garage, row.id })
        say(src, ('~g~Véhicule #%d rangé dans : %s'):format(row.id, garage))
    end
}

Joqer.Admin.Command('xvehicle', function(src, args)
    local action = VEHICLE_ACTIONS[args[2] or '']
    local row = action and vehicleRow(src, args[1])
    if not row or not Joqer.GetCharacter(src) then return end
    action(src, row, tostring(args[3] or ''))
end, { hidden = true })
