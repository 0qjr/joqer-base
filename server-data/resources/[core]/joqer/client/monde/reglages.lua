local Config = JoqerConfig.Monde

CreateThread(function()
    local player = PlayerId()
    SetAudioFlag('LoadMPData', true)
    SetAudioFlag('PoliceScannerDisabled', true)
    if GetGameBuildNumber() >= 2189 then
        LockRadioStation('RADIO_27_DLC_PRHEI4', false)
    end
    UpdateUnlockableDjRadioTracks(true)
    for _, unlock in ipairs(Config.RadioUnlocks) do
        UnlockRadioStationTrackList(unlock[1], unlock[2])
    end
    ToggleStealthRadar(false)
    DisplayCash(false)
    DisableIdleCamera(true)
    NetworkSetFriendlyFireOption(true)
    ExtendWorldBoundaryForPlayer(-15000.0, -15000.0, -15000.0)
    ExtendWorldBoundaryForPlayer(15000.0, 15000.0, 15000.0)
    SetFlashLightKeepOnWhileMoving(true)
    for _, kill in ipairs(Config.StealthKills) do
        RemoveStealthKill(kill, false)
    end
    SetAmbientZoneStatePersistent('collision_ybmrar', false, true)
    SetWeaponsNoAutoswap(true)
    SetWeaponsNoAutoreload(true)
    SetAutoGiveParachuteWhenEnterPlane(player, false)
    while true do
        InvalidateVehicleIdleCam()
        DisablePlayerVehicleRewards(player)
        if GetProfileSetting(0) ~= 3 then
            SetPlayerTargetingMode(3)
        end
        for _, component in ipairs(Config.HiddenHud) do
            HideHudComponentThisFrame(component)
        end
        Wait(0)
    end
end)

CreateThread(function()
    local lastPed = 0
    while true do
        local ped = PlayerPedId()
        if ped ~= lastPed then
            lastPed = ped
            for flag, value in pairs(Config.PedFlags) do
                SetPedConfigFlag(ped, flag, value)
            end
            SetCanAttackFriendly(ped, true, false)
            SetPedDiesInWater(ped, true)
        end
        for _, active in ipairs(GetActivePlayers()) do
            SetPedSuffersCriticalHits(GetPlayerPed(active), false)
        end
        Wait(1000)
    end
end)

CreateThread(function()
    local player = PlayerId()
    while true do
        SetPlayerHealthRechargeMultiplier(player, 0.0)
        SetPlayerHealthRechargeLimit(player, 0.0)
        Wait(300)
    end
end)

CreateThread(function()
    while true do
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped and GetEntitySpeed(vehicle) > 1.0 and IsPedArmed(ped, 4) then
            DisableControlAction(0, 68, true)
            DisableControlAction(0, 69, true)
            DisablePlayerFiring(PlayerId(), true)
            Wait(0)
        else
            Wait(250)
        end
    end
end)
