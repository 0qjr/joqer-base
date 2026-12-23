local Config = JoqerConfig.Voix

Joqer.Voix = {}

local Radios = {}

local Current = {}

local function initState(src)
    Player(src).state:set('assignedChannel', src, true)
    Player(src).state:set('radioChannel', 0, true)
end

local function frequencyOf(value)
    local frequency = math.tointeger(tonumber(value))
    if not frequency or frequency < 0 or frequency > Config.MaxFrequency then return nil end
    return frequency
end

local function leaveRadio(src)
    local channel = Current[src]
    local members = channel and Radios[channel]
    Current[src] = nil
    if not members or members[src] == nil then return end
    for member in pairs(members) do
        TriggerClientEvent('joqer:voix:radioMemberLeft', member, src, channel)
    end
    members[src] = nil
    if not next(members) then Radios[channel] = nil end
    Player(src).state:set('radioChannel', 0, true)
end

local function joinRadio(src, channel)
    local members = Radios[channel]
    if not members then
        members = {}
        Radios[channel] = members
    end
    for member in pairs(members) do
        TriggerClientEvent('joqer:voix:radioMemberJoined', member, src, channel)
    end
    members[src] = false
    Current[src] = channel
    Player(src).state:set('radioChannel', channel, true)
    TriggerClientEvent('joqer:voix:radioJoined', src, channel, members)
end

function Joqer.Voix.SetRadio(src, frequency)
    if Current[src] == frequency then return end
    leaveRadio(src)
    if frequency ~= 0 then joinRadio(src, frequency) end
    local character = Joqer.GetCharacter(src)
    if character then
        character.meta.voix = { radio = frequency ~= 0 and frequency or nil }
    end
end

AddEventHandler('playerJoining', function()
    initState(source)
end)

AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, id in ipairs(GetPlayers()) do
        initState(tonumber(id))
    end
end)

RegisterNetEvent('joqer:voix:setRadio', function(value)
    local src = source
    if GetConvarInt('voice_enableRadios', 1) ~= 1 or not Joqer.GetCharacter(src) then return end
    local frequency = frequencyOf(value)
    if not frequency then return end
    Joqer.Voix.SetRadio(src, frequency)
end)

RegisterNetEvent('joqer:voix:radioTalking', function(talking)
    local src = source
    local channel = Current[src]
    local members = channel and Radios[channel]
    if not members or members[src] == nil or (talking == true and not Joqer.Monde.Actif('radios')) then return end
    talking = talking == true
    members[src] = talking
    for member in pairs(members) do
        if member ~= src then
            TriggerClientEvent('joqer:voix:radioTalking', member, src, channel, talking)
        end
    end
end)

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    local saved = type(character.meta.voix) == 'table' and frequencyOf(character.meta.voix.radio)
    if not saved or saved == 0 or GetConvarInt('voice_enableRadios', 1) ~= 1 then return end
    Joqer.Voix.SetRadio(src, saved)
    Joqer.Notify(src, ('Vous rejoignez la dernière radio de votre personnage : %d'):format(saved), 'success')
end)

AddEventHandler('playerDropped', function()
    leaveRadio(source)
end)
