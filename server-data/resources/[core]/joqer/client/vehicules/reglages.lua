Joqer.Vehicules = Joqer.Vehicules or {}

local HANDLING = 'CHandlingData'
local models = {}
local byHash = {}
local originals = {}

local function load(list)
    models, byHash = type(list) == 'table' and list or {}, {}
    for model, entry in pairs(models) do byHash[joaat(model)] = entry end
end

function Joqer.Vehicules.SetHandling(vehicle, key, value)
    local hash = GetEntityModel(vehicle)
    originals[hash] = originals[hash] or {}
    if originals[hash][key] == nil then originals[hash][key] = GetVehicleHandlingFloat(vehicle, HANDLING, key) end
    SetVehicleHandlingFloat(vehicle, HANDLING, key, (value or originals[hash][key]) + 0.0)
end

function Joqer.Vehicules.GetHandling(vehicle, key)
    return GetVehicleHandlingFloat(vehicle, HANDLING, key)
end

local function apply(vehicle)
    local hash = GetEntityModel(vehicle)
    local entry = byHash[hash]
    for _, field in ipairs(JoqerConfig.Vehicules.Conduite) do
        local value = entry and entry.conduite and entry.conduite[field.key]
        if value or (originals[hash] and originals[hash][field.key]) then Joqer.Vehicules.SetHandling(vehicle, field.key, value) end
    end
    if entry and entry.vitesse then SetVehicleMaxSpeed(vehicle, entry.vitesse / 3.6) else SetVehicleMaxSpeed(vehicle, 0.0) end
end

function Joqer.Vehicules.Reglages()
    return models
end

RegisterNetEvent('joqer:vehicules:reglages', function(list)
    load(list)
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    if vehicle ~= 0 then apply(vehicle) end
end)

CreateThread(function()
    while not Joqer.IsLoaded() do Wait(500) end
    load(Joqer.TriggerCallback('joqer:vehicules:reglages'))
    local current = 0
    while true do
        Wait(500)
        local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
        if vehicle ~= current then
            current = vehicle
            if vehicle ~= 0 and (byHash[GetEntityModel(vehicle)] or originals[GetEntityModel(vehicle)]) then apply(vehicle) end
        end
    end
end)
