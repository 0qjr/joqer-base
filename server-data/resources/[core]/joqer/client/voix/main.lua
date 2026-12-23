local Config = JoqerConfig.Voix

local VOICE_TARGET = 1
local MUTED_RANGE = 0.01

Joqer.Voix = { Target = VOICE_TARGET }

local mode = math.max(1, math.min(#Config.Modes, GetConvarInt('voice_defaultVoiceMode', 2)))
local ready = false
local settingUp = false
local listening = false
local muteToggled = false
local mutePushed = false
local shownMode = nil
local shownRadius = 0.0

local listened = {}

local function isMuted()
    return muteToggled or mutePushed
end

local function applyRange()
    MumbleSetTalkerProximity(isMuted() and MUTED_RANGE or Config.Modes[mode][1] + 0.0)
end

local function isConnected()
    local connected = MumbleIsConnected()
    return connected == true or connected == 1
end

local function refreshTargets()
    local own = LocalPlayer.state.assignedChannel
    local coords = GetEntityCoords(PlayerPedId())
    local range = MumbleGetTalkerProximity()
    MumbleClearVoiceTargetChannels(VOICE_TARGET)
    MumbleAddVoiceChannelListen(own)
    MumbleAddVoiceTargetChannel(VOICE_TARGET, own)
    for _, player in ipairs(GetActivePlayers()) do
        if #(coords - GetEntityCoords(GetPlayerPed(player))) < range then
            local channel = MumbleGetVoiceChannelFromServerId(GetPlayerServerId(player))
            if channel ~= -1 then
                MumbleAddVoiceTargetChannel(VOICE_TARGET, channel)
            end
        end
    end
end

local function listenTo(serverId)
    local channel = MumbleGetVoiceChannelFromServerId(serverId)
    if channel ~= -1 then
        MumbleAddVoiceChannelListen(channel)
    end
    listened[serverId] = channel ~= -1
end

local function stopListening(serverId)
    if listened[serverId] then
        local channel = MumbleGetVoiceChannelFromServerId(serverId)
        if channel ~= -1 then
            MumbleRemoveVoiceChannelListen(channel)
        end
    end
    listened[serverId] = nil
end

local function setListening(enabled)
    listening = enabled
    local own = GetPlayerServerId(PlayerId())
    for _, player in ipairs(GetActivePlayers()) do
        local serverId = GetPlayerServerId(player)
        if serverId ~= own then
            if enabled then listenTo(serverId) else stopListening(serverId) end
        end
    end
    if not enabled then listened = {} end
end

local function setup()
    if settingUp then return end
    settingUp = true
    while not LocalPlayer.state.assignedChannel do
        Wait(250)
    end
    local channel = LocalPlayer.state.assignedChannel
    applyRange()
    MumbleClearVoiceTarget(VOICE_TARGET)
    MumbleSetVoiceTarget(VOICE_TARGET)
    MumbleSetVoiceChannel(channel)
    while MumbleGetVoiceChannelFromServerId(GetPlayerServerId(PlayerId())) ~= channel do
        Wait(100)
        MumbleSetVoiceChannel(channel)
    end
    ready = true
    settingUp = false
    MumbleAddVoiceTargetChannel(VOICE_TARGET, channel)
    refreshTargets()
end

AddEventHandler('mumbleConnected', function()
    setup()
end)

AddEventHandler('mumbleDisconnected', function()
    ready = false
end)

RegisterNetEvent('onPlayerJoining', function(serverId)
    if listening then listenTo(serverId) end
end)

RegisterNetEvent('onPlayerDropped', function(serverId)
    if listening then stopListening(serverId) end
end)

CreateThread(function()
    MumbleSetAudioInputIntent(GetHashKey(GetConvar('voice_inputIntent', 'speech')))
    while true do
        if isConnected() and not ready then
            setup()
        end
        Wait(2000)
    end
end)

CreateThread(function()
    while true do
        if isConnected() and ready then
            refreshTargets()
            local spectating = NetworkIsInSpectatorMode() or (GetConvarInt('voice_disableAutomaticListenerOnCamera', 0) ~= 1 and GetRenderingCam() ~= -1)
            if spectating ~= listening then
                setListening(spectating)
            elseif listening then
                for serverId, found in pairs(listened) do
                    if not found then listenTo(serverId) end
                end
            end
            Wait(GetConvarInt('voice_refreshRate', 200))
        else
            Wait(100)
        end
    end
end)

local function ringPoints(center, radius)
    local points = {}
    local segments = Config.RangeDisplay.segments
    for i = 1, segments do
        local angle = i / segments * math.pi * 2
        local x = center.x + math.cos(angle) * radius
        local y = center.y + math.sin(angle) * radius
        local found, groundZ = GetGroundZFor_3dCoord(x, y, center.z + 2.0, false)
        points[i] = vector3(x, y, (found and groundZ or center.z) + 0.05)
    end
    return points
end

local function drawRing(points, offset, alpha)
    local display = Config.RangeDisplay
    local r, g, b = display.color[1], display.color[2], display.color[3]
    local count = #points
    for i = 1, count do
        local a = points[i] + offset
        local c = points[i % count + 1] + offset
        local topA = a.z + display.height
        local topC = c.z + display.height
        DrawPoly(a.x, a.y, a.z, c.x, c.y, c.z, c.x, c.y, topC, r, g, b, alpha)
        DrawPoly(a.x, a.y, a.z, c.x, c.y, topC, a.x, a.y, topA, r, g, b, alpha)
        DrawPoly(c.x, c.y, topC, c.x, c.y, c.z, a.x, a.y, a.z, r, g, b, alpha)
        DrawPoly(a.x, a.y, topA, c.x, c.y, topC, a.x, a.y, a.z, r, g, b, alpha)
    end
end

local function showRange(modeIndex)
    shownMode = modeIndex
    if Joqer.Options.Get('voiceRadiusDisplay') ~= true then return end
    local display = Config.RangeDisplay
    local target = Config.Modes[modeIndex][1]
    local from = shownRadius
    local start = GetGameTimer()
    local points, pointsAt, pointsTime, pointsRadius
    while shownMode == modeIndex do
        local now = GetGameTimer()
        local progress = (now - start) / display.duration
        if progress >= 1 then break end
        local grow = math.min(1.0, (now - start) / display.growMs)
        local radius = from + (target - from) * (1.0 - (1.0 - grow) ^ 3)
        shownRadius = radius
        local center = GetEntityCoords(PlayerPedId()) - vector3(0, 0, 0.9)
        if not points or pointsRadius ~= radius or (now - pointsTime >= display.groundRefreshMs and #(center - pointsAt) >= display.groundRefreshDist) then
            points = ringPoints(center, radius)
            pointsAt, pointsTime, pointsRadius = center, now, radius
        end
        local fade = progress <= display.hold and 1.0 or 1.0 - (progress - display.hold) / (1.0 - display.hold)
        drawRing(points, vector3(center.x - pointsAt.x, center.y - pointsAt.y, 0), math.floor(display.alpha * fade))
        Wait(0)
    end
end

local function setMode(newMode)
    mode = newMode
    applyRange()
    CreateThread(function()
        showRange(newMode)
    end)
end

local function canCycle()
    return GetConvarInt('voice_enableProximityCycle', 1) == 1
end

local lastCycle = 0

RegisterCommand('cycleproximity', function()
    if lastCycle == GetGameTimer() or not canCycle() then return end
    lastCycle = GetGameTimer()
    setMode(mode < #Config.Modes and mode + 1 or 1)
end, false)

RegisterCommand('biggerproximity', function()
    if not canCycle() then return end
    setMode(math.min(mode + 1, #Config.Modes))
end, false)

RegisterCommand('lowerproximity', function()
    if not canCycle() then return end
    setMode(math.max(mode - 1, 1))
end, false)

RegisterCommand('voicemute', function()
    muteToggled = not muteToggled
    applyRange()
end, false)

RegisterCommand('+voicepushmute', function()
    mutePushed = true
    applyRange()
end, false)

RegisterCommand('-voicepushmute', function()
    mutePushed = false
    applyRange()
end, false)

RegisterKeyMapping('cycleproximity', '🎤 Proximité de voix', 'keyboard', Config.ProximityKey)
RegisterKeyMapping('biggerproximity', 'Augmenter la proximité de voix', 'keyboard', Config.BiggerProximityKey)
RegisterKeyMapping('lowerproximity', 'Diminuer la proximité de voix', 'keyboard', Config.LowerProximityKey)
RegisterKeyMapping('voicemute', '📻 Activer/désactiver le mode muet', 'keyboard', Config.MuteKey)
RegisterKeyMapping('+voicepushmute', '📻 Push to mute', 'keyboard', Config.PushMuteKey)

local sentState = nil

Joqer.OnNUIReady(function()
    sentState = nil
end)

CreateThread(function()
    while true do
        if Joqer.IsNUIReady() and Joqer.IsLoaded() then
            local talking = NetworkIsPlayerTalking(PlayerId())
            talking = isConnected() and (talking == true or talking == 1)
            local state = ('%s:%s'):format(talking, isMuted())
            if state ~= sentState then
                sentState = state
                Joqer.SendNUI('joqer:voix:etat', { parle = talking, muet = isMuted() })
            end
        end
        Wait(100)
    end
end)

local function canSeeTalkers()
    return Joqer.Options.Get('displayTalkingNames') == true and Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.admin
end

local talkers = {}

CreateThread(function()
    while true do
        local names = {}
        if canSeeTalkers() then
            for _, player in ipairs(GetActivePlayers()) do
                if NetworkIsPlayerTalking(player) then
                    names[#names + 1] = GetPlayerName(player)
                end
            end
        end
        talkers = names
        Wait(100)
    end
end)

CreateThread(function()
    while true do
        if canSeeTalkers() and #talkers > 0 then
            for index, name in ipairs(talkers) do
                SetTextFont(0)
                SetTextScale(0.25, 0.25)
                SetTextColour(255, 255, 255, 100)
                SetTextRightJustify(true)
                SetTextWrap(0.0, 1900 / 1920)
                SetTextOutline()
                BeginTextCommandDisplayText('STRING')
                AddTextComponentSubstringPlayerName(name)
                EndTextCommandDisplayText(1900 / 1920, (980 - index * 22) / 1080)
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)
