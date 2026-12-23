local RANGE = 45.0

local shown = {}

local function remove(id)
    local entry = shown[id]
    if not entry then return end
    shown[id] = nil
    if entry.ped ~= 0 and DoesEntityExist(entry.ped) then DeleteEntity(entry.ped) end
end

local function show(id, info, key)
    shown[id] = { ped = 0, key = key }
    local hash = Joqer.LoadModel(info.modele)
    if not hash or not IsModelAPed(hash) or not shown[id] then return end
    local ped = CreatePed(4, hash, info.x, info.y, info.z - 1.0, info.h, false, false)
    SetModelAsNoLongerNeeded(hash)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedDefaultComponentVariation(ped)
    TaskStartScenarioInPlace(ped, info.scenario or 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
    if shown[id] then shown[id].ped = ped else DeleteEntity(ped) end
end

CreateThread(function()
    while true do
        Wait(1000)
        local here, routing, wanted = GetEntityCoords(PlayerPedId()), Joqer.Markers.Routing(), {}
        for id, marker in pairs(Joqer.Markers.All()) do
            local info = type(marker.actionDetails) == 'table' and marker.actionDetails.ped
            if type(info) == 'table' and info.modele and (marker.position.routing == nil or marker.position.routing == routing) and #(here - vector3(info.x, info.y, info.z)) < RANGE then
                local key = ('%s|%s|%.2f|%.2f|%.2f|%.1f'):format(info.modele, info.scenario or '', info.x, info.y, info.z, info.h or 0.0)
                wanted[id] = true
                if shown[id] and shown[id].key ~= key then remove(id) end
                if not shown[id] then show(id, info, key) end
            end
        end
        for id in pairs(shown) do if not wanted[id] then remove(id) end end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(shown) do remove(id) end
end)
