local Actions = {
    hudVisible = '265bdd640964275a5c43873ebd6279ec39744468afd07a4bfdc6a009b3fa1008',
    minimapVisible = 'eda0534cdeeb9e7eb76852cf05a7ea41da034cd54f70057a3ff57e0571b5bc24',
    pauseVisible = '798e8c27fb9b9d0e38c3442b274b7aee02c6334ab833c50ebe87a178c1c5a71e',
    openCharacterSelect = 'f146eb784d756e725d3661f1376201b9c476c84872db66c6e75aa7195384622c',
    pauseData = 'd1116e60f1e41857652a46c9902af7cbdfecd9617e79c48577bebcb21825483d',
    pmmsState = '5fead3b36e26602974bed5c8acedba911fe27a79d87f812c9ded8ef237af5639',
    position = 'fba2028dcda2afe4c194d302fdc1d2173d57b43d51eab0a3a3e698ba2d052662',
    vitals = '4aee7ba24f37600dca71c751bed12021adbe110c31ed3901d78bb8c37e4fb0d8',
    needs = 'bd003dda247e7fa2c2b5d19d24d318534a393937c3922762b42a1a2f5a04603c',
    street = '7cd5152ada36e1e41594af4161e0e2fdc2b69557d59486872c857865f4778e9b',
    ammo = '7d7004ac42e202c7b6022cc80a9e2a5ae958d9447d84546ed8e85c8dac4290dc',
    help = '29c0199e5e103f98c01e3c406956f3944ce81f67fd7e1a91e3501a8a0ad700c9',
    enlarged = '9a2d64811fa1175e26a3664ce7fe746198ed0134511842791b51cf0b0ad4b5ee',
    gameHour = '2b85074e5539224e52f8f206394b6d73f37cb1b7b02dfacb4223dbbe5cf9b45f',
    waypoint = '2f903a03374ae377e17e5ba9d8a3b3c6b936bda21acbe89fc7b88bac6ce76325'
}

local Callbacks = {
    gtaSettings = 'joqer:hud:parametresGta',
    pauseVolume = '4782d56f2d02f7b2c8323ec4ecaddcb85d87a54ba456c7fd81590859f501d273',
    pauseQuit = '0dd0420ffbbd31a43139b89d572661187a2d82aa002b65bd5fd8e0e69f50f386',
    waypoint = '2f903a03374ae377e17e5ba9d8a3b3c6b936bda21acbe89fc7b88bac6ce76325'
}

local INPUT_FRONTEND_PAUSE = 199
local INPUT_FRONTEND_PAUSE_ALTERNATE = 200
local INPUT_MULTIPLAYER_INFO = 20
local WAYPOINT_SPRITE = 8
local FE_MENU_KEYMAPPING = GetHashKey('FE_MENU_VERSION_LANDING_KEYMAPPING_MENU')
local FE_MENU_SETTINGS = GetHashKey('FE_MENU_VERSION_LANDING_MENU')
local GAME_MENU_COOLDOWN_MS = 500

local lastSent = {}
local helpText = nil
local helpUntil = 0
local pauseOpen = false
local pauseLocked = false
local pauseVolume = 50
local minimapVisible = false
local lastPosition = { x = 0.0, y = 0.0, z = 0.0, playerHeading = 0.0, heading = 0.0 }

Joqer.Hud = {}

function Joqer.Hud.ShowHelp(text)
    helpText = text
    helpUntil = GetGameTimer() + JoqerConfig.Hud.HelpDurationMs
end

function Joqer.Hud.IsPauseOpen()
    return pauseOpen
end

local function sendIfChanged(action, data)
    local encoded = json.encode(data)
    if lastSent[action] == encoded then return end
    lastSent[action] = encoded
    Joqer.SendNUI(action, data)
end

local function percent(value)
    return math.floor(math.max(0, math.min(100, tonumber(value) or 100)) + 0.5)
end

local function isGameMenuOpen()
    if not IsPauseMenuActive() then return false end
    local version = GetCurrentFrontendMenuVersion()
    return version == FE_MENU_KEYMAPPING or version == FE_MENU_SETTINGS
end

local function isHudHidden()
    return not Joqer.IsLoaded() or IsHudHidden() or isGameMenuOpen()
end

local function readVitals(ped)
    local armor = GetPedArmour(ped)
    return {
        health = GetEntityHealth(ped) - 100,
        armor = armor > 0 and armor or nil,
        inVehicle = IsPedInAnyVehicle(ped, false)
    }
end

local function readNeeds()
    local state = LocalPlayer.state
    local character = Joqer.PlayerData.character or {}
    return {
        food = percent(state.hunger or character.hunger),
        water = percent(state.thirst or character.thirst)
    }
end

local function readAmmo(ped)
    if not IsPedArmed(ped, 4) then return nil end
    local _, weapon = GetCurrentPedWeapon(ped, true)
    local _, clip = GetAmmoInClip(ped, weapon)
    local total = GetAmmoInPedWeapon(ped, weapon)
    return {
        clip = clip,
        maxClip = GetMaxAmmoInClip(ped, weapon, true),
        reserve = math.max(0, total - clip),
        aiming = IsPlayerFreeAiming(PlayerId())
    }
end

local function readStreet(ped)
    local coords = GetEntityCoords(ped)
    local streetHash, crossingHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local names = {}
    if streetHash ~= 0 then names[#names + 1] = GetStreetNameFromHashKey(streetHash) end
    if crossingHash ~= 0 then names[#names + 1] = GetStreetNameFromHashKey(crossingHash) end
    return table.concat(names, ' & ')
end

local function readHelp()
    if not helpText or GetGameTimer() > helpUntil then return {} end
    local parts = {}
    local cursor = 1
    for start, control, finish in helpText:gmatch('()~(%d+)~()') do
        if start > cursor then
            parts[#parts + 1] = { t = 'text', v = helpText:sub(cursor, start - 1) }
        end
        parts[#parts + 1] = { t = 'key', v = GetControlInstructionalButton(0, tonumber(control), true) }
        cursor = finish
    end
    if cursor <= #helpText then
        parts[#parts + 1] = { t = 'text', v = helpText:sub(cursor) }
    end
    return parts
end

local function readWaypoint()
    if not IsWaypointActive() then return nil end
    local coords = GetBlipInfoIdCoord(GetFirstBlipInfoId(WAYPOINT_SPRITE))
    return { x = coords.x, y = coords.y }
end

local function shouldShowMinimap(ped)
    if isHudHidden() then return false end
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 and (GetPedInVehicleSeat(vehicle, -1) == ped or GetPedInVehicleSeat(vehicle, 0) == ped) then
        return true
    end
    return JoqerConfig.Hud.MinimapAlways == true
end

local function sendPauseData()
    local data = Joqer.TriggerCallback('joqer:hud:pauseData') or {}
    local character = Joqer.PlayerData.character or {}
    local name = character.firstname and (character.firstname .. ' ' .. character.lastname) or 'Non disponible'
    Joqer.SendNUI(Actions.pauseData, {
        name = name,
        id = character.id or -1,
        routing = data.routing or 0,
        discord = data.discord and data.discord ~= '' and data.discord or 'Non disponible',
        playerCount = ('%d/%d Joueurs'):format(data.players or 0, data.maxPlayers or 0)
    })
end

local function openPause()
    if pauseOpen then return end
    Joqer.Inventaire.Close()
    pauseOpen = true
    Joqer.SendNUI(Actions.pauseVisible, { visible = true })
    Joqer.SendNUI(Actions.pmmsState, { active = false, volume = pauseVolume })
    Joqer.SetFocus('pausemenu', true, true, true)
    CreateThread(sendPauseData)
end

local function closePause()
    if not pauseOpen or pauseLocked then return end
    pauseOpen = false
    Joqer.SetFocus('pausemenu', false)
    Joqer.SendNUI(Actions.pauseVisible, { visible = false })
end

Joqer.Hud.ClosePause = closePause

function Joqer.Hud.OpenSelection()
    pauseLocked = true
    pauseOpen = true
    Joqer.SendNUI(Actions.pauseVisible, { visible = true })
    Joqer.SendNUI(Actions.openCharacterSelect, {})
    Joqer.SetFocus('pausemenu', true, true, true)
    CreateThread(sendPauseData)
end

function Joqer.Hud.CloseSelection()
    pauseLocked = false
    closePause()
end

for _, action in ipairs({
    'cd66eb689605fc7c7a3d4052b012d87c4c7efb31c51710d07843cc5eb4868ac1',
    'c4d63d8d54086c2432a2804daed678b5fbc60e998472adeddf54747515e1706a',
    '67e9d265d5dde8187cfde49cc9d032b3994ea86d2114e8782645ded34e0d0e71'
}) do
    Joqer.RegisterNUI(action, function() end)
end

Joqer.RegisterNUI(Callbacks.pauseVolume, function(data)
    pauseVolume = tonumber(data and data.volume) or pauseVolume
end)

Joqer.RegisterNUI(Callbacks.gtaSettings, function()
    if pauseLocked then return end
    closePause()
    ActivateFrontendMenu(FE_MENU_SETTINGS, false, -1)
end)

Joqer.RegisterNUI(Callbacks.pauseQuit, function()
    AddTextEntry('WARNING_EXIT_WINDOWS2', 'Déconnexion')
    AddTextEntry('WARNING_EXIT_SESSION_SHUTDOWN', 'Vous quittez ' .. JoqerConfig.ServerName .. '...')
    closePause()
    ForceSocialClubUpdate()
end)

Joqer.RegisterNUI(Callbacks.waypoint, function(data)
    if type(data) == 'table' and tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
    else
        DeleteWaypoint()
    end
end)

Joqer.OnNUIReady(function()
    lastSent = {}
end)

CreateThread(function()
    local wasBusy = false
    local gameMenuUntil = 0
    while true do
        if isGameMenuOpen() then
            gameMenuUntil = GetGameTimer() + GAME_MENU_COOLDOWN_MS
        else
            DisableControlAction(0, INPUT_FRONTEND_PAUSE, true)
            DisableControlAction(0, INPUT_FRONTEND_PAUSE_ALTERNATE, true)
            if IsPauseMenuActive() then
                SetPauseMenuActive(false)
            end
        end
        local busy = Joqer.IsMenuOpen() or Joqer.HasFocusExcept('inventaire') or GetGameTimer() < gameMenuUntil
        if IsDisabledControlJustPressed(0, INPUT_FRONTEND_PAUSE) or IsDisabledControlJustPressed(0, INPUT_FRONTEND_PAUSE_ALTERNATE) then
            if pauseOpen then
                closePause()
            elseif Joqer.IsLoaded() and Joqer.IsNUIReady() and not busy and not wasBusy then
                openPause()
            end
        end
        wasBusy = busy
        if pauseOpen then
            DisableAllControlActions(0)
        end
        if IsDisabledControlJustPressed(0, INPUT_MULTIPLAYER_INFO) then
            Joqer.SendNUI(Actions.enlarged, { active = true })
        elseif IsDisabledControlJustReleased(0, INPUT_MULTIPLAYER_INFO) then
            Joqer.SendNUI(Actions.enlarged, { active = false })
        end
        DisplayRadar(false)
        HideHudComponentThisFrame(2)
        HideHudComponentThisFrame(7)
        HideHudComponentThisFrame(9)
        DisplayAmmoThisFrame(false)
        if isHudHidden() then
            HideHelpTextThisFrame()
        end
        Wait(0)
    end
end)

CreateThread(function()
    while true do
        local active = Joqer.IsNUIReady() and Joqer.IsLoaded()
        if active then
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local playerHeading = GetEntityHeading(ped)
            local heading = GetFinalRenderedCamRot(0).z
            if math.abs(coords.x - lastPosition.x) > 0.01 or math.abs(coords.y - lastPosition.y) > 0.01
                or math.abs(coords.z - lastPosition.z) > 0.01 or math.abs(playerHeading - lastPosition.playerHeading) > 0.1
                or math.abs(heading - lastPosition.heading) > 0.1 then
                lastPosition = { x = coords.x, y = coords.y, z = coords.z, playerHeading = playerHeading, heading = heading }
                Joqer.SendNUI(Actions.position, lastPosition)
            end
        end
        Wait(active and not isHudHidden() and JoqerConfig.Hud.PositionTickMs or JoqerConfig.Hud.IdlePositionTickMs)
    end
end)

CreateThread(function()
    local slowElapsed = JoqerConfig.Hud.SlowTickMs
    while true do
        Wait(JoqerConfig.Hud.TickMs)
        if Joqer.IsNUIReady() then
            local ped = PlayerPedId()
            minimapVisible = shouldShowMinimap(ped)
            sendIfChanged(Actions.hudVisible, { visible = not isHudHidden() })
            sendIfChanged(Actions.minimapVisible, { visible = minimapVisible })
            if Joqer.IsLoaded() then
                sendIfChanged(Actions.vitals, readVitals(ped))
                sendIfChanged(Actions.ammo, readAmmo(ped))
                sendIfChanged(Actions.help, readHelp())
                sendIfChanged(Actions.waypoint, readWaypoint())
                slowElapsed = slowElapsed + JoqerConfig.Hud.TickMs
                if slowElapsed >= JoqerConfig.Hud.SlowTickMs then
                    slowElapsed = 0
                    sendIfChanged(Actions.needs, readNeeds())
                    sendIfChanged(Actions.street, readStreet(ped))
                    sendIfChanged(Actions.gameHour, { hour = GetClockHours() })
                end
            end
        end
    end
end)
