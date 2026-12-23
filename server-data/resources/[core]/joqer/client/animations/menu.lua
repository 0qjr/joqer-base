Joqer.Animations = Joqer.Animations or {}

local Animations = Joqer.Animations
local Config = JoqerConfig.Animations
local ARROW = '→→→'

local actionIndex = {}
local dynamicMenus = setmetatable({}, { __mode = 'k' })

local function dynamic(menu, build)
    menu.rebuild = function()
        menu.items = build()
    end
    menu.items = build()
    dynamicMenus[menu] = true
    return menu
end

local function rebuild(menu)
    menu.rebuild()
    Joqer.RefreshMenu()
end

local function emoteActions(emote)
    local play = "Jouer l'emote"
    if emote.sharedAnim then
        play = emote.sharedAnim.carry and "Porter quelqu'un" or "Proposer l'emote"
    end
    return {
        play,
        Animations.Favorites[emote.emoteId] and 'Enlever favoris' or 'Mettre favoris',
        Animations.Binds[emote.emoteId] and 'Déjà bind' or 'Ajouter en bind'
    }
end

local function emoteItem(emote, prefix)
    return {
        type = 'list',
        name = (prefix or '') .. emote.name,
        description = "Joue l'animation " .. emote.ref,
        options = emoteActions(emote),
        index = actionIndex[emote.emoteId] or 1,
        onChange = function(_, index)
            actionIndex[emote.emoteId] = index
        end,
        onSelect = function(item)
            if not Animations.CanPlay() then
                Animations.Notify("~r~Cette animation n'est pas débloquée")
                return
            end
            local action = item.index or 1
            if action == 1 then
                CreateThread(function()
                    if emote.sharedAnim then
                        Animations.RequestShared(emote)
                    else
                        Animations.Play(emote.emoteId)
                    end
                end)
            elseif action == 2 then
                Animations.ToggleFavorite(emote)
            else
                Animations.ToggleBind(emote)
            end
            item.options = emoteActions(emote)
        end
    }
end

local function sortById(emotes)
    table.sort(emotes, function(left, right) return left.emoteId < right.emoteId end)
    return emotes
end

local function menuEmoji(emote)
    local menu = Animations.Menus[emote.menu or '']
    return Animations.Emoji(menu and menu.name or '')
end

local function categoryMenu(menuRef)
    local menu = Animations.Menus[menuRef]
    local emotes = {}
    for _, emote in pairs(Animations.Emotes) do
        if emote.menu == menuRef or (menuRef == 'other' and not emote.menu) then
            if not (emote.sharedAnim and emote.sharedAnim.carry == 'target') then
                emotes[#emotes + 1] = emote
            end
        end
    end
    local items = {}
    for _, emote in ipairs(sortById(emotes)) do
        items[#items + 1] = emoteItem(emote)
    end
    if #items == 0 then
        items[1] = { type = 'button', name = 'Aucun résultat' }
    end
    return { title = Animations.StripEmoji(menu.name), subtitle = 'Animations', items = items }
end

local function searchMenu(term)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Recherche' }
    return dynamic(menu, function()
        local items = {
            {
                type = 'button',
                name = 'Supprimer la recherche en cours',
                rightLabel = term,
                onSelect = function()
                    local value = Joqer.Input('Entrez un nom')
                    if not value then return end
                    term = value:lower()
                    rebuild(menu)
                end
            }
        }
        local results = {}
        for _, emote in pairs(Animations.Emotes) do
            if emote.ref:lower():find(term, 1, true) or emote.name:lower():find(term, 1, true) or tostring(emote.emoteId):find(term, 1, true) then
                results[#results + 1] = emote
            end
        end
        for _, emote in ipairs(sortById(results)) do
            items[#items + 1] = emoteItem(emote)
        end
        if #results == 0 then
            items[#items + 1] = { type = 'button', name = 'Aucun résultat pour : ' .. term }
        end
        return items
    end)
end

local function favoritesMenu()
    return dynamic({ title = JoqerConfig.ServerName, subtitle = 'Favoris' }, function()
        local ids = {}
        for id in pairs(Animations.Favorites) do
            if Animations.Emotes[id] then ids[#ids + 1] = id end
        end
        table.sort(ids)
        local items = {}
        for _, id in ipairs(ids) do
            local emote = Animations.Emotes[id]
            items[#items + 1] = emoteItem(emote, menuEmoji(emote))
        end
        if #items == 0 then
            items[1] = { type = 'button', name = 'Aucune animation en favoris...', locked = true }
        end
        return items
    end)
end

local function bindsMenu()
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Binds' }
    return dynamic(menu, function()
        local items = {
            {
                type = 'button',
                name = 'Ajouter un bind',
                description = 'Cliquez pour ajouter un bind à partir de son nom',
                rightLabel = '-',
                onSelect = function()
                    local name = Joqer.Input("Nom de l'animation")
                    if not name then return end
                    local emote = Animations.ByRef[name:lower()]
                    if not emote then
                        Animations.Notify(('~r~Animation inconnue (%s)...'):format(name))
                        return
                    end
                    Animations.ToggleBind(emote)
                    rebuild(menu)
                end
            }
        }
        for id, slot in pairs(Animations.Binds) do
            local emote = Animations.Emotes[id]
            if emote then
                items[#items + 1] = {
                    type = 'button',
                    name = menuEmoji(emote) .. emote.name,
                    description = 'Pour modifier vos binds, accédez à vos options GTA\nCliquez pour supprimer un bind',
                    rightLabel = tostring(slot),
                    onSelect = function()
                        Animations.ToggleBind(emote)
                        rebuild(menu)
                    end
                }
            end
        end
        return items
    end)
end

local function sortedKeys(tbl)
    local keys = {}
    for key in pairs(tbl) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

local function specificWalkMenu(definition)
    return dynamic({ title = JoqerConfig.ServerName, subtitle = 'Démarches' }, function()
        local current = Animations.CurrentWalk(definition) or ''
        local items = {
            {
                type = 'button',
                name = '❌ Supprimer sa démarche',
                onSelect = function()
                    Animations.SetWalk(definition, 'default')
                end
            }
        }
        for _, name in ipairs(sortedKeys(Config.Walks)) do
            local clipset = Config.Walks[name]
            local selected = current:lower() == clipset:lower()
            items[#items + 1] = {
                type = 'button',
                name = (selected and '~h~' or '') .. name,
                description = 'Défini la démarche de votre personnage à ' .. name .. '\n\nNom interne : ' .. clipset,
                rightLabel = selected and '✅' or '',
                onSelect = function()
                    Animations.SetWalk(definition, clipset)
                end
            }
        end
        return items
    end)
end

local function walksMenu()
    return dynamic({ title = JoqerConfig.ServerName, subtitle = 'Démarches' }, function()
        local items = {}
        for _, definition in ipairs(Config.MovementTypes) do
            local current = Animations.CurrentWalk(definition)
            local global = definition == 'global'
            items[#items + 1] = {
                type = 'button',
                name = Config.ClipsetDefinition[definition] .. (global and '' or ' (VIP⭐)'),
                rightLabel = current and Animations.WalksByClipset[current] or ARROW,
                description = not global and not LocalPlayer.state.vip and 'Réservé aux VIP' or nil,
                locked = not global and not LocalPlayer.state.vip,
                submenu = function() return specificWalkMenu(definition) end
            }
        end
        return items
    end)
end

local function expressionsMenu()
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Humeurs' }
    local term
    return dynamic(menu, function()
        local items = {
            {
                type = 'button',
                name = term and '~r~Supprimer la recherche en cours' or '~b~Rechercher',
                rightLabel = term or '🔎',
                onSelect = function()
                    if term then
                        term = nil
                    else
                        term = Joqer.Input('Entrez un nom')
                    end
                    rebuild(menu)
                end
            }
        }
        for _, name in ipairs(sortedKeys(Config.Expressions)) do
            local expression = Config.Expressions[name]
            if not term or name:lower():find(term:lower(), 1, true) or expression:lower():find(term:lower(), 1, true) then
                items[#items + 1] = {
                    type = 'button',
                    name = name,
                    description = "Défini l'expréssion de votre personnage à " .. name,
                    rightLabel = '',
                    onSelect = function()
                        Animations.SetExpression(expression)
                    end
                }
            end
        end
        return items
    end)
end

local function optionsMenu()
    return {
        title = JoqerConfig.ServerName,
        subtitle = 'Options',
        items = {
            { type = 'button', name = '🚶‍♀️ Démarches', rightLabel = ARROW, submenu = walksMenu },
            { type = 'button', name = '😲 Humeurs', rightLabel = ARROW, submenu = expressionsMenu }
        }
    }
end

function Animations.BuildMenu()
    local items = {
        { type = 'button', name = '🔩 Options', rightLabel = ARROW, submenu = optionsMenu },
        { type = 'button', name = '🔠 Binds', rightLabel = ARROW, submenu = bindsMenu },
        { type = 'button', name = '🌟 Favoris', rightLabel = ARROW, submenu = favoritesMenu },
        { type = 'subtitle', name = 'Animations & Son' },
        {
            type = 'button',
            name = '~h~Rechercher',
            rightLabel = '🔍',
            submenu = function()
                local term = Joqer.Input('Recherche')
                if not term then return nil end
                return searchMenu(term:lower())
            end
        }
    }
    local human = IsPedHuman(PlayerPedId())
    for _, ref in ipairs(Animations.SortedMenuRefs()) do
        if (ref == 'animal') ~= human then
            items[#items + 1] = {
                type = 'button',
                name = Animations.Menus[ref].name,
                rightLabel = ARROW,
                submenu = function() return categoryMenu(ref) end
            }
        end
    end
    return { title = JoqerConfig.ServerName, subtitle = 'Animations', items = items }
end

AddEventHandler('joqer:animations:optionsChanged', function()
    if not Joqer.IsMenuOpen() then return end
    for menu in pairs(dynamicMenus) do
        menu.rebuild()
    end
    Joqer.RefreshMenu()
end)
