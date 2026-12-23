Joqer.Animations = Joqer.Animations or {}

local Animations = Joqer.Animations
local Config = JoqerConfig.Animations
local FLAG_UPPERBODY, FLAG_SECONDARY = 16, 32
local FAVORITES_KVP, BINDS_KVP = 'joqer:animations:favorites', 'joqer:animations:binds'
local STREAM_TIMEOUT_MS = 5000
local SHARED_DISABLED_CONTROLS = { 21, 24, 25, 22, 20, 30, 31, 32, 33, 34, 35, 44, 74, 85, 266, 267, 268, 269, 14, 15, 16, 17 }

Animations.Emotes = {}
Animations.ByRef = {}
Animations.Menus = {}
Animations.Favorites = {}
Animations.Binds = {}
Animations.Options = {}
Animations.WalksByClipset = {}
for name, clipset in pairs(Config.Walks) do
    Animations.WalksByClipset[clipset] = name
end

local active = {}
local spawnedProps = {}
local watching = false
local registeredBinds = {}

function Animations.Notify(message)
    Joqer.Notify(message)
end

function Animations.StripEmoji(name)
    return name:match('^[\128-\255]+%s*(.*)$') or name
end

function Animations.Emoji(name)
    local emoji = name:match('^([\128-\255]+)')
    return emoji and (emoji .. ' ') or ''
end

local function copy(value)
    local result = {}
    for key, entry in pairs(value or {}) do
        result[key] = entry
    end
    return result
end

local function stream(hasFn, requestFn, name)
    if hasFn(name) then return true end
    requestFn(name)
    local deadline = GetGameTimer() + STREAM_TIMEOUT_MS
    while not hasFn(name) do
        if GetGameTimer() > deadline then return false end
        Wait(0)
    end
    return true
end

function Animations.CanPlay()
    return not IsPedFatallyInjured(PlayerPedId())
end

function Animations.IsActive(emoteId)
    return active[emoteId] ~= nil
end

local function removeProps(emoteId)
    for _, object in ipairs(spawnedProps[emoteId] or {}) do
        if DoesEntityExist(object) then
            DeleteEntity(object)
        end
    end
    spawnedProps[emoteId] = nil
end

local function attachProps(ped, emote)
    local objects = {}
    for _, prop in ipairs(emote.props or {}) do
        local model = GetHashKey(prop.modelName or '')
        if IsModelInCdimage(model) and stream(HasModelLoaded, RequestModel, model) then
            local coords = GetEntityCoords(ped)
            local object = CreateObject(model, coords.x, coords.y, coords.z, true, true, false)
            local position, rotation = prop.position or {}, prop.rotation or {}
            AttachEntityToEntity(object, ped, GetPedBoneIndex(ped, prop.pedBoneIndex or 0),
                (position.x or 0) + 0.0, (position.y or 0) + 0.0, (position.z or 0) + 0.0,
                (rotation.x or 0) + 0.0, (rotation.y or 0) + 0.0, (rotation.z or 0) + 0.0,
                true, true, false, true, 1, true)
            SetModelAsNoLongerNeeded(model)
            objects[#objects + 1] = object
        end
    end
    spawnedProps[emote.emoteId] = objects
end

function Animations.Stop(emoteId, fromPartner)
    local ped = PlayerPedId()
    if emoteId then
        local emote = active[emoteId]
        if not emote then return end
        if emote.scenario then
            ClearPedTasks(ped)
        else
            StopAnimTask(ped, emote.animDict, emote.animName, 1.0)
        end
        removeProps(emoteId)
        active[emoteId] = nil
        if emote.sharedAnim and not fromPartner then
            TriggerServerEvent('joqer:animations:cancelShared')
        end
        if emote.sharedAnim and emote.sharedAnim.attach then
            DetachEntity(ped, false, true)
        end
        return
    end
    local scenario, shared = false, false
    for id, emote in pairs(active) do
        scenario = scenario or emote.scenario ~= nil
        shared = shared or emote.sharedAnim ~= nil
        if emote.sharedAnim and emote.sharedAnim.attach then
            DetachEntity(ped, false, true)
        end
        removeProps(id)
    end
    active = {}
    ClearPedTasks(ped)
    ClearPedSecondaryTask(ped)
    if scenario or IsPedUsingAnyScenario(ped) then
        ClearPedTasksImmediately(ped)
    end
    if shared and not fromPartner then
        TriggerServerEvent('joqer:animations:cancelShared')
    end
end

local function watchDeath()
    if watching then return end
    watching = true
    CreateThread(function()
        while next(active) do
            if IsPedFatallyInjured(PlayerPedId()) then
                Animations.Stop(nil, false)
            end
            Wait(500)
        end
        watching = false
    end)
end

function Animations.Play(emoteId)
    local emote = Animations.Emotes[emoteId]
    if not emote then return false end
    local off = GlobalState.EmotesCoupees
    if off and off[emote.ref:lower()] then
        Joqer.Notify('~o~Cette animation est désactivée sur le serveur.')
        return false
    end
    local ped = PlayerPedId()
    if not DoesEntityExist(ped) or IsPedFatallyInjured(ped) then return false end
    local flags = emote.animFlags or 0
    local inVehicle = GetVehiclePedIsIn(ped, false) ~= 0
    if inVehicle and flags & FLAG_UPPERBODY == 0 and not emote.allowedInVehicle then return false end
    for id in pairs(active) do
        removeProps(id)
    end
    if flags & FLAG_SECONDARY == 0 then
        for id, entry in pairs(active) do
            if (entry.animFlags or 0) & FLAG_SECONDARY == 0 then
                active[id] = nil
            end
        end
    end
    if emote.scenario then
        if inVehicle then return false end
        active[emoteId] = emote
        ClearPedTasksImmediately(ped)
        TaskStartScenarioInPlace(ped, emote.scenario, 0, true)
        watchDeath()
        return true
    end
    if not emote.animDict or not stream(HasAnimDictLoaded, RequestAnimDict, emote.animDict) then
        return false
    end
    active[emoteId] = emote
    local blend = (emote.blend or 2.0) + 0.0
    TaskPlayAnim(ped, emote.animDict, emote.animName, blend, -blend, emote.duration or -1, flags, 0.0, false, false, false)
    RemoveAnimDict(emote.animDict)
    if emote.props then
        attachProps(ped, emote)
    end
    if emote.duration then
        SetTimeout(emote.duration, function()
            if active[emoteId] == emote then
                Animations.Stop(emoteId)
            end
        end)
    end
    watchDeath()
    return true
end

local function closestPlayer()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local closest, closestDistance = nil, Config.SharedDistance
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local distance = #(GetEntityCoords(GetPlayerPed(player)) - coords)
            if distance < closestDistance then
                closest, closestDistance = player, distance
            end
        end
    end
    return closest
end

function Animations.RequestShared(emote)
    local player = closestPlayer()
    if player then
        TriggerServerEvent('joqer:animations:syncRequest', GetPlayerServerId(player), emote.emoteId)
    end
end

function Animations.ToggleFavorite(emote)
    if Animations.Favorites[emote.emoteId] then
        Animations.Favorites[emote.emoteId] = nil
        Animations.Notify('~o~Animation supprimée du menu favori !')
    else
        Animations.Favorites[emote.emoteId] = true
        Animations.Notify('~g~Animation ajoutée dans le menu favori !')
    end
    local ids = {}
    for id in pairs(Animations.Favorites) do
        ids[#ids + 1] = id
    end
    SetResourceKvp(FAVORITES_KVP, json.encode(ids))
end

local function registerBind(slot, emote)
    if registeredBinds[slot] then return end
    registeredBinds[slot] = true
    local command = 'animation_' .. slot
    RegisterCommand(command, function()
        if IsPedFatallyInjured(PlayerPedId()) then
            Animations.Notify('~r~Vous êtes occupé...')
            return
        end
        if Joqer.HasFocus() then return end
        ExecuteCommand('eid ' .. emote.emoteId)
    end, false)
    RegisterKeyMapping(command, ("🕺 Faire l'animation %s"):format(emote.name), 'keyboard', Config.BindKey)
end

local function saveBinds()
    local binds = {}
    for id, slot in pairs(Animations.Binds) do
        binds[tostring(id)] = slot
    end
    SetResourceKvp(BINDS_KVP, json.encode(binds))
end

function Animations.ToggleBind(emote)
    if Animations.Binds[emote.emoteId] then
        Animations.Binds[emote.emoteId] = nil
        saveBinds()
        Animations.Notify("~r~Bind supprimé ! (Il restera affiché dans le menu GTA jusqu'au prochain redémarrage de votre jeu)")
        return
    end
    local slot = 0
    for _, value in pairs(Animations.Binds) do
        if value > slot then slot = value end
    end
    slot = slot + 1
    Animations.Binds[emote.emoteId] = slot
    saveBinds()
    registerBind(slot, emote)
    Animations.Notify(('~g~Animation bind avec succès ! Changez la touche dans vos options GTA (%s)...'):format(emote.name))
end

local function loadSaved()
    Animations.Favorites = {}
    for _, id in ipairs(json.decode(GetResourceKvpString(FAVORITES_KVP) or '[]') or {}) do
        if tonumber(id) then Animations.Favorites[tonumber(id)] = true end
    end
    Animations.Binds = {}
    for id, slot in pairs(json.decode(GetResourceKvpString(BINDS_KVP) or '{}') or {}) do
        local emote = Animations.Emotes[tonumber(id) or -1]
        if emote and tonumber(slot) then
            Animations.Binds[emote.emoteId] = tonumber(slot)
            registerBind(tonumber(slot), emote)
        end
    end
end

local function loadEmotes()
    local data = Joqer.TriggerCallback('joqer:animations:getAll')
    if not data then return end
    Animations.Emotes, Animations.ByRef, Animations.Menus = {}, {}, {}
    for _, emote in ipairs(data.emotes or {}) do
        Animations.Emotes[emote.emoteId] = emote
        Animations.ByRef[emote.ref:lower()] = emote
    end
    for _, menu in ipairs(data.menus or {}) do
        Animations.Menus[menu.ref] = menu
    end
    loadSaved()
end

function Animations.SortedMenuRefs()
    local refs = {}
    for ref in pairs(Animations.Menus) do
        refs[#refs + 1] = ref
    end
    table.sort(refs)
    return refs
end

function Animations.CurrentWalk(definition)
    local clipset = (Animations.Options.walks or {})[definition]
    if clipset and clipset ~= 'default' then return clipset end
    return nil
end

function Animations.SetWalk(definition, clipset)
    local walks = copy(Animations.Options.walks)
    walks[definition] = clipset
    if definition == 'global' then
        for key in pairs(Config.ClipsetDefinition) do
            if key ~= 'global' then walks[key] = 'default' end
        end
    end
    TriggerServerEvent('joqer:animations:setOption', 'walks', walks)
end

function Animations.SetExpression(expression)
    TriggerServerEvent('joqer:animations:setOption', 'expression', expression)
end

local function movementState(ped)
    if IsPedSprinting(ped) then return 'sprint' end
    if IsPedRunning(ped) then return 'run' end
    if IsPedWalking(ped) then return 'walk' end
    return 'idle'
end

local function applyExpression(ped)
    local expression = Animations.Options.expression
    if expression and expression ~= 'neutral' then
        SetFacialIdleAnimOverride(ped, expression, 0)
    else
        ClearFacialIdleAnimOverride(ped)
    end
end

local lastPed, lastClipset = 0, nil

CreateThread(function()
    while true do
        if Joqer.IsLoaded() then
            local ped = PlayerPedId()
            local clipset = Animations.CurrentWalk(movementState(ped)) or Animations.CurrentWalk('global')
            if ped ~= lastPed then
                applyExpression(ped)
            end
            if ped ~= lastPed or clipset ~= lastClipset then
                if clipset and stream(HasAnimSetLoaded, RequestAnimSet, clipset) then
                    SetPedMovementClipset(ped, clipset, 1.0)
                    RemoveAnimSet(clipset)
                elseif lastClipset then
                    ResetPedMovementClipset(ped, 0.0)
                end
                lastPed, lastClipset = ped, clipset
            end
        end
        Wait(200)
    end
end)

local function onCharacter(character)
    Animations.Options = character and character.meta and character.meta.animations or {}
    lastPed = 0
    CreateThread(loadEmotes)
end

AddEventHandler('joqer:core:characterLoaded', onCharacter)

if Joqer.IsLoaded() then
    onCharacter(Joqer.PlayerData.character)
end

RegisterNetEvent('joqer:animations:syncOptions', function(options)
    Animations.Options = options or {}
    lastPed = 0
    TriggerEvent('joqer:animations:optionsChanged')
end)

AddEventHandler('joqer:animations:refreshWalk', function() lastPed = 0 end)

RegisterNetEvent('joqer:animations:play', function(emoteId)
    Animations.Play(tonumber(emoteId) or -1)
end)

RegisterNetEvent('joqer:animations:stopShared', function(emoteId)
    if active[emoteId] then
        Animations.Stop(emoteId, true)
    end
end)

RegisterNetEvent('joqer:animations:syncEmote', function(emoteId, anchorServerId, coords, rotation)
    local player = GetPlayerFromServerId(anchorServerId)
    local emote = Animations.Emotes[emoteId]
    if player == -1 or not emote then return end
    local ped = PlayerPedId()
    local shared = emote.sharedAnim or {}
    local offset, offsetRot = shared.offset or {}, shared.offsetRot or {}
    ClearPedTasksImmediately(ped)
    if shared.attach then
        local anchorPed = GetPlayerPed(player)
        AttachEntityToEntity(ped, anchorPed, GetPedBoneIndex(anchorPed, shared.bone or -1),
            (offset.x or 0) + 0.0, (offset.y or 0) + 0.0, (offset.z or 0) + 0.0,
            (offsetRot.x or 0) + 0.0, (offsetRot.y or 0) + 0.0, (offsetRot.z or 0) + 0.0,
            false, false, false, true, 1, true)
    else
        local heading = math.rad(rotation.z)
        local x, y, z = offset.x or 0, offset.y or 0, offset.z or 0
        SetEntityCoordsNoOffset(ped,
            coords.x + x * math.cos(heading) - y * math.sin(heading),
            coords.y + x * math.sin(heading) + y * math.cos(heading),
            coords.z + z, false, false, false)
        SetEntityHeading(ped, rotation.z + (offsetRot.z or 0))
    end
    if not Animations.CanPlay() or not Animations.Play(emoteId) then return end
    CreateThread(function()
        while active[emoteId] do
            for _, control in ipairs(SHARED_DISABLED_CONTROLS) do
                DisableControlAction(0, control, true)
            end
            Wait(0)
        end
    end)
end)

RegisterNetEvent('joqer:animations:showRequest', function(emoteId, requester)
    if not Animations.Emotes[emoteId] then return end
    CreateThread(function()
        local index = Joqer.Prompt({
            title = 'Emotes',
            description = ('Voulez-vous faire l\'animation partagée "%s" ?'):format(requester),
            buttons = {
                { text = 'Refuser', color = 'red', icon = 'cancel' },
                { text = 'Accepter', color = 'green', icon = 'confirm' }
            }
        })
        TriggerServerEvent(index == 2 and 'joqer:animations:acceptRequest' or 'joqer:animations:refuseRequest')
    end)
end)

RegisterCommand('e', function(_, args)
    if #args <= 0 then return end
    local ref = string.lower(args[1])
    local emote = Animations.ByRef[ref]
    if not emote then
        Animations.Notify(("%s n'est pas une animation valide"):format(ref))
        return
    end
    if not Animations.CanPlay() then
        Animations.Notify("~r~Cette animation n'est pas débloquée")
        return
    end
    Animations.Play(emote.emoteId)
end, false)

RegisterCommand('eid', function(_, args)
    if #args <= 0 then return end
    local emoteId = tonumber(args[1])
    if not emoteId or not Animations.Emotes[emoteId] then
        Animations.Notify(("%s n'est pas une animation valide"):format(tostring(args[1])))
        return
    end
    if not Animations.CanPlay() then return end
    Animations.Play(emoteId)
end, false)

RegisterCommand('emotecancel', function()
    local ped = PlayerPedId()
    if GetVehiclePedIsEntering(ped) ~= 0 then
        ClearPedTasks(ped)
        return
    end
    if not next(active) or IsPedFatallyInjured(ped) then return end
    Animations.Stop()
end, false)

RegisterKeyMapping('emotecancel', '🛑 Arrêter toutes les animations', 'keyboard', Config.CancelKey)
