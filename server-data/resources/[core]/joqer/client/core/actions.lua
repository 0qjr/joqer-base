RegisterNetEvent('joqer:core:action', function(id, duration, options)
    options = options or {}
    Joqer.Inventaire.Close()
    local completed = Joqer.Progress(duration, options)
    TriggerServerEvent('joqer:core:actionDone', id, completed)
end)

function Joqer.LoadAnim(dict)
    if not DoesAnimDictExist(dict) then return false end
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > timeout then return false end
        Wait(0)
    end
    return true
end

function Joqer.LoadModel(model)
    local hash = type(model) == 'number' and model or GetHashKey(model)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local timeout = GetGameTimer() + 10000
    while not HasModelLoaded(hash) do
        if GetGameTimer() > timeout then return nil end
        Wait(0)
    end
    return hash
end

function Joqer.TakeControl(entity, timeoutMs)
    if NetworkHasControlOfEntity(entity) then return true end
    local deadline = GetGameTimer() + (timeoutMs or 1500)
    while not NetworkHasControlOfEntity(entity) and GetGameTimer() < deadline do
        NetworkRequestControlOfEntity(entity)
        Wait(10)
    end
    return NetworkHasControlOfEntity(entity)
end

function Joqer.EntityFromNet(netId, timeoutMs)
    local deadline = GetGameTimer() + (timeoutMs or 2000)
    while not NetworkDoesEntityExistWithNetworkId(netId) do
        if GetGameTimer() > deadline then return nil end
        Wait(50)
    end
    local entity = NetworkGetEntityFromNetworkId(netId)
    return entity ~= 0 and entity or nil
end

function Joqer.ClosestPlayer(distance)
    local here = GetEntityCoords(PlayerPedId())
    local best, bestPed, bestDistance
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local ped = GetPlayerPed(player)
            local gap = #(GetEntityCoords(ped) - here)
            if gap <= (bestDistance or distance) then best, bestPed, bestDistance = GetPlayerServerId(player), ped, gap end
        end
    end
    return best, bestPed, bestDistance
end

function Joqer.DrawText3D(coords, text, scale)
    local onScreen, x, y = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z)
    if not onScreen then return end
    SetTextScale(0.0, scale or 0.35)
    SetTextFont(4)
    SetTextColour(255, 255, 255, 230)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end
