local MAX_DISTANCE = 10.0

local function nearEntity(src, netId)
    if type(netId) ~= 'number' then return nil end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity == 0 or not DoesEntityExist(entity) then return nil end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(entity)) > MAX_DISTANCE then return nil end
    return entity
end

local function staffOnDuty(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin ~= nil and Joqer.Admin.IsStaffMode(src)
end

RegisterNetEvent('joqer:menus:deleteEntity', function(netId)
    local src = source
    if not staffOnDuty(src) then return end
    local entity = nearEntity(src, netId)
    if not entity then return end
    if GetEntityType(entity) == 1 and IsPedAPlayer(entity) then return end
    DeleteEntity(entity)
end)

RegisterNetEvent('joqer:menus:toggleLock', function(netId)
    local src = source
    if not staffOnDuty(src) then return end
    local vehicle = nearEntity(src, netId)
    if not vehicle or GetEntityType(vehicle) ~= 2 then return end
    local locked = GetVehicleDoorLockStatus(vehicle) ~= 2
    SetVehicleDoorsLocked(vehicle, locked and 2 or 1)
    TriggerClientEvent('joqer:vehicules:lockFeedback', -1, netId, locked)
    Joqer.Notify(src, locked and '~r~Véhicule verrouillé' or '~g~Véhicule déverrouillé', nil, 2500)
end)

RegisterNetEvent('joqer:menus:ejectDead', function(netId)
    local src = source
    if not Joqer.GetCharacter(src) or (Joqer.Joueur and Joqer.Joueur.IsDead(src)) then return end
    local vehicle = nearEntity(src, netId)
    if not vehicle or GetEntityType(vehicle) ~= 2 then return end
    for _, id in ipairs(GetPlayers()) do
        local target = tonumber(id)
        local ped = GetPlayerPed(target)
        if GetVehiclePedIsIn(ped, false) == vehicle and Joqer.Joueur and Joqer.Joueur.IsDead(target) then
            TriggerClientEvent('joqer:menus:leaveVehicle', target)
        end
    end
end)
