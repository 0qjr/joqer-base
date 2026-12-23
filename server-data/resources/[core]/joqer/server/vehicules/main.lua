Joqer.Vehicules = Joqer.Vehicules or {}

local Config = JoqerConfig.Vehicules
local PLATE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789'
local POSITION_SAVE_MS, POSITION_SAVE_DISTANCE = 30000, 5.0

local spawned = {}

local function trim(text)
    return (text:match('^%s*(.-)%s*$'))
end

local function isValidModelName(model)
    return type(model) == 'string' and #model > 0 and #model <= 64 and model:match('^[%w_]+$') ~= nil
end

local function isKnownVehicleModel(src, model)
    return Joqer.TriggerClientCallback(src, 'joqer:vehicules:isModelValid', model) == true
end

local function generatePlate()
    while true do
        local chars = {}
        for i = 1, 8 do
            local index = math.random(1, #PLATE_CHARS)
            chars[i] = PLATE_CHARS:sub(index, index)
        end
        local plate = table.concat(chars)
        if not MySQL.scalar.await('SELECT 1 FROM `joqer_vehicles` WHERE `plate` = ?', { plate }) then
            return plate
        end
    end
end
Joqer.Vehicules.GeneratePlate = generatePlate

local function createVehicle(model, coords)
    local vehicle = CreateVehicle(GetHashKey(model), coords.x, coords.y, coords.z, coords.w, true, true)
    local deadline = GetGameTimer() + 5000
    while not DoesEntityExist(vehicle) do
        if GetGameTimer() > deadline then
            return nil
        end
        Wait(50)
    end
    return vehicle
end

local function readProps(vehicle)
    local primary, secondary = GetVehicleColours(vehicle)
    local pearl, wheel = GetVehicleExtraColours(vehicle)
    return {
        primary = primary,
        secondary = secondary,
        pearl = pearl,
        wheel = wheel,
        bodyHealth = GetVehicleBodyHealth(vehicle),
        engineHealth = GetVehicleEngineHealth(vehicle),
        dirtLevel = GetVehicleDirtLevel(vehicle),
        fuelLevel = Entity(vehicle).state.fuelLevel,
        mileage = Entity(vehicle).state.mileage,
        custom = Entity(vehicle).state.vehicleProperties
    }
end

local function initState(vehicle, props)
    local state = Entity(vehicle).state
    state:set('fuelLevel', tonumber(props.fuelLevel) or Config.DefaultFuel, true)
    state:set('mileage', tonumber(props.mileage) or 0, true)
    if type(props.custom) == 'table' then state:set('vehicleProperties', props.custom, true) end
    if type(props.rgbcolor1) == 'table' then
        SetVehicleCustomPrimaryColour(vehicle, math.floor(tonumber(props.rgbcolor1[1]) or 0), math.floor(tonumber(props.rgbcolor1[2]) or 0), math.floor(tonumber(props.rgbcolor1[3]) or 0))
    end
    if type(props.rgbcolor2) == 'table' then
        SetVehicleCustomSecondaryColour(vehicle, math.floor(tonumber(props.rgbcolor2[1]) or 0), math.floor(tonumber(props.rgbcolor2[2]) or 0), math.floor(tonumber(props.rgbcolor2[3]) or 0))
    end
end

local function isOut(plate)
    local vehicle = spawned[plate]
    return vehicle ~= nil and DoesEntityExist(vehicle)
end

function Joqer.Vehicules.AdminSpawn(src, model)
    local ped = GetPlayerPed(src)
    if ped == 0 then
        return nil
    end
    if not isValidModelName(model) or not isKnownVehicleModel(src, model) then
        Joqer.Notify(src, 'Modèle de véhicule invalide.', 'error')
        return nil
    end
    local position = GetEntityCoords(ped)
    local vehicle = createVehicle(model, vector4(position.x, position.y, position.z, GetEntityHeading(ped)))
    if not vehicle then
        Joqer.Notify(src, 'Impossible de faire apparaître ce véhicule.', 'error')
        return nil
    end
    initState(vehicle, {})
    SetPedIntoVehicle(ped, vehicle, -1)
    local character = Joqer.GetCharacter(src)
    if character then Joqer.Vehicules.GiveTemporaryKey(trim(GetVehicleNumberPlateText(vehicle)), character.id) end
    Joqer.Log('vehicules', '%s a fait apparaître %s', GetPlayerName(src), model)
    return NetworkGetNetworkIdFromEntity(vehicle)
end

function Joqer.Vehicules.SpawnTemporary(model, position, charId)
    local vehicle = CreateVehicleServerSetter(GetHashKey(model), 'automobile', position.x, position.y, position.z, position.w)
    local deadline = GetGameTimer() + 5000
    while not DoesEntityExist(vehicle) do
        if GetGameTimer() > deadline then return nil end
        Wait(50)
    end
    local plate = generatePlate()
    SetEntityOrphanMode(vehicle, 2)
    SetVehicleNumberPlateText(vehicle, plate)
    initState(vehicle, {})
    Joqer.Vehicules.GiveTemporaryKey(plate, charId)
    return vehicle, plate
end

function Joqer.Vehicules.GiveVehicle(target, model)
    local character = Joqer.GetCharacter(target)
    if not character or not isValidModelName(model) or not isKnownVehicleModel(target, model) then
        return nil
    end
    local plate = generatePlate()
    MySQL.insert.await(
        'INSERT INTO `joqer_vehicles` (`character_id`, `plate`, `model`, `props`, `stored`, `garage`) VALUES (?, ?, ?, ?, 1, ?)',
        { character.id, plate, model, '{}', Config.Garages[1].name }
    )
    Joqer.Notify(target, ('Vous avez reçu un véhicule, plaque %s.'):format(plate), 'success')
    return plate
end

local function positionOf(vehicle)
    local coords = GetEntityCoords(vehicle)
    return json.encode({ x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(vehicle), routing = GetEntityRoutingBucket(vehicle), type = GetVehicleType(vehicle) })
end

function Joqer.Vehicules.Live(plate)
    return isOut(plate) and spawned[plate] or nil
end

function Joqer.Vehicules.SpawnRow(row, position)
    for _, existing in ipairs(GetAllVehicles()) do
        if trim(GetVehicleNumberPlateText(existing)) == row.plate then
            SetEntityOrphanMode(existing, 2)
            spawned[row.plate] = existing
            return existing
        end
    end
    local vehicle = CreateVehicleServerSetter(GetHashKey(row.model), position.type or 'automobile', position.x + 0.0, position.y + 0.0, position.z + 0.0, (position.h or 0.0) + 0.0)
    local deadline = GetGameTimer() + 5000
    while not DoesEntityExist(vehicle) do
        if GetGameTimer() > deadline then return nil end
        Wait(50)
    end
    SetEntityOrphanMode(vehicle, 2)
    SetEntityRoutingBucket(vehicle, math.tointeger(position.routing) or 0)
    SetVehicleNumberPlateText(vehicle, row.plate)
    initState(vehicle, json.decode(row.props or '{}') or {})
    spawned[row.plate] = vehicle
    MySQL.update.await('UPDATE `joqer_vehicles` SET `stored` = 0, `position` = ? WHERE `plate` = ?', { positionOf(vehicle), row.plate })
    return vehicle
end

function Joqer.Vehicules.SavePosition(plate)
    local vehicle = Joqer.Vehicules.Live(plate)
    if not vehicle then return false end
    MySQL.update.await('UPDATE `joqer_vehicles` SET `position` = ? WHERE `plate` = ? AND `stored` = 0', { positionOf(vehicle), plate })
    return true
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await('ALTER TABLE `joqer_vehicles` ADD COLUMN IF NOT EXISTS `label` VARCHAR(48) NULL DEFAULT NULL')
    MySQL.query.await('ALTER TABLE `joqer_vehicles` ADD COLUMN IF NOT EXISTS `position` LONGTEXT NULL DEFAULT NULL')
    MySQL.update.await('UPDATE `joqer_vehicles` SET `stored` = 1 WHERE `stored` = 0 AND `position` IS NULL')
    local rows = MySQL.query.await('SELECT `plate`, `model`, `props`, `position` FROM `joqer_vehicles` WHERE `stored` = 0') or {}
    while GetNumPlayerIndices() == 0 do Wait(1000) end
    local persisted, existing = {}, {}
    for _, row in ipairs(rows) do persisted[row.plate] = true end
    for _, vehicle in ipairs(GetAllVehicles()) do
        local plate = trim(GetVehicleNumberPlateText(vehicle))
        if persisted[plate] then
            if existing[plate] then
                DeleteEntity(vehicle)
            else
                existing[plate] = vehicle
            end
        end
    end
    for _, row in ipairs(rows) do
        local position = json.decode(row.position)
        if existing[row.plate] then
            SetEntityOrphanMode(existing[row.plate], 2)
            spawned[row.plate] = existing[row.plate]
        elseif position and not isOut(row.plate) then
            Joqer.Vehicules.SpawnRow(row, position)
        end
    end
end)

CreateThread(function()
    local saved = {}
    while true do
        Wait(POSITION_SAVE_MS)
        for plate, vehicle in pairs(spawned) do
            if DoesEntityExist(vehicle) then
                local coords = GetEntityCoords(vehicle)
                if not saved[plate] or #(saved[plate] - coords) > POSITION_SAVE_DISTANCE then
                    saved[plate] = coords
                    MySQL.update('UPDATE `joqer_vehicles` SET `position` = ? WHERE `plate` = ? AND `stored` = 0', { positionOf(vehicle), plate })
                end
            end
        end
    end
end)

AddEventHandler('entityRemoved', function(entity)
    for plate, vehicle in pairs(spawned) do
        if vehicle == entity then
            spawned[plate] = nil
            return
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for plate, vehicle in pairs(spawned) do
        if DoesEntityExist(vehicle) then
            MySQL.update('UPDATE `joqer_vehicles` SET `position` = ? WHERE `plate` = ? AND `stored` = 0', { positionOf(vehicle), plate })
            DeleteEntity(vehicle)
        end
    end
end)

CreateThread(function()
    local lastPositions = {}
    while true do
        Wait(Config.MileageTickMs)
        local seen = {}
        for _, vehicle in pairs(spawned) do
            if DoesEntityExist(vehicle) then
                seen[vehicle] = true
                local position = GetEntityCoords(vehicle)
                local previous = lastPositions[vehicle]
                lastPositions[vehicle] = position
                if previous and GetPedInVehicleSeat(vehicle, -1) ~= 0 then
                    local moved = #(position - previous)
                    if moved > 1.0 and moved < 1000.0 then
                        local state = Entity(vehicle).state
                        state:set('mileage', math.floor((tonumber(state.mileage) or 0) + moved), true)
                    end
                end
            end
        end
        for vehicle in pairs(lastPositions) do
            if not seen[vehicle] then
                lastPositions[vehicle] = nil
            end
        end
    end
end)

Joqer.RegisterCallback('joqer:vehicules:toggleLock', function(src, netId)
    local character = Joqer.GetCharacter(src)
    if not character or type(netId) ~= 'number' then
        return nil
    end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then
        return nil
    end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(vehicle)) > Config.LockDistance + 2.0 then
        return nil
    end
    local plate = trim(GetVehicleNumberPlateText(vehicle))
    if not Joqer.Admin.HasBypass(src) and not Joqer.Vehicules.HasKey(character.id, plate) then
        Joqer.Notify(src, 'Tu n\'as pas les clés de ce véhicule')
        return nil
    end
    local locked = GetVehicleDoorLockStatus(vehicle) ~= 2
    SetVehicleDoorsLocked(vehicle, locked and 2 or 1)
    TriggerClientEvent('joqer:vehicules:lockFeedback', -1, netId, locked)
    Joqer.Notify(src, locked and '~r~Véhicule verrouillé' or '~g~Véhicule déverrouillé', nil, 2500)
    return locked
end)


local previousPositions = {}

local function vehicleOf(src)
    local ped = GetPlayerPed(src)
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then return vehicle end
    local here = GetEntityCoords(ped)
    local bucket = GetPlayerRoutingBucket(src)
    local best, bestDistance = nil, 5.0
    for _, entity in ipairs(GetAllVehicles()) do
        local distance = #(GetEntityCoords(entity) - here)
        if distance <= bestDistance and GetEntityRoutingBucket(entity) == bucket then
            best, bestDistance = entity, distance
        end
    end
    return best
end

local function carriesOtherPlayer(vehicle, ped)
    for seat = -1, 14 do
        local occupant = GetPedInVehicleSeat(vehicle, seat)
        if occupant ~= 0 and occupant ~= ped and IsPedAPlayer(occupant) then return true end
    end
    return false
end

local function persistentPlate(vehicle)
    local plate = trim(GetVehicleNumberPlateText(vehicle))
    return spawned[plate] == vehicle and plate or nil
end

local function removeEntity(vehicle)
    local plate = persistentPlate(vehicle)
    if plate then
        MySQL.update.await('UPDATE `joqer_vehicles` SET `stored` = 1, `position` = NULL, `props` = ? WHERE `plate` = ?', { json.encode(readProps(vehicle)), plate })
        spawned[plate] = nil
    end
    DeleteEntity(vehicle)
    return plate ~= nil
end

local function repairEntity(src, vehicle)
    local owner = NetworkGetEntityOwner(vehicle)
    TriggerClientEvent('joqer:admin:repairVehicle', owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(vehicle))
end

local function persist(src, vehicle, model)
    local character = Joqer.GetCharacter(src)
    if not character then return nil end
    if Entity(vehicle).state.fuelLevel == nil then initState(vehicle, {}) end
    local plate = generatePlate()
    SetVehicleNumberPlateText(vehicle, plate)
    SetEntityOrphanMode(vehicle, 2)
    local id = MySQL.insert.await(
        'INSERT INTO `joqer_vehicles` (`character_id`, `plate`, `model`, `props`, `stored`, `garage`, `position`) VALUES (?, ?, ?, ?, 0, ?, ?)',
        { character.id, plate, model, json.encode(readProps(vehicle)), Config.Garages[1].name, positionOf(vehicle) }
    )
    spawned[plate] = vehicle
    TriggerEvent('joqer:vehicules:persisted', vehicle, plate)
    return id, plate
end

Joqer.Vehicules.Persist = persist

function Joqer.Vehicules.IsPersistent(vehicle)
    return persistentPlate(vehicle) ~= nil
end

function Joqer.Vehicules.Store(vehicle, garage)
    local plate = persistentPlate(vehicle)
    if not plate then return false end
    MySQL.update.await('UPDATE `joqer_vehicles` SET `stored` = 1, `position` = NULL, `garage` = ?, `props` = ? WHERE `plate` = ?', { garage, json.encode(readProps(vehicle)), plate })
    spawned[plate] = nil
    DeleteEntity(vehicle)
    return true
end

function Joqer.Vehicules.Untrack(plate)
    spawned[plate] = nil
end

local function vehicleById(src, arg, name)
    local id = math.tointeger(tonumber(arg))
    if not id then
        Joqer.Admin.Say(src, ('~r~Usage : /%s <id véhicule>'):format(name))
        return nil
    end
    local row = MySQL.single.await('SELECT `id`, `plate`, `model`, `props`, `garage` FROM `joqer_vehicles` WHERE `id` = ?', { id })
    if not row then
        Joqer.Admin.Say(src, ('~r~Véhicule #%d introuvable.'):format(id))
        return nil
    end
    return row, isOut(row.plate) and spawned[row.plate] or nil
end

Joqer.Admin.Command('car', function(src, args)
    if not args[1] then return Joqer.Admin.Say(src, '~r~Usage : /car <modèle>') end
    Joqer.Vehicules.AdminSpawn(src, args[1])
end)

Joqer.Admin.Command('dv', function(src, args)
    local ped = GetPlayerPed(src)
    local here = GetEntityCoords(ped)
    local bucket = GetPlayerRoutingBucket(src)
    local radius = math.min(tonumber(args[1]) or 0, 50.0)
    local targets = {}
    local current = GetVehiclePedIsIn(ped, false)
    if radius <= 0 and current ~= 0 then
        targets[1] = current
    else
        local best, bestDistance = nil, radius > 0 and radius or 5.0
        for _, vehicle in ipairs(GetAllVehicles()) do
            if GetEntityRoutingBucket(vehicle) == bucket and not carriesOtherPlayer(vehicle, ped) then
                local distance = #(GetEntityCoords(vehicle) - here)
                if radius > 0 then
                    if distance <= radius then targets[#targets + 1] = vehicle end
                elseif distance <= bestDistance then
                    best, bestDistance = vehicle, distance
                end
            end
        end
        if best then targets[1] = best end
    end
    if #targets == 0 then
        return Joqer.Admin.Say(src, radius > 0 and ('~r~Aucun véhicule dans un rayon de %d m.'):format(math.floor(radius)) or '~r~Aucun véhicule a moins de 5 m.')
    end
    local stored = 0
    for _, vehicle in ipairs(targets) do
        if removeEntity(vehicle) then stored = stored + 1 end
    end
    local parts = {}
    if #targets > stored then parts[#parts + 1] = ('%d supprimé(s)'):format(#targets - stored) end
    if stored > 0 then parts[#parts + 1] = ('%d véhicule(s) de joueur rangé(s) au garage'):format(stored) end
    Joqer.Admin.Say(src, '~g~' .. table.concat(parts, ', ') .. '.')
end)

Joqer.Admin.Command('dvnpc', function(src, args)
    local radius = Joqer.Admin.RadiusOf(args[1])
    local here = GetEntityCoords(GetPlayerPed(src))
    local bucket = GetPlayerRoutingBucket(src)
    local count = 0
    for _, vehicle in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(vehicle) == bucket and #(GetEntityCoords(vehicle) - here) <= radius
            and not persistentPlate(vehicle) and not carriesOtherPlayer(vehicle, 0) then
            DeleteEntity(vehicle)
            count = count + 1
        end
    end
    Joqer.Admin.Say(src, ('~g~%d véhicule(s) non persistant(s) supprimé(s).'):format(count))
end)

Joqer.Admin.Command('destroyvehicle', function(src)
    local vehicle = vehicleOf(src)
    if not vehicle then return Joqer.Admin.Say(src, '~r~Aucun véhicule à proximité.') end
    local owner = NetworkGetEntityOwner(vehicle)
    TriggerClientEvent('joqer:admin:destroyVehicle', owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(vehicle))
end)

Joqer.Admin.Command('repair', function(src)
    local vehicle = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if vehicle == 0 then return Joqer.Admin.Say(src, '~r~Vous devez être dans un véhicule.') end
    repairEntity(src, vehicle)
    Joqer.Admin.Say(src, '~g~Véhicule réparé.')
end)

Joqer.Admin.Command('repairzone', function(src, args)
    local radius = Joqer.Admin.RadiusOf(args[1])
    local here = GetEntityCoords(GetPlayerPed(src))
    local bucket = GetPlayerRoutingBucket(src)
    local count = 0
    for _, vehicle in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(vehicle) == bucket and #(GetEntityCoords(vehicle) - here) <= radius then
            repairEntity(src, vehicle)
            count = count + 1
        end
    end
    Joqer.Admin.Say(src, ('~g~%d véhicule(s) réparé(s).'):format(count))
end)

Joqer.Admin.Command('fullfuel', function(src)
    local vehicle = vehicleOf(src)
    if not vehicle then return Joqer.Admin.Say(src, '~r~Aucun véhicule à proximité.') end
    local volume = tonumber(Joqer.TriggerClientCallback(src, 'joqer:admin:tankVolume', NetworkGetNetworkIdFromEntity(vehicle)))
    Entity(vehicle).state:set('fuelLevel', volume and volume > 0 and volume or Config.DefaultFuel, true)
    Joqer.Admin.Say(src, '~g~Plein effectué.')
end)

Joqer.Admin.Command('emptyfuel', function(src)
    local vehicle = vehicleOf(src)
    if not vehicle then return Joqer.Admin.Say(src, '~r~Aucun véhicule à proximité.') end
    Entity(vehicle).state:set('fuelLevel', 0.0, true)
    Joqer.Admin.Say(src, '~g~Réservoir vidé.')
end)

Joqer.Admin.Commands({ 'gotoxvehicle', 'gxv' }, function(src, args, name)
    local row, vehicle = vehicleById(src, args[1], name)
    if not row then return end
    if not vehicle then return Joqer.Admin.Say(src, ('~o~Le véhicule #%d est rangé au garage %s.'):format(row.id, tostring(row.garage))) end
    local coords = GetEntityCoords(vehicle)
    Joqer.Admin.Teleport(src, coords.x, coords.y, coords.z + 1.0)
end)

Joqer.Admin.Command('deletexvehicle', function(src, args)
    local row, vehicle = vehicleById(src, args[1], 'deletexvehicle')
    if not row then return end
    if vehicle then DeleteEntity(vehicle) end
    spawned[row.plate] = nil
    previousPositions[row.id] = nil
    MySQL.update.await('DELETE FROM `joqer_vehicles` WHERE `id` = ?', { row.id })
    TriggerEvent('joqer:vehicules:deleted', row.plate)
    Joqer.Admin.Say(src, ('~g~Véhicule #%d (%s) supprimé définitivement.'):format(row.id, row.plate))
    Joqer.Log('vehicules', '%s : /deletexvehicle #%d (%s)', src, row.id, row.plate)
end)

Joqer.Admin.Command('dvxvehicle', function(src, args)
    local row, vehicle = vehicleById(src, args[1], 'dvxvehicle')
    if not row then return end
    if not vehicle then return Joqer.Admin.Say(src, ('~r~Le véhicule #%d n\'est pas sorti.'):format(row.id)) end
    removeEntity(vehicle)
    Joqer.Admin.Say(src, ('~g~Véhicule #%d rangé au garage.'):format(row.id))
end)

Joqer.Admin.Command('repairxvehicle', function(src, args)
    local row, vehicle = vehicleById(src, args[1], 'repairxvehicle')
    if not row then return end
    if not vehicle then return Joqer.Admin.Say(src, ('~r~Le véhicule #%d n\'est pas sorti.'):format(row.id)) end
    repairEntity(src, vehicle)
    Joqer.Admin.Say(src, ('~g~Véhicule #%d réparé.'):format(row.id))
end)

Joqer.Admin.Commands({ 'bringxvehicle', 'bxv' }, function(src, args, name)
    local row, vehicle = vehicleById(src, args[1], name)
    if not row then return end
    local ped = GetPlayerPed(src)
    local here = GetEntityCoords(ped)
    if vehicle then
        local coords = GetEntityCoords(vehicle)
        previousPositions[row.id] = vector4(coords.x, coords.y, coords.z, GetEntityHeading(vehicle))
        SetEntityCoords(vehicle, here.x, here.y, here.z, false, false, false, false)
    else
        vehicle = createVehicle(row.model, vector4(here.x, here.y, here.z, GetEntityHeading(ped)))
        if not vehicle then return Joqer.Admin.Say(src, '~r~Impossible de faire apparaître ce véhicule.') end
        SetVehicleNumberPlateText(vehicle, row.plate)
        initState(vehicle, json.decode(row.props or '{}') or {})
        spawned[row.plate] = vehicle
        MySQL.update.await('UPDATE `joqer_vehicles` SET `stored` = 0, `impounded` = 0, `impound_reason` = NULL, `impound_until` = 0 WHERE `id` = ?', { row.id })
    end
    Joqer.Admin.Say(src, ('~g~Véhicule #%d (%s) amené.'):format(row.id, row.plate))
end)

Joqer.Admin.Command('bringbackxvehicle', function(src, args)
    local row, vehicle = vehicleById(src, args[1], 'bringbackxvehicle')
    if not row then return end
    local position = previousPositions[row.id]
    if not vehicle or not position then return Joqer.Admin.Say(src, ('~r~Aucune position précédente pour le véhicule #%d.'):format(row.id)) end
    SetEntityCoords(vehicle, position.x, position.y, position.z, false, false, false, false)
    SetEntityHeading(vehicle, position.w)
    previousPositions[row.id] = nil
    Joqer.Admin.Say(src, ('~g~Véhicule #%d (%s) remis à sa position précédente.'):format(row.id, row.plate))
end)

Joqer.Admin.Command('insertxvehicle', function(src, args)
    local vehicle = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if vehicle == 0 then return Joqer.Admin.Say(src, '~r~Vous devez être dans un véhicule.') end
    if persistentPlate(vehicle) then return Joqer.Admin.Say(src, '~o~Ce véhicule est déjà persistant.') end
    local model = args[1]
    if not isValidModelName(model) or GetHashKey(model) ~= GetEntityModel(vehicle) then return Joqer.Admin.Say(src, '~r~Modèle du véhicule inconnu.') end
    local id, plate = persist(src, vehicle, model)
    if not id then return end
    Joqer.Admin.Say(src, ('~g~Véhicule #%d rendu persistant (plaque %s).'):format(id, plate))
end, { hidden = true })

Joqer.Admin.Command('createxvehicle', function(src, args)
    if not args[1] then return Joqer.Admin.Say(src, '~r~Usage : /createxvehicle <modèle>') end
    local netId = Joqer.Vehicules.AdminSpawn(src, args[1])
    if not netId then return end
    local id, plate = persist(src, NetworkGetEntityFromNetworkId(netId), args[1])
    if not id then return end
    Joqer.Admin.Say(src, ('~g~Véhicule persistant #%d créé (plaque %s).'):format(id, plate))
end)

Joqer.Admin.Command('deletevehiclehere', function(src)
    local vehicle = vehicleOf(src)
    local plate = vehicle and persistentPlate(vehicle)
    if not plate then return Joqer.Admin.Say(src, '~r~Aucun véhicule persistant à proximité.') end
    local id = MySQL.scalar.await('SELECT `id` FROM `joqer_vehicles` WHERE `plate` = ?', { plate })
    DeleteEntity(vehicle)
    spawned[plate] = nil
    if id then previousPositions[id] = nil end
    MySQL.update.await('DELETE FROM `joqer_vehicles` WHERE `plate` = ?', { plate })
    TriggerEvent('joqer:vehicules:deleted', plate)
    Joqer.Admin.Say(src, ('~g~Véhicule %s supprimé définitivement.'):format(plate))
end, { hidden = true })
