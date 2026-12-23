local Config = JoqerConfig.Monde

local DENSITIES = {
    SetParkedVehicleDensityMultiplierThisFrame,
    SetRandomVehicleDensityMultiplierThisFrame,
    SetVehicleDensityMultiplierThisFrame,
    SetPedDensityMultiplierThisFrame
}

CreateThread(function()
    local player = PlayerId()
    SetCreateRandomCops(false)
    SetCreateRandomCopsNotOnScenarios(false)
    SetCreateRandomCopsOnScenarios(false)
    SetMaxWantedLevel(0)
    for service = 1, Config.DispatchServices do
        EnableDispatchService(service, false)
    end
    ClearPlayerWantedLevel(player)
    SetRandomBoats(true)
    SetGarbageTrucks(true)
    for _, scenario in ipairs(Config.ScenarioTypesOff) do
        SetScenarioTypeEnabled(scenario, false)
    end
    for _, group in ipairs(Config.ScenarioGroupsOff) do
        SetScenarioGroupEnabled(group, false)
    end
    for _, group in ipairs(Config.ScenarioGroupsOn) do
        SetScenarioGroupEnabled(group, true)
    end
end)

CreateThread(function()
    while true do
        local density = Config.DensitePnj * (GlobalState.NpcDensity or 1.0)
        if GlobalState.NpcBlocked or (GlobalState.joueurs or 0) > Config.JoueursMaxAvecPnj then
            density = 0.0
        end
        for _, apply in ipairs(DENSITIES) do
            apply(density)
        end
        Wait(density == 1.0 and 3000 or 0)
    end
end)

CreateThread(function()
    local handled = {}
    local allowed = nil
    while true do
        if allowed ~= (GlobalState.DisableCarjacking == false) then
            allowed = GlobalState.DisableCarjacking == false
            handled = {}
        end
        for _, ped in ipairs(GetGamePool('CPed')) do
            if not handled[ped] then
                handled[ped] = true
                SetPedDropsWeaponsWhenDead(ped, false)
                SetPedCanBeDraggedOut(ped, allowed and not IsPedAPlayer(ped))
            end
        end
        Wait(1000)
    end
end)
