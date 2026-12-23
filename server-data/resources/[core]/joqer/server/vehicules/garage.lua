Joqer.Vehicules = Joqer.Vehicules or {}
local Config = JoqerConfig.Vehicules
local WRECK_SCAN_MS = 3000
local SPAWN_CLEARANCE = 3.0
local MARKER_REACH_MARGIN = 6.0
local VEHICLE_TYPES = { automobile = true, bike = true, boat = true, heli = true, plane = true, submarine = true }
local CLASS_ONLY = { air = 'réservé aux avions et hélicoptères', boat = 'réservé aux bateaux', ground = 'réservé aux voitures' }

local openGarages = {}
local openImpounds = {}
local busy = {}

local function trim(text)
    return (text:match('^%s*(.-)%s*$'))
end

local function flag(value)
    return value == true or value == 1
end

local function classOfType(vehicleType)
    if vehicleType == 'heli' or vehicleType == 'plane' then return 'air' end
    if vehicleType == 'boat' or vehicleType == 'submarine' then return 'boat' end
    return 'ground'
end

local function isAt(src, place)
    local ped = GetPlayerPed(src)
    if ped == 0 or (place.routing and place.routing ~= GetPlayerRoutingBucket(src)) then return false end
    return #(GetEntityCoords(ped) - place.coords) <= place.reach
end

local function markerKey(garage)
    return type(garage) == 'string' and (garage:match('^marker%-%d+$') or garage:match('^propriete%-%d+$')) or nil
end

local function listGarage(charId, key)
    local rows = MySQL.query.await('SELECT `id`, `plate`, `model`, `label`, `garage` FROM `joqer_vehicles` WHERE `character_id` = ? AND `stored` = 1 AND `impounded` = 0 ORDER BY `id`', { charId }) or {}
    local list = {}
    for _, row in ipairs(rows) do
        local at = markerKey(row.garage)
        if not at or at == key then
            list[#list + 1] = { id = row.id, plate = row.plate, model = row.model, label = row.label }
        end
    end
    return list
end

local function listImpound(charId)
    local rows = MySQL.query.await('SELECT `id`, `plate`, `model`, `impound_reason`, `impound_until` FROM `joqer_vehicles` WHERE `character_id` = ? AND `impounded` = 1 ORDER BY `id`', { charId }) or {}
    local now = os.time()
    local list = {}
    for _, row in ipairs(rows) do
        list[#list + 1] = { vehicleId = row.id, modelName = row.model, plate = row.plate, reason = row.impound_reason, remaining = math.max(0, (tonumber(row.impound_until) or 0) - now) }
    end
    return list
end

local function freeSpot(spawn, routing)
    local at = vector3(spawn.x, spawn.y, spawn.z)
    for _, vehicle in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(vehicle) == routing and #(GetEntityCoords(vehicle) - at) < SPAWN_CLEARANCE then return nil end
    end
    return { x = spawn.x, y = spawn.y, z = spawn.z, h = spawn.w, routing = routing }
end

local function spawnFor(src, row, spot)
    local vehicleType = Joqer.TriggerClientCallback(src, 'joqer:vehicules:modelType', row.model)
    local position = spot
    if not position then
        local ped = GetPlayerPed(src)
        local coords = GetEntityCoords(ped)
        position = { x = coords.x + 2.5, y = coords.y, z = coords.z + 0.5, h = GetEntityHeading(ped), routing = GetPlayerRoutingBucket(src) }
    end
    position.type = VEHICLE_TYPES[vehicleType] and vehicleType or 'automobile'
    local vehicle = Joqer.Vehicules.SpawnRow(row, position)
    if vehicle then
        TriggerClientEvent('joqer:vehicules:vehicleOut', src, NetworkGetNetworkIdFromEntity(vehicle), json.decode(row.props or '{}') or {})
    end
    return vehicle
end

local function storeVehicle(src, character, place, vehicle)
    if place.class and classOfType(GetVehicleType(vehicle)) ~= place.class then
        return Joqer.Notify(src, 'Ce parking est ' .. CLASS_ONLY[place.class])
    end
    local plate = trim(GetVehicleNumberPlateText(vehicle))
    if not Joqer.Vehicules.IsPersistent(vehicle) then
        if Joqer.HasGroup(src, 'admin') then
            DeleteEntity(vehicle)
            Joqer.Log('vehicules', '%s : véhicule non enregistré %s supprimé au garage %s', src, plate, place.name)
            return Joqer.Notify(src, 'Véhicule non enregistré rangé (supprimé)')
        end
        return Joqer.Notify(src, 'Ce véhicule n\'est pas enregistré, impossible de le ranger')
    end
    local row = MySQL.single.await('SELECT `id`, `character_id` FROM `joqer_vehicles` WHERE `plate` = ?', { plate })
    if not row or (row.character_id ~= character.id and not Joqer.HasGroup(src, 'admin')) then
        return Joqer.Notify(src, 'Ce véhicule ne t\'appartient pas')
    end
    Joqer.Vehicules.Store(vehicle, place.key)
    Joqer.Log('vehicules', '%s : véhicule #%d rangé (%s)', src, row.id, place.name)
    Joqer.Notify(src, 'Véhicule rangé au garage')
end

function Joqer.Vehicules.OpenGarage(src, place)
    local character = Joqer.GetCharacter(src)
    if not character then return end
    local vehicle = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if vehicle ~= 0 then
        return storeVehicle(src, character, place, vehicle)
    end
    openGarages[src] = place
    TriggerClientEvent('joqer:vehicules:openGarage', src, listGarage(character.id, place.key), place.class)
end

function Joqer.Vehicules.OpenImpound(src, place)
    local character = Joqer.GetCharacter(src)
    if not character then return end
    openImpounds[src] = place
    TriggerClientEvent('joqer:vehicules:openImpound', src, listImpound(character.id))
end

local function takeOut(src, character, place, vehicleId)
    local row = MySQL.single.await('SELECT `id`, `plate`, `model`, `props`, `garage`, `stored`, `impounded` FROM `joqer_vehicles` WHERE `id` = ? AND `character_id` = ?', { vehicleId, character.id })
    if not row then return end
    if flag(row.impounded) then return Joqer.Notify(src, 'Ce véhicule est en fourrière') end
    if not flag(row.stored) or Joqer.Vehicules.Live(row.plate) then return Joqer.Notify(src, 'Ce véhicule est déjà sorti') end
    local at = markerKey(row.garage)
    if at and at ~= place.key then return Joqer.Notify(src, 'Ce véhicule est rangé dans un autre garage') end
    local spot
    if place.spawn then
        spot = freeSpot(place.spawn, place.routing or GetPlayerRoutingBucket(src))
        if not spot then return Joqer.Notify(src, 'Tous les points de sortie du garage sont encombrés') end
    end
    local vehicle = spawnFor(src, row, spot)
    if not vehicle then
        return Joqer.Notify(src, ('Sortie impossible : création refusée (modèle \'%s\' ?)'):format(row.model))
    end
    openGarages[src] = nil
    if spot then SetPedIntoVehicle(GetPlayerPed(src), vehicle, -1) end
    Joqer.Log('vehicules', '%s : véhicule #%d (%s) sorti', src, row.id, row.model)
    Joqer.Notify(src, ('%s sorti du garage (plaque %s)'):format(row.model, row.plate))
end

local function retrieve(src, place, vehicleId)
    local character = Joqer.GetCharacter(src)
    local row = character and MySQL.single.await('SELECT `id`, `plate`, `model`, `props`, `impound_until` FROM `joqer_vehicles` WHERE `id` = ? AND `character_id` = ? AND `impounded` = 1', { vehicleId, character.id })
    if not row then return end
    if (tonumber(row.impound_until) or 0) > os.time() then
        return Joqer.Notify(src, 'Ce véhicule est encore bloqué en fourrière')
    end
    local released = MySQL.update.await('UPDATE `joqer_vehicles` SET `impounded` = 0, `impound_reason` = NULL, `impound_until` = 0, `stored` = 1 WHERE `id` = ? AND `impounded` = 1', { row.id })
    if (released or 0) == 0 then return end
    local vehicle = spawnFor(src, row, place.spawn and freeSpot(place.spawn, place.routing or GetPlayerRoutingBucket(src)) or nil)
    Joqer.Notify(src, vehicle and 'Véhicule récupéré pour 0 $' or ('Véhicule rendu au garage (création refusée (modèle \'%s\' ?))'):format(row.model))
    Joqer.Log('vehicules', '%s : véhicule #%d sorti de fourrière', src, row.id)
end

local function exclusive(src, name, fn)
    if busy[src] then return end
    busy[src] = true
    local ok, err = pcall(fn)
    busy[src] = nil
    if not ok then Joqer.Log('vehicules', '%s : %s en erreur : %s', src, name, tostring(err)) end
end

RegisterNetEvent('joqer:vehicules:takeOut', function(vehicleId)
    local src = source
    local character = Joqer.GetCharacter(src)
    local place = openGarages[src]
    vehicleId = math.tointeger(tonumber(vehicleId))
    if not character or not place or not vehicleId then return end
    if not isAt(src, place) then
        Joqer.Log('vehicules', '%s : sortie du véhicule #%d refusée hors d\'un garage', src, vehicleId)
        return
    end
    exclusive(src, 'sortie de garage', function() takeOut(src, character, place, vehicleId) end)
end)

RegisterNetEvent('joqer:vehicules:rename', function(vehicleId, newName)
    local src = source
    local character = Joqer.GetCharacter(src)
    vehicleId = math.tointeger(tonumber(vehicleId))
    if not character or not vehicleId then return end
    local label = trim((tostring(newName or ''):gsub('%c', ''))):sub(1, 48)
    MySQL.update.await('UPDATE `joqer_vehicles` SET `label` = NULLIF(?, \'\') WHERE `id` = ? AND `character_id` = ?', { label, vehicleId, character.id })
    local place = openGarages[src]
    if place then
        TriggerClientEvent('joqer:vehicules:openGarage', src, listGarage(character.id, place.key), place.class)
    end
end)

RegisterNetEvent('joqer:vehicules:retrieveImpound', function(vehicleId)
    local src = source
    local place = openImpounds[src]
    vehicleId = math.tointeger(tonumber(vehicleId))
    if not vehicleId or not Joqer.GetCharacter(src) then return end
    if not place or not isAt(src, place) then
        return Joqer.Notify(src, 'Tu dois être à la fourrière pour récupérer ce véhicule')
    end
    exclusive(src, 'sortie de fourrière', function() retrieve(src, place, vehicleId) end)
end)

RegisterNetEvent('joqer:vehicules:useGarage', function(index)
    local src = source
    local garage = Config.Garages[math.tointeger(tonumber(index)) or 0]
    if not garage then return end
    local place = { key = garage.name, name = garage.label, coords = garage.coords, reach = Config.InteractDistance + 2.0, routing = 0, spawn = garage.spawn }
    if isAt(src, place) then Joqer.Vehicules.OpenGarage(src, place) end
end)

RegisterNetEvent('joqer:vehicules:useImpound', function(index)
    local src = source
    local impound = Config.Fourrieres[math.tointeger(tonumber(index)) or 0]
    if not impound then return end
    local place = { key = 'fourriere', name = impound.label, coords = impound.coords, reach = Config.InteractDistance + 2.0, routing = 0, spawn = impound.spawn }
    if isAt(src, place) then Joqer.Vehicules.OpenImpound(src, place) end
end)

CreateThread(function()
    Joqer.Markers.RegisterAction('garage', function(src, marker)
        local details = type(marker.actionDetails) == 'table' and marker.actionDetails or {}
        local zone = type(marker.polyzone) == 'table' and marker.polyzone or {}
        local position = marker.position
        Joqer.Vehicules.OpenGarage(src, {
            key = 'marker-' .. marker.markerId,
            name = marker.name or 'garage',
            coords = vector3(position.x, position.y, position.z),
            reach = (tonumber(zone.radiusX) or 1.5) + MARKER_REACH_MARGIN,
            routing = position.routing,
            class = CLASS_ONLY[details.vehicleClass] and details.vehicleClass or nil
        })
    end)
end)

local function wreck(vehicle)
    local plate = trim(GetVehicleNumberPlateText(vehicle))
    Joqer.Vehicules.Untrack(plate)
    local row = MySQL.single.await('SELECT `id`, `model`, `character_id` FROM `joqer_vehicles` WHERE `plate` = ? AND `stored` = 0', { plate })
    if not row then return end
    MySQL.update.await('UPDATE `joqer_vehicles` SET `stored` = 1, `position` = NULL, `impounded` = 1, `impound_reason` = ?, `impound_until` = ? WHERE `id` = ?',
        { Config.Wrecked.Reason, os.time() + Config.Wrecked.ImpoundSeconds, row.id })
    local owner = Joqer.GetPlayerByCharId(row.character_id)
    if owner then
        Joqer.Notify(owner.source, ('Votre %s (%s) a été détruit et envoyé en fourrière'):format(row.model, plate))
    end
    Joqer.Log('vehicules', 'véhicule #%d (%s) détruit -> fourrière', row.id, row.model)
    SetTimeout(Config.Wrecked.RemoveAfterMs, function()
        if DoesEntityExist(vehicle) then DeleteEntity(vehicle) end
    end)
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await('ALTER TABLE `joqer_vehicles` ADD COLUMN IF NOT EXISTS `impounded` TINYINT(1) NOT NULL DEFAULT 0')
    MySQL.query.await('ALTER TABLE `joqer_vehicles` ADD COLUMN IF NOT EXISTS `impound_reason` VARCHAR(120) NULL DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `joqer_vehicles` ADD COLUMN IF NOT EXISTS `impound_until` INT NOT NULL DEFAULT 0')
    CreateThread(function()
        while true do
            Wait(WRECK_SCAN_MS)
            for _, vehicle in ipairs(GetAllVehicles()) do
                if GetVehicleEngineHealth(vehicle) <= -3999.0 and Joqer.Vehicules.IsPersistent(vehicle) then
                    wreck(vehicle)
                end
            end
        end
    end)
end)

AddEventHandler('playerDropped', function()
    openGarages[source] = nil
    openImpounds[source] = nil
    busy[source] = nil
end)
