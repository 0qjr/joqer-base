local Config = JoqerConfig.Voix

local VOLUME_KEY = 'radioVolume'
local INPUT_PUSH_TO_TALK = 249

local frequency = 0
local talking = false

local members = {}

local submix = CreateAudioSubmix('Radio')
SetAudioSubmixEffectRadioFx(submix, 0)
SetAudioSubmixEffectParamInt(submix, 0, GetHashKey('default'), 1)
AddAudioSubmixOutput(submix, 0)

local function radiosEnabled()
    return GetConvarInt('voice_enableRadios', 1) == 1
end

local function getVolume()
    return math.tointeger(tonumber(GetResourceKvpString(VOLUME_KEY))) or GetConvarInt('voice_defaultRadioVolume', 60)
end

local function setSpeaker(serverId, isTalking)
    if serverId == GetPlayerServerId(PlayerId()) then return end
    if isTalking then
        MumbleSetVolumeOverrideByServerId(serverId, getVolume() / 100)
        MumbleSetSubmixForServerId(serverId, submix)
    else
        MumbleSetVolumeOverrideByServerId(serverId, -1.0)
        MumbleSetSubmixForServerId(serverId, -1)
    end
end

local function addTargets()
    local own = GetPlayerServerId(PlayerId())
    for serverId in pairs(members) do
        if serverId ~= own then
            MumbleAddVoiceTargetPlayerByServerId(Joqer.Voix.Target, serverId)
        end
    end
end

local function clearMembers()
    for serverId in pairs(members) do
        setSpeaker(serverId, false)
    end
    members = {}
    frequency = 0
end

RegisterNetEvent('joqer:voix:radioJoined', function(channel, list)
    clearMembers()
    frequency = channel
    for serverId, isTalking in pairs(list) do
        members[tonumber(serverId)] = isTalking
        setSpeaker(tonumber(serverId), isTalking)
    end
end)

RegisterNetEvent('joqer:voix:radioMemberJoined', function(serverId, channel)
    if channel ~= frequency then return end
    members[serverId] = false
    if talking then addTargets() end
end)

RegisterNetEvent('joqer:voix:radioMemberLeft', function(serverId, channel)
    if serverId == GetPlayerServerId(PlayerId()) then
        clearMembers()
        MumbleClearVoiceTargetPlayers(Joqer.Voix.Target)
        return
    end
    if channel ~= frequency then return end
    members[serverId] = nil
    setSpeaker(serverId, false)
    if talking then
        MumbleClearVoiceTargetPlayers(Joqer.Voix.Target)
        addTargets()
    end
end)

RegisterNetEvent('joqer:voix:radioTalking', function(serverId, channel, isTalking)
    if channel ~= frequency or members[serverId] == nil then return end
    members[serverId] = isTalking
    setSpeaker(serverId, isTalking)
end)

local function cannotTalk()
    local ped = PlayerPedId()
    return Joqer.Joueur.IsDead() or IsPlayerDead(PlayerId()) or IsEntityInWater(ped)
end

local function playsAnim()
    return GetConvarInt('voice_disableVehicleRadioAnim', 0) ~= 1 or not IsPedInAnyVehicle(PlayerPedId(), false)
end

RegisterCommand('+radiotalk', function()
    if not radiosEnabled() or talking or frequency <= 0 or cannotTalk() then return end
    talking = true
    addTargets()
    TriggerServerEvent('joqer:voix:radioTalking', true)
    local anim = Config.RadioAnim
    local withAnim = playsAnim()
    if withAnim then RequestAnimDict(anim.dict) end
    CreateThread(function()
        local failed = false
        while talking do
            if frequency <= 0 or cannotTalk() then
                failed = true
                break
            end
            if withAnim and HasAnimDictLoaded(anim.dict) then
                local ped = PlayerPedId()
                if not IsEntityPlayingAnim(ped, anim.dict, anim.clip, 3) then
                    TaskPlayAnim(ped, anim.dict, anim.clip, 8.0, 2.0, -1, 50, 2.0, false, false, false)
                end
            end
            SetControlNormal(0, INPUT_PUSH_TO_TALK, 1.0)
            SetControlNormal(1, INPUT_PUSH_TO_TALK, 1.0)
            SetControlNormal(2, INPUT_PUSH_TO_TALK, 1.0)
            Wait(0)
        end
        if failed then ExecuteCommand('-radiotalk') end
        if withAnim then RemoveAnimDict(anim.dict) end
    end)
end, false)

RegisterCommand('-radiotalk', function()
    if not talking then return end
    talking = false
    MumbleClearVoiceTargetPlayers(Joqer.Voix.Target)
    StopAnimTask(PlayerPedId(), Config.RadioAnim.dict, Config.RadioAnim.clip, -4.0)
    TriggerServerEvent('joqer:voix:radioTalking', false)
end, false)

local function setVolume(volume)
    if volume < 0 or volume > 100 then return end
    SetResourceKvp(VOLUME_KEY, tostring(volume))
    for serverId, isTalking in pairs(members) do
        if isTalking then setSpeaker(serverId, true) end
    end
    Joqer.Notify(('Volume : %d%%'):format(volume), 'success')
end

RegisterCommand('radiovolup', function()
    setVolume(getVolume() + Config.RadioVolumeStep)
end, false)

RegisterCommand('radiovoldown', function()
    setVolume(getVolume() - Config.RadioVolumeStep)
end, false)

RegisterCommand('radio', function()
    if not radiosEnabled() or not Joqer.IsLoaded() then return end
    if Joqer.Joueur.IsDead() then
        Joqer.Notify('Vous êtes occupé...', 'error')
        return
    end
    local value = Joqer.Input('Radio', 'Fréquence', frequency > 0 and tostring(frequency) or nil)
    if not value then return end
    local channel = math.tointeger(tonumber(value))
    if not channel or channel < 0 or channel > Config.MaxFrequency then
        Joqer.Notify('Fréquence invalide', 'error')
        return
    end
    TriggerServerEvent('joqer:voix:setRadio', channel)
end, false)

RegisterKeyMapping('+radiotalk', 'Parler à la radio', 'keyboard', Config.RadioTalkKey)
RegisterKeyMapping('radio', 'Ouvrir votre radio', 'keyboard', Config.RadioKey)
RegisterKeyMapping('radiovolup', 'Radio : augmenter le volume', 'keyboard', Config.RadioVolumeUpKey)
RegisterKeyMapping('radiovoldown', 'Radio : baisser le volume', 'keyboard', Config.RadioVolumeDownKey)
