Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Admin

local TAG_NAME, TAG_HEALTH, TAG_AUDIO, TAG_DRIVER = 0, 2, 4, 8
local TALKING_COLOUR = 18
local STATE_TAGS = { { 5, 'inPauseMenu' }, { 6, 'inMenu' }, { 14, 'inInventory' }, { 16, 'inChat' }, { 23, 'isDead' } }

local enabled = false
local running = false
local complete = GetResourceKvpInt('joqer:completeGamerTags') == 0
local chatting = false
local entries = {}
local tags = {}

for _, color in pairs(Config.PermissionsColors) do
    ReplaceHudColourWithRgba(color.index, color.r, color.g, color.b, 255)
end

local function label(entry)
    local text = ('[%d]'):format(entry.charId)
    if entry.tag and Joqer.Options.Get('displayGroupTags') then text = text .. ' ' .. entry.tag end
    if complete then text = text .. ' ' .. entry.rpname .. ' |' end
    return text .. ' ' .. entry.name
end

local function removeTag(id)
    RemoveMpGamerTag(tags[id].handle)
    tags[id] = nil
end

local function draw(id, player, entry)
    local ped = GetPlayerPed(player)
    local tag = tags[id]
    if tag and (tag.ped ~= ped or not IsMpGamerTagActive(tag.handle)) then
        removeTag(id)
        tag = nil
    end
    local text = label(entry)
    if not tag then
        tag = { handle = CreateFakeMpGamerTag(ped, text, false, false, '', 0), ped = ped, text = text, state = Player(id).state }
        SetMpGamerTagVisibility(tag.handle, TAG_HEALTH, true)
        SetMpGamerTagHealthBarColour(tag.handle, 0)
        SetMpGamerTagAlpha(tag.handle, TAG_NAME, 220)
        SetMpGamerTagAlpha(tag.handle, TAG_HEALTH, 120)
        SetMpGamerTagAlpha(tag.handle, TAG_AUDIO, 255)
        tags[id] = tag
    elseif tag.text ~= text then
        SetMpGamerTagName(tag.handle, text)
        tag.text = text
    end
    local talking = NetworkIsPlayerTalking(player)
    SetMpGamerTagVisibility(tag.handle, TAG_AUDIO, talking)
    SetMpGamerTagVisibility(tag.handle, TAG_DRIVER, GetPedInVehicleSeat(GetVehiclePedIsIn(ped, false), -1) == ped)
    for _, flag in ipairs(STATE_TAGS) do
        SetMpGamerTagVisibility(tag.handle, flag[1], tag.state[flag[2]] == true)
    end
    local color = Config.PermissionsColors[entry.permission]
    SetMpGamerTagColour(tag.handle, TAG_NAME, color and color.index or talking and TALKING_COLOUR or 0)
end

local function run()
    TriggerServerEvent('joqer:hud:gamerTagsShown')
    local nextRefresh = 0
    while enabled do
        if GetGameTimer() >= nextRefresh then
            local list = Joqer.TriggerCallback('joqer:admin:gamerTags')
            if not list then
                enabled = false
                break
            end
            entries = {}
            for _, entry in ipairs(list) do entries[entry.id] = entry end
            nextRefresh = GetGameTimer() + Config.GamertagRefreshMs
        end
        local me = PlayerId()
        local showSelf = Joqer.Options.Get('selfGamerTag') == true
        local seen = {}
        for _, player in ipairs(GetActivePlayers()) do
            local id = GetPlayerServerId(player)
            local entry = entries[id]
            if entry and (player ~= me or showSelf) then
                draw(id, player, entry)
                seen[id] = true
            end
        end
        for id in pairs(tags) do
            if not seen[id] then removeTag(id) end
        end
        Wait(100)
    end
    for id in pairs(tags) do removeTag(id) end
    entries = {}
    running = false
    TriggerServerEvent('joqer:hud:hideGamerTags')
end

local function setEnabled(state)
    enabled = state
    if state and not running then
        running = true
        CreateThread(run)
    end
end

function Joqer.Admin.ToggleGamertags(state)
    if state == nil then state = not enabled end
    if Joqer.GroupRank(Joqer.PlayerData.group) < Joqer.Groups.admin then return enabled end
    if not Joqer.Admin.IsStaffMode() then
        Joqer.Notify('~r~Vous devez activer le mode staff')
        return enabled
    end
    SetResourceKvpInt('joqer:gamerTags', state and 1 or 0)
    setEnabled(state == true)
    return enabled
end

function Joqer.Admin.GamertagsEnabled()
    return enabled
end

function Joqer.Admin.CompleteGamertags()
    return complete
end

function Joqer.Admin.SetCompleteGamertags(state)
    complete = state == true
    SetResourceKvpInt('joqer:completeGamerTags', complete and 0 or 1)
end

AddEventHandler('joqer:core:characterLoaded', function()
    if Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner and GetResourceKvpInt('joqer:gamerTags') == 1 then
        setEnabled(true)
    end
end)

RegisterNetEvent('joqer:admin:staffMode', function(state)
    if state == true or Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner then
        if GetResourceKvpInt('joqer:gamerTags') == 1 then setEnabled(true) end
    else
        setEnabled(false)
    end
end)

AddEventHandler('joqer:core:groupChanged', function()
    if Joqer.GroupRank(Joqer.PlayerData.group) < Joqer.Groups.admin then setEnabled(false) end
end)

AddEventHandler('chatInputActive', function(active)
    chatting = active == true
end)

CreateThread(function()
    while true do
        local state = LocalPlayer.state
        local inMenu = Joqer.IsMenuOpen()
        if inMenu ~= (state.inMenu == true) then TriggerServerEvent('joqer:player:setInMenu', inMenu) end
        local inInventory = Joqer.Inventaire.IsOpen()
        if inInventory ~= (state.inInventory == true) then TriggerServerEvent('joqer:player:setInInventory', inInventory) end
        local inPauseMenu = IsPauseMenuActive()
        if inPauseMenu ~= (state.inPauseMenu == true) then TriggerServerEvent('joqer:player:setInPauseMenu', inPauseMenu) end
        if chatting ~= (state.inChat == true) then TriggerServerEvent('joqer:player:setInChat', chatting) end
        Wait(1000)
    end
end)
