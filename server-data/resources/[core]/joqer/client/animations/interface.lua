Joqer.Animations = Joqer.Animations or {}

local Animations = Joqer.Animations
local Config = JoqerConfig.Animations
local ANIMATIONS_OPEN = '1fe33ae4350403385d31dcc1011d0926031e2ae759bec341be57e2b9c110e720'
local ANIMATIONS_WALKS = 'a00a33dea355b45be1ee7ecba03523eb7e5bafb104b6cd80bca545580a8b6c7b'
local ANIMATIONS_CLOSE_EVENT = '273ad242f82dae4945247f0dc04254a47d5a9e6bbe8a75873834dec1cf460645'
local ANIMATIONS_CLOSE = 'c163ee164a92679626b59fe1ff0876bb1925808437d741e865f0240e15eb616a'
local ANIMATIONS_PLAY = 'b5ae8ffeb6c0de8db2102fe9ee024ab4bfc848b68f7b931df08ddc8a8e8232ba'
local ANIMATIONS_FAVORITE = 'a30ba64d1a5f235352e2e26f14781f43ccbcc187b3c5ce069af7de823cba0702'
local ANIMATIONS_BIND = '975c921911aa28baea1bdc31496197a5a6780b7fc093023ee8bbf80faf108340'

local isOpen = false

local function entry(emote)
    return { id = emote.emoteId, name = emote.name, ref = emote.ref, image = emote.image }
end

local function walksMenu()
    local animations = {}
    for name, clipset in pairs(Config.Walks) do
        animations[#animations + 1] = { id = clipset, name = name, ref = clipset }
    end
    local currentRefs = {}
    for _, definition in ipairs(Config.MovementTypes) do
        currentRefs[definition] = Animations.CurrentWalk(definition)
    end
    return { id = -2, name = '🚶‍♂️ Marches', animations = animations, currentRefs = currentRefs, movementTypes = Config.MovementTypes }
end

local function buildMenus()
    local human = IsPedHuman(PlayerPedId())
    local menus = {}
    local refs = {}
    for ref, menu in pairs(Animations.Menus) do
        if (ref == 'animal') ~= human then
            menus[ref] = { name = menu.name, animations = {} }
            refs[#refs + 1] = ref
        end
    end
    table.sort(refs, function(left, right)
        return Animations.StripEmoji(menus[left].name) < Animations.StripEmoji(menus[right].name)
    end)
    for index, ref in ipairs(refs) do
        menus[ref].id = index - 1
    end
    menus.favorites = { id = -3, name = '🌟 Favoris', animations = {} }
    menus.binds = { id = -4, name = '🔑 Raccourcis', animations = {} }
    menus.walks = walksMenu()
    local expressions = {}
    for name, expression in pairs(Config.Expressions) do
        expressions[#expressions + 1] = { id = expression, name = name, ref = expression }
    end
    menus.expressions = { id = -1, name = '😲 Humeurs', animations = expressions, currentRef = Animations.Options.expression }
    local ids = {}
    for id in pairs(Animations.Emotes) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local emote = Animations.Emotes[id]
        if emote.menu and menus[emote.menu] then
            table.insert(menus[emote.menu].animations, entry(emote))
        end
        if Animations.Favorites[id] then
            table.insert(menus.favorites.animations, entry(emote))
        end
        if Animations.Binds[id] then
            table.insert(menus.binds.animations, entry(emote))
        end
    end
    return menus
end

local function close()
    isOpen = false
    Joqer.SendNUI(ANIMATIONS_CLOSE_EVENT)
    Joqer.SetFocus('animations', false)
end

function Animations.OpenInterface()
    if isOpen then
        close()
        return
    end
    if Joqer.HasFocus() or not Joqer.IsLoaded() then return end
    isOpen = true
    Joqer.SetFocus('animations', true, true)
    Joqer.SendNUI(ANIMATIONS_OPEN, buildMenus())
end

Joqer.RegisterNUI(ANIMATIONS_CLOSE, function()
    close()
    return 'ok'
end)

Joqer.RegisterNUI(ANIMATIONS_PLAY, function(data)
    local animationId = data.animationId
    if animationId == nil then return false end
    local emote = Animations.Emotes[tonumber(animationId) or -1]
    if not emote or type(animationId) == 'string' then
        for _, expression in pairs(Config.Expressions) do
            if expression == animationId then
                Animations.SetExpression(expression)
                return 'ok'
            end
        end
        for _, clipset in pairs(Config.Walks) do
            if clipset == animationId then
                local definition = Config.ClipsetDefinition[data.movementType] and data.movementType or 'global'
                Animations.SetWalk(definition, clipset)
                return 'ok'
            end
        end
        return false
    end
    if Animations.IsActive(emote.emoteId) then
        Animations.Stop(emote.emoteId)
        return 'ok'
    end
    Animations.Play(emote.emoteId)
    return 'ok'
end)

Joqer.RegisterNUI(ANIMATIONS_FAVORITE, function(data)
    local emote = Animations.Emotes[tonumber(data.animId) or -1]
    if not emote then return false end
    Animations.ToggleFavorite(emote)
    return 'ok'
end)

Joqer.RegisterNUI(ANIMATIONS_BIND, function(data)
    local emote = Animations.Emotes[tonumber(data.animId) or -1]
    if not emote then return false end
    Animations.ToggleBind(emote)
    return 'ok'
end)

AddEventHandler('joqer:animations:optionsChanged', function()
    if isOpen then
        Joqer.SendNUI(ANIMATIONS_WALKS, walksMenu())
    end
end)

RegisterCommand('animations', function()
    Animations.OpenInterface()
end, false)

RegisterKeyMapping('animations', '🕺 Menu Animation', 'keyboard', Config.InterfaceKey)
