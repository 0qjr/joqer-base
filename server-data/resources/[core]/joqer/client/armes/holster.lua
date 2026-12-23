local Config = JoqerConfig.Armes
local UNARMED = joaat('WEAPON_UNARMED')
local PISTOL_DICT = 'reaction@intimidation@1h'
local KNIFE_DICT = 'anim@melee@switchblade@holster'

local function u32(hash)
    return hash & 0xFFFFFFFF
end

local namesByHash = {}
for _, weapon in ipairs(Config.Weapons) do namesByHash[u32(joaat(weapon.name))] = weapon.name end

local canFire = true
local previous

local function loadDict(dict)
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < timeout do Wait(0) end
end

local function playPistol(ped, hash, clip)
    local coords = GetEntityCoords(ped)
    TaskPlayAnimAdvanced(ped, PISTOL_DICT, clip, coords.x, coords.y, coords.z, 0.0, 0.0, GetEntityHeading(ped), 8.0, 3.0, -1, 50, 0.0, false, false)
    Wait(1000)
    SetCurrentPedWeapon(ped, hash, true)
    Wait(2000)
    StopAnimTask(PlayerPedId(), PISTOL_DICT, clip, 8.0)
end

local function playKnife(ped, clip)
    TaskPlayAnim(ped, KNIFE_DICT, clip, 8.0, 2.0, -1, 50, 0.0, false, false, false)
    Wait(2000)
    StopAnimTask(PlayerPedId(), KNIFE_DICT, clip, 8.0)
end

local function skipAnimation(ped)
    local parachute = GetPedParachuteState(ped)
    return not Joqer.IsLoaded() or not IsPedHuman(ped) or IsEntityDead(ped) or IsPedFatallyInjured(ped)
        or parachute == 1 or parachute == 2 or IsPedFalling(ped) or IsPedInParachuteFreeFall(ped)
end

local function animate(ped, hash)
    local drawing = u32(hash) ~= u32(UNARMED)
    local name = namesByHash[u32(drawing and hash or previous)]
    if Config.NoAnimation[namesByHash[u32(hash)] or ''] then return end
    canFire = false
    loadDict(PISTOL_DICT)
    loadDict(KNIFE_DICT)
    if name and Config.Knives[name] then
        StopAnimTask(ped, KNIFE_DICT, drawing and 'holster' or 'unholster', 8.0)
        playKnife(ped, drawing and 'unholster' or 'holster')
    else
        playPistol(ped, hash, drawing and 'intro' or 'outro')
    end
    SetCurrentPedWeapon(ped, hash, true)
    RemoveAnimDict(PISTOL_DICT)
    RemoveAnimDict(KNIFE_DICT)
    canFire = true
end

CreateThread(function()
    while true do
        Wait(200)
        local ped = PlayerPedId()
        local hash = GetSelectedPedWeapon(ped)
        if previous == nil or IsPedInAnyVehicle(ped, false) or u32(previous) == u32(hash) then
            previous = hash
        else
            if not skipAnimation(ped) then animate(ped, hash) end
            previous = hash
        end
    end
end)

CreateThread(function()
    while true do
        if canFire then
            Wait(50)
        else
            DisableControlAction(0, 25, true)
            DisablePlayerFiring(PlayerId(), true)
            Wait(0)
        end
    end
end)
