local pending = {}
local nextId = 0
local EARLY_MS = 400

function Joqer.Action(src, duration, options, check, done, failed)
    local current = pending[src]
    if current and GetGameTimer() < current.readyAt + 5000 then
        Joqer.Notify(src, '~r~Vous êtes déjà occupé.')
        return false
    end
    if check and not check(src) then return false end
    nextId = nextId + 1
    pending[src] = { id = nextId, readyAt = GetGameTimer() + duration - EARLY_MS, check = check, done = done, failed = failed }
    TriggerClientEvent('joqer:core:action', src, nextId, duration, options)
    return true
end

function Joqer.IsBusy(src)
    local current = pending[src]
    return current ~= nil and GetGameTimer() < current.readyAt + 5000
end

RegisterNetEvent('joqer:core:actionDone', function(id, completed)
    local src = source
    local action = pending[src]
    if not action or action.id ~= id then return end
    pending[src] = nil
    if completed ~= true or GetGameTimer() < action.readyAt or not Joqer.GetCharacter(src) or (action.check and not action.check(src)) then
        if action.failed then action.failed(src) end
        return
    end
    action.done(src)
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    pending[src] = nil
end)

function Joqer.IsNear(src, target, distance)
    local a, b = GetPlayerPed(src), GetPlayerPed(target)
    if a == 0 or b == 0 or not Joqer.GetCharacter(target) or GetPlayerRoutingBucket(src) ~= GetPlayerRoutingBucket(target) then return false end
    return #(GetEntityCoords(a) - GetEntityCoords(b)) <= distance
end

function Joqer.NearestPlayer(src, distance, filter)
    local ped = GetPlayerPed(src)
    if ped == 0 then return nil end
    local here, bucket = GetEntityCoords(ped), GetPlayerRoutingBucket(src)
    local best, bestDistance = nil, distance
    for id, player in pairs(Joqer.GetPlayers()) do
        if id ~= src and player.character and GetPlayerRoutingBucket(id) == bucket and (not filter or filter(id)) then
            local other = GetPlayerPed(id)
            local gap = other ~= 0 and #(GetEntityCoords(other) - here) or math.huge
            if gap <= bestDistance then best, bestDistance = id, gap end
        end
    end
    return best
end

function Joqer.NearEntity(src, netId, entityType, distance)
    netId = math.tointeger(tonumber(netId))
    if not netId then return nil end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if not entity or entity == 0 or not DoesEntityExist(entity) or GetEntityType(entity) ~= entityType then return nil end
    if GetEntityRoutingBucket(entity) ~= GetPlayerRoutingBucket(src) then return nil end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(entity)) > distance then return nil end
    return entity
end

function Joqer.NearestVehicle(src, distance)
    local here, bucket = GetEntityCoords(GetPlayerPed(src)), GetPlayerRoutingBucket(src)
    local best, bestDistance = nil, distance
    for _, vehicle in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(vehicle) == bucket then
            local gap = #(GetEntityCoords(vehicle) - here)
            if gap <= bestDistance then best, bestDistance = vehicle, gap end
        end
    end
    return best
end

function Joqer.PlateOf(vehicle)
    return (tostring(GetVehicleNumberPlateText(vehicle) or ''):match('^%s*(.-)%s*$'))
end

function Joqer.CleanText(text, max)
    if type(text) ~= 'string' then return nil end
    text = text:gsub('[%c~<>]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if text == '' or not utf8.len(text) then return nil end
    if utf8.len(text) > max then text = text:sub(1, utf8.offset(text, max + 1) - 1) end
    return text
end
