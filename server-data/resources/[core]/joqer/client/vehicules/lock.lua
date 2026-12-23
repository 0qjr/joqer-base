local Config = JoqerConfig.Vehicules
local KEY_FOB_DICT = 'anim@mp_player_intmenu@key_fob@'
local KEY_FOB_CLIP = 'fob_click'
local KEY_FOB_PROP = 'p_car_keys_01'

local function findVehicle()
    local position = GetEntityCoords(PlayerPedId())
    local closest, closestDistance = 0, Config.LockDistance
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        local distance = #(position - GetEntityCoords(vehicle))
        if distance < closestDistance then
            closest, closestDistance = vehicle, distance
        end
    end
    return closest
end

local function playKeyFob()
    local ped = PlayerPedId()
    local model = GetHashKey(KEY_FOB_PROP)
    RequestAnimDict(KEY_FOB_DICT)
    RequestModel(model)
    local deadline = GetGameTimer() + 2000
    while (not HasAnimDictLoaded(KEY_FOB_DICT) or not HasModelLoaded(model)) and GetGameTimer() < deadline do
        Wait(10)
    end
    if not HasAnimDictLoaded(KEY_FOB_DICT) or not HasModelLoaded(model) then
        return
    end
    local prop = CreateObject(model, 0.0, 0.0, 0.0, true, true, false)
    AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, 57005), 0.09, 0.03, -0.02, -76.0, 13.0, 28.0, true, true, false, true, 1, true)
    TaskPlayAnim(ped, KEY_FOB_DICT, KEY_FOB_CLIP, 8.0, -8.0, -1, 48, 0.0, false, false, false)
    Wait(math.floor(GetAnimDuration(KEY_FOB_DICT, KEY_FOB_CLIP) * 1000))
    DeleteEntity(prop)
    SetModelAsNoLongerNeeded(model)
    RemoveAnimDict(KEY_FOB_DICT)
end

RegisterNetEvent('joqer:vehicules:lockFeedback', function(netId, locked)
    if not NetworkDoesEntityExistWithNetworkId(netId) or not NetworkHasControlOfNetworkId(netId) then
        return
    end
    local vehicle = NetToVeh(netId)
    if locked then
        PlayVehicleDoorCloseSound(vehicle, 1)
    else
        PlayVehicleDoorOpenSound(vehicle, 0)
    end
    StartVehicleHorn(vehicle, 100, GetHashKey('HELDDOWN'), false)
    for _ = 1, 2 do
        SetVehicleLights(vehicle, 2)
        Wait(200)
        SetVehicleLights(vehicle, 0)
        Wait(200)
    end
end)

RegisterCommand('lockvehicle', function()
    if not Joqer.IsLoaded() or IsNuiFocused() then
        return
    end
    local vehicle = findVehicle()
    if vehicle == 0 or not NetworkGetEntityIsNetworked(vehicle) then
        Joqer.Notify('~r~Rien à ouvrir/fermer proche de vous...')
        return
    end
    CreateThread(function()
        local locked = Joqer.TriggerCallback('joqer:vehicules:toggleLock', VehToNet(vehicle))
        if locked ~= nil and GetVehiclePedIsIn(PlayerPedId(), false) == 0 then
            playKeyFob()
        end
    end)
end, false)

RegisterKeyMapping('lockvehicle', '🚗 Verrouiller la voiture/porte la plus proche', 'keyboard', Config.LockKey)
