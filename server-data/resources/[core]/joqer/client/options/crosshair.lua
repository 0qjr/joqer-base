local Actions = {
    state = '8fe596f6ab6cafb357013046fc8a424026e9b62a8e4dfcb31369f364aface70d',
    hit = 'd35cbf4493e319ff89f132d40b93fdbd663d0b22d400210b77d14a820c50cca8'
}

local HUD_RETICLE = 14
local WEAPON_FIREARMS = 4
local MOVING_SPEED = 0.5

local function isPauseOpen()
    return Joqer.Hud ~= nil and Joqer.Hud.IsPauseOpen ~= nil and Joqer.Hud.IsPauseOpen()
end

local function shouldShow(ped)
    return Joqer.IsLoaded() and Joqer.Options.Get('crosshair') == true and not IsHudHidden() and not isPauseOpen()
        and IsPedArmed(ped, WEAPON_FIREARMS) and not IsPedInAnyVehicle(ped, false)
end

CreateThread(function()
    local visible, moving, firing = false, false, false
    while true do
        local ped = PlayerPedId()
        local show = Joqer.IsNUIReady() and shouldShow(ped)
        local nextMoving = show and GetEntitySpeed(ped) > MOVING_SPEED
        local nextFiring = show and IsPedShooting(ped)
        if show ~= visible or nextMoving ~= moving or nextFiring ~= firing then
            visible, moving, firing = show, nextMoving, nextFiring
            Joqer.SendNUI(Actions.state, { visible = visible, moving = moving, firing = firing })
        end
        if show then
            HideHudComponentThisFrame(HUD_RETICLE)
            Wait(0)
        else
            Wait(200)
        end
    end
end)

AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' then return end
    local victim, attacker = args[1], args[2]
    local ped = PlayerPedId()
    if attacker ~= ped or victim == ped or not IsEntityAPed(victim) then return end
    if Joqer.Options.Get('crosshair') ~= true then return end
    Joqer.SendNUI(Actions.hit, { fatal = IsPedDeadOrDying(victim, true) })
end)
