local Config = JoqerConfig.Coffres
local REACH = 6.0

local function identityOf(vehicle)
    local plate = Joqer.PlateOf(vehicle)
    if Joqer.Vehicules.IsPersistent(vehicle) then return plate, true end
    local state = Entity(vehicle).state
    if not state.coffre then state:set('coffre', ('%s-%06X'):format(plate, math.random(0, 0xFFFFFF)), false) end
    return state.coffre, false
end

function Joqer.Coffres.VehicleSize(name, part)
    if part == 'gants' then return Config.Vehicules.gants end
    local base = Config.Vehicules.modeles[name:lower()] or Config.Vehicules.coffre
    local custom = Joqer.Vehicules.Reglages.Of(GetHashKey(name))
    return custom and { slots = custom.slots or base.slots, poids = custom.poids or base.poids } or base
end

local function sizeOf(vehicle, part)
    if part == 'gants' then return Config.Vehicules.gants end
    local model = GetEntityModel(vehicle)
    local base = Config.Vehicules.types[GetVehicleType(vehicle)] or Config.Vehicules.coffre
    for name, size in pairs(Config.Vehicules.modeles) do
        if GetHashKey(name) == model then base = size end
    end
    local custom = Joqer.Vehicules.Reglages.Of(model)
    return custom and { slots = custom.slots or base.slots, poids = custom.poids or base.poids } or base
end

local function moveBoot(vehicle, open)
    local owner = NetworkGetEntityOwner(vehicle)
    if owner and owner > 0 then TriggerClientEvent('joqer:coffres:boot', owner, NetworkGetNetworkIdFromEntity(vehicle), open) end
end

RegisterNetEvent('joqer:coffres:trunk', function(netId)
    local src = source
    local vehicle = Joqer.NearEntity(src, netId, 2, REACH)
    if not vehicle or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return end
    if GetVehicleDoorLockStatus(vehicle) == 2 and not Joqer.Admin.HasBypass(src) then return Joqer.Notify(src, '~r~Le véhicule est verrouillé.') end
    local id, persistent = identityOf(vehicle)
    local size = sizeOf(vehicle, 'coffre')
    local opened = Joqer.Coffres.Open(src, 'trunk-' .. id, {
        kind = 'trunk', label = 'Coffre ' .. Joqer.PlateOf(vehicle), slots = size.slots, poids = size.poids, persistent = persistent,
        check = function(player)
            return DoesEntityExist(vehicle) and Joqer.NearEntity(player, netId, 2, REACH) == vehicle and GetVehiclePedIsIn(GetPlayerPed(player), false) == 0
                and (GetVehicleDoorLockStatus(vehicle) ~= 2 or Joqer.Admin.HasBypass(player))
        end,
        onClose = function() if DoesEntityExist(vehicle) then moveBoot(vehicle, false) end end
    })
    if opened then moveBoot(vehicle, true) end
end)

RegisterNetEvent('joqer:coffres:glovebox', function()
    local src = source
    local ped = GetPlayerPed(src)
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 then return end
    local function inFront(player)
        local other = GetPlayerPed(player)
        return DoesEntityExist(vehicle) and (GetPedInVehicleSeat(vehicle, -1) == other or GetPedInVehicleSeat(vehicle, 0) == other)
    end
    if not inFront(src) then return Joqer.Notify(src, '~r~Il faut être à l\'avant du véhicule.') end
    local id, persistent = identityOf(vehicle)
    local size = sizeOf(vehicle, 'gants')
    Joqer.Coffres.Open(src, 'glovebox-' .. id, { kind = 'glovebox', label = 'Boîte à gants', slots = size.slots, poids = size.poids, persistent = persistent, check = inFront })
end)

AddEventHandler('joqer:vehicules:deleted', function(plate)
    Joqer.Coffres.Delete('trunk-' .. plate)
    Joqer.Coffres.Delete('glovebox-' .. plate)
end)

AddEventHandler('joqer:vehicules:persisted', function(vehicle, plate)
    local id = Entity(vehicle).state.coffre
    if not id then return end
    Joqer.Coffres.Rename('trunk-' .. id, 'trunk-' .. plate, true)
    Joqer.Coffres.Rename('glovebox-' .. id, 'glovebox-' .. plate, true)
    Entity(vehicle).state:set('coffre', nil, false)
end)
