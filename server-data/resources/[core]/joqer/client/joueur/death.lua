Joqer.Joueur = Joqer.Joueur or {}

local UI = {
    TIMER = '963ff61d38ab8830703771c5988df765c4521f5466c49375e5b75b73b2e3ff50',
    MEDIC = '053160c8d589a9d87038d43d5947b2aab20b70b343b95ade310905b61bc600f7',
    DETAILS_SENT = 'd417a0e9444ceeec86a241b3b51bd8ca2a2ae712c11d04942161bf772aad5abc',
    DOWNED = 'dd7e77899ab1a119def2a53911f652189f3446e5a6db33370f850ccfadfeba68',
    TOGGLE = 'e87de9da4adc1a936c65280798d1795fc7eefe695e8e5eb3b81b0ef67b3fe7df'
}

local CONTROL_RESPAWN, CONTROL_CALL, CONTROL_DETAILS, CONTROL_EXPAND = 38, 47, 246, 22
local DETAILS_MAX_LENGTH = 32
local REVIVE_GRACE_MS = 1500
local DISABLED_CONTROLS = {
    8, 9, 10, 11, 12, 13, 14, 15, 21, 22, 23, 24, 25, 30, 31, 32, 33, 34, 35, 36, 37, 45, 47, 55, 58,
    59, 60, 61, 62, 63, 64, 65, 66, 67, 69, 70, 71, 72, 73, 74, 75, 92, 105, 140, 141, 142, 143, 144,
    145, 154, 155, 261, 262, 263, 264, 278, 279, 280, 281, 282, 283, 284, 285, 329, 330, 331, 337, 338,
    339, 340, 341, 342, 343, 345, 346, 347, 352, 353, 354, 355, 356, 357
}
local DRIVING_CONTROLS = {
    8, 13, 31, 32, 33, 71, 72, 77, 78, 87, 88, 129, 130, 136, 139, 149, 150, 151, 196, 232, 233, 268, 269, 302
}
local ANIMS = {
    { 'missarmenian2', 'drunk_loop' },
    { 'missarmenian2', 'corpse_search_exit_ped' },
    { 'anim@gangops@morgue@table@', 'body_search' },
    { 'mini@cpr@char_b@cpr_def', 'cpr_pumpchest_idle' }
}
local ANIM = ANIMS[math.random(#ANIMS)]

local dead = false
local respawnAt = 0
local respawnAllowed = false
local requestedAt = 0
local lastCallAt = nil
local detailsSent = false
local detailsText = nil
local detailsOpen = false
local reviveGraceUntil = 0
local unfitToDrive = false

function Joqer.Joueur.IsDead()
    return dead
end

local function playDeadAnim(ped)
    if GetVehiclePedIsIn(ped, false) ~= 0 or IsEntityPlayingAnim(ped, ANIM[1], ANIM[2], 3) then return end
    if not HasAnimDictLoaded(ANIM[1]) then
        RequestAnimDict(ANIM[1])
        return
    end
    ClearPedTasksImmediately(ped)
    TaskPlayAnim(ped, ANIM[1], ANIM[2], 999.0, 999.0, -1, 1, 0, false, false, false)
end

local function resurrectInPlace()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, GetEntityHeading(ped), true, false)
    ped = PlayerPedId()
    SetEntityInvincible(ped, true)
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    return ped
end

local function sendDetails()
    detailsOpen = true
    local details = Joqer.Input('Donnez des détails')
    detailsOpen = false
    if not dead or type(details) ~= 'string' or details == '' then return end
    detailsSent, detailsText = true, details:sub(1, DETAILS_MAX_LENGTH)
    Joqer.SendNUI(UI.DETAILS_SENT, true)
end

local function deathLoop()
    while dead do
        Wait(0)
        local ped = PlayerPedId()
        if IsEntityDead(ped) then
            ped = resurrectInPlace()
        end
        SetPedCanBeTargetted(ped, false)
        for _, control in ipairs(DISABLED_CONTROLS) do
            DisableControlAction(0, control, true)
        end
        playDeadAnim(ped)
        if IsDisabledControlJustPressed(0, CONTROL_EXPAND) then
            Joqer.SendNUI(UI.TOGGLE, true)
        end
        local now = GetGameTimer()
        if not detailsSent and not detailsOpen and IsControlJustPressed(0, CONTROL_DETAILS) then
            CreateThread(sendDetails)
        end
        if IsDisabledControlJustPressed(0, CONTROL_CALL) and (not lastCallAt or now - lastCallAt >= JoqerConfig.Joueur.EmsCallCooldownSec * 1000) then
            lastCallAt = now
            TriggerServerEvent('joqer:joueur:callEms', detailsText)
        end
        if (respawnAllowed or now >= respawnAt) and now - requestedAt > 3000 and IsControlJustPressed(0, CONTROL_RESPAWN) then
            requestedAt = now
            if GetVehiclePedIsIn(ped, false) ~= 0 then
                Joqer.Notify('Vous sortez du véhicule...', 'warning')
                local coords = GetEntityCoords(ped)
                SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z, false, false, false)
            else
                TriggerServerEvent('joqer:joueur:respawn')
            end
        end
    end
end

local function onDeath()
    dead = true
    respawnAllowed = false
    lastCallAt = nil
    detailsSent, detailsText = false, nil
    local ped = PlayerPedId()
    local killerPed = GetPedSourceOfDeath(ped)
    local killer = killerPed ~= 0 and IsEntityAPed(killerPed) and IsPedAPlayer(killerPed) and GetPlayerServerId(NetworkGetPlayerIndexFromPed(killerPed)) or nil
    TriggerServerEvent('joqer:joueur:died', GetPedCauseOfDeath(ped), killer)
    local timeout = GetGameTimer() + 5000
    while GetEntitySpeed(ped) > 0.1 and GetGameTimer() < timeout do
        Wait(100)
    end
    resurrectInPlace()
    local delayMs = JoqerConfig.Joueur.RespawnDelaySec * 1000
    respawnAt = GetGameTimer() + delayMs
    Joqer.SendNUI(UI.MEDIC, false)
    Joqer.SendNUI(UI.DETAILS_SENT, false)
    Joqer.SendNUI(UI.DOWNED, false)
    Joqer.SendNUI(UI.TIMER, delayMs)
    deathLoop()
end

RegisterNetEvent('joqer:joueur:allowRespawn', function()
    if not dead then return end
    respawnAllowed = true
    Joqer.SendNUI(UI.MEDIC, true)
end)

RegisterNetEvent('joqer:joueur:revive', function(position)
    if not dead then return end
    dead = false
    respawnAllowed = false
    reviveGraceUntil = GetGameTimer() + REVIVE_GRACE_MS
    Joqer.SendNUI(UI.TIMER, 0)
    Joqer.SendNUI(UI.MEDIC, false)
    if position then
        DoScreenFadeOut(500)
        while not IsScreenFadedOut() do
            Wait(0)
        end
    end
    local ped = PlayerPedId()
    local coords = position or GetEntityCoords(ped)
    local heading = position and position.w or GetEntityHeading(ped)
    NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, heading, true, false)
    ped = PlayerPedId()
    StopAnimTask(ped, ANIM[1], ANIM[2], 8.0)
    ClearPedTasksImmediately(ped)
    SetPedCanBeTargetted(ped, true)
    SetEntityInvincible(ped, false)
    SetEntityHealth(ped, 200)
    ClearPedBloodDamage(ped)
    AnimpostfxStop('DeathFailOut')
    RemoveAnimDict(ANIM[1])
    if position then
        DoScreenFadeIn(500)
    end
    while GetGameTimer() < reviveGraceUntil do
        Wait(100)
        ped = PlayerPedId()
        if not dead and (IsEntityDead(ped) or IsPedFatallyInjured(ped)) then
            resurrectInPlace()
            SetEntityInvincible(PlayerPedId(), false)
            SetEntityHealth(PlayerPedId(), 200)
        end
    end
end)

RegisterNetEvent('joqer:joueur:unfitToDrive', function(unfit)
    unfit = unfit == true
    if unfitToDrive == unfit then return end
    unfitToDrive = unfit
    if not unfit then return end
    CreateThread(function()
        local warned = false
        while unfitToDrive do
            local ped = PlayerPedId()
            SetCanPedEquipAllWeapons(ped, false)
            DisableControlAction(0, 140, true)
            DisableControlAction(0, 141, true)
            DisableControlAction(0, 142, true)
            local vehicle = GetVehiclePedIsIn(ped, false)
            if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
                for _, control in ipairs(DRIVING_CONTROLS) do
                    DisableControlAction(0, control, true)
                end
                if not warned then
                    warned = true
                    Joqer.Notify('Vous n\'êtes pas en état de conduire', 'error')
                end
            end
            Wait(0)
        end
        SetCanPedEquipAllWeapons(PlayerPedId(), true)
    end)
end)

CreateThread(function()
    while true do
        Wait(500)
        if not dead and Joqer.IsLoaded() and GetGameTimer() >= reviveGraceUntil and IsEntityDead(PlayerPedId()) then
            onDeath()
        end
    end
end)
