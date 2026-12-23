Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Admin
local ARROW = '→→→'
local TITLE = 'Admin'
local TRACK_DURATION_MS = 600000

local SEARCH_MODES = {
    { label = 'Nom / ID / Discord', value = 'default' },
    { label = 'Groupe (id/nom)', value = 'group' },
    { label = 'Joueurs noobs', value = 'newbie' },
    { label = 'Joueurs dans mon instance', value = 'instance' }
}
local ZONES = { 10, 50, 100, 200 }
local SORT_FIELDS = { "Nom d'utilisateur", 'Prénom RP', 'Nom', 'Id session', 'Id personnage' }
local SORTS = {}
for index, label in ipairs(SORT_FIELDS) do
    SORTS[index] = { label = label, sort = index, reverse = false }
    SORTS[#SORT_FIELDS + index] = { label = 'Inverse ' .. label, sort = index, reverse = true }
end
local DURATION_UNITS = { { 3110400000, 'siècles' }, { 31104000, 'ans' }, { 2592000, 'mois' }, { 86400, 'j' }, { 3600, 'h' }, { 60, 'min' }, { 1, 'sec' } }
local CUFFS = { 'police', 'rose', 'serflex' }
local PLATFORMS = { twitch = 'Twitch', youtube = 'YouTube', tiktok = 'TikTok' }
local TASKS = { { 'inChat', 'Discuter' }, { 'inPauseMenu', 'Pause' }, { 'inMenu', 'Menu' }, { 'inInventory', 'Inventaire' }, { 'isAFK', 'Absent' } }

local options = {
    coloredNames = GetResourceKvpInt('joqer:colored_names') == 0,
    staffFirst = GetResourceKvpInt('joqer:staff_first') == 1,
    username = GetResourceKvpInt('joqer:admin_username') == 0,
    firstname = GetResourceKvpInt('joqer:admin_firstname') == 0,
    lastname = GetResourceKvpInt('joqer:admin_lastname') == 0,
    tag = GetResourceKvpInt('joqer:admin_tag') == 0,
    groupCounts = GetResourceKvpInt('joqer:admin_groupcounts') == 1
}
local state = { mode = 1, offline = false, sortChoice = 4, onlyInstance = false, tpType = 1, zone = 1, includeSelf = false, skin = 1, cuffs = 1, warn = 1, watch = 1 }
local players, inZone, total, groupCounts = {}, 0, 0, {}
local watchToken = 0
local trackedPlayer = nil

local function run(name, ...)
    Joqer.TriggerCallback('joqer:admin:run', name, { ... })
end

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function isOwner()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner
end

local function can(command)
    return Joqer.Admin.Can(command)
end

local function isAdmin()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.admin
end

local function withInput(title, send)
    return async(function()
        local text = Joqer.Input(title)
        if text and text ~= '' then send(text) end
    end)
end

local function formatDuration(seconds, maxParts)
    seconds = math.floor(seconds + 0.5)
    if seconds <= 0 then return seconds .. 's' end
    local parts = {}
    for _, unit in ipairs(DURATION_UNITS) do
        if seconds >= unit[1] and #parts < (maxParts or #DURATION_UNITS) then
            local count = seconds // unit[1]
            seconds = seconds - count * unit[1]
            parts[#parts + 1] = count .. unit[2]
        end
    end
    return table.concat(parts, ' ')
end

local function watch(refresh)
    watchToken = watchToken + 1
    local token = watchToken
    CreateThread(function()
        while true do
            Wait(Config.PlayersRefreshMs)
            if token ~= watchToken or not Joqer.IsMenuOpen() then return end
            refresh()
            if token ~= watchToken or not Joqer.IsMenuOpen() then return end
            Joqer.RefreshMenu()
        end
    end)
end

local function unwatch()
    watchToken = watchToken + 1
end

local function fetchPlayers()
    local result = Joqer.TriggerCallback('joqer:admin:search', state.term, state.offline, SEARCH_MODES[state.mode].value)
    if not result then return false end
    players, inZone, total = result.players or {}, result.inZone or 0, result.total or 0
    if options.groupCounts then groupCounts = Joqer.TriggerCallback('joqer:admin:groupCounts') or {} end
    return true
end

local function rowLabel(entry)
    local character = entry.character or {}
    local text = ''
    local function append(value, separator)
        text = text .. (text ~= '' and separator or '') .. tostring(value or '')
    end
    if options.tag then append(character.tag, ' ') end
    if options.firstname then append(character.firstname, ' ') end
    if options.lastname then append(character.lastname, ' ') end
    if options.username then append(entry.name, ' - ') end
    local color = Config.PermissionsColors[entry.permission]
    if options.coloredNames and color then
        text = ('<span style="color: rgb(%d %d %d);">%s</span>'):format(color.r, color.g, color.b, text)
    end
    return text
end

local function sortKey(entry)
    local character = entry.character
    local sort = SORTS[state.sortChoice].sort
    if sort == 1 then return entry.name or '' end
    if sort == 2 then return character and character.firstname or 'Z' end
    if sort == 3 then return character and character.lastname or 'Z' end
    if sort == 5 then return character and character.id or 0 end
    return entry.source or 0
end

local function sortedPlayers()
    local list = {}
    for index, entry in ipairs(players) do list[index] = entry end
    local reverse = SORTS[state.sortChoice].reverse
    table.sort(list, function(a, b)
        if options.staffFirst then
            local rankA, rankB = Joqer.GroupRank(a.permission), Joqer.GroupRank(b.permission)
            if rankA ~= rankB then
                if reverse then return rankA < rankB end
                return rankA > rankB
            end
        end
        local keyA, keyB = sortKey(a), sortKey(b)
        if keyA == keyB then return false end
        if reverse then return keyA > keyB end
        return keyA < keyB
    end)
    return list
end

local function trackPlayer(serverId, name)
    trackedPlayer = serverId
    CreateThread(function()
        local blip
        local stopAt = GetGameTimer() + TRACK_DURATION_MS
        while trackedPlayer == serverId and GetGameTimer() < stopAt do
            local coords = Joqer.TriggerCallback('joqer:admin:coords', serverId)
            if trackedPlayer ~= serverId then break end
            if not coords then
                Joqer.Notify('~r~Joueur introuvable, suivi arrete.')
                break
            end
            if blip then
                SetBlipCoords(blip, coords.x, coords.y, coords.z)
            else
                blip = AddBlipForCoord(coords.x, coords.y, coords.z)
                SetBlipSprite(blip, 280)
                SetBlipColour(blip, 1)
                SetBlipRoute(blip, true)
                SetBlipRouteColour(blip, 1)
                BeginTextCommandSetBlipName('STRING')
                AddTextComponentSubstringPlayerName(name)
                EndTextCommandSetBlipName(blip)
            end
            Wait(1000)
        end
        if blip then RemoveBlip(blip) end
        if trackedPlayer == serverId then trackedPlayer = nil end
    end)
end

local function buildHealthMenu(info)
    local id = info.character.id
    local injuries = Player(info.source).state.blessures or {}
    local function injury(name, part)
        return { type = 'button', name = name, description = 'Haut : ni arme ni combat. Bas : pas de course. Durée en minutes, 0 pour lever.', rightLabel = injuries[part] and formatDuration(injuries[part], 2) or 'NON', onSelect = async(function()
            local minutes = tonumber(Joqer.Input('Durée en minutes', '30', '30'))
            if minutes then run('effect', id, 'ata' .. part, math.floor(minutes)) end
        end) }
    end
    return {
        title = TITLE,
        subtitle = 'Santé',
        items = {
            { type = 'button', name = 'Heal', onSelect = async(function() run('heal', id) end) },
            { type = 'button', name = 'Revive', onSelect = async(function() run('revive', id) end) },
            { type = 'button', name = 'Donner de l\'armure', locked = not can('armor'), onSelect = async(function() run('armor', id, 100) end) },
            { type = 'button', name = 'Retirer l\'armure', locked = not can('armor'), onSelect = async(function() run('armor', id, 0) end) },
            { type = 'button', name = 'Feed', locked = not can('feed'), onSelect = async(function() run('feed', id) end) },
            injury('ATA (haut de corps)', 'haut'),
            injury('ATA (bas de corps)', 'bas'),
            { type = 'button', name = 'Retirer les blessures', locked = not injuries.haut and not injuries.bas, onSelect = async(function() run('effect', id, 'clearata') end) }
        }
    }
end

local function buildPlayerOptionsMenu(info)
    local id = info.character.id
    return {
        title = TITLE,
        subtitle = 'Options',
        items = {
            { type = 'checkbox', name = 'Personne muette', description = 'Coupe la voix du joueur jusqu\'à ce que la case soit décochée', locked = not can('mutevoice'), checked = info.sanctions.flags.mute_voice ~= nil, onChange = async(function() run('mutevoice', id) end) },
            { type = 'checkbox', name = 'Boosted unarmed damage', description = 'Coups de poing cinq fois plus forts', locked = not can('boostpoings'), checked = info.options.boosted == true, onChange = async(function() run('boostpoings', id) end) }
        }
    }
end

local function askOutfit(apply)
    return async(function()
        local list = Joqer.TriggerCallback('joqer:tenues:staff') or {}
        local names = {}
        for index, outfit in ipairs(list) do names[index] = ('%d (%s)'):format(outfit.id, outfit.name) end
        if #names == 0 then return Joqer.Notify('~o~Aucune tenue enregistrée : menu admin, Vêtements.') end
        local number = Joqer.Input('N° de la tenue : ' .. table.concat(names, ', '):sub(1, 180))
        if tonumber(number) then apply(number) end
    end)
end

local function buildTrollMenu(info)
    local items = {}
    if info.offline then return { title = TITLE, subtitle = 'Troll', items = items } end
    local id = info.character.id
    local function effect(effect, extra)
        return async(function() run('effect', id, effect, extra) end)
    end
    if isOwner() then
        items[#items + 1] = { type = 'checkbox', name = 'Visible uniquement pour lui', description = 'Le joueur se voit, les autres ne le voient plus', checked = info.options.onlyHim == true, onChange = async(function() run('seulpourlui', id) end) }
    end
    local list = {
        { type = 'button', name = 'Tuer', onSelect = effect('kill') },
        { type = 'button', name = 'Revive', onSelect = async(function() run('revive', id) end) },
        { type = 'button', name = 'Casser sa voiture', onSelect = effect('breakvehicle') },
        { type = 'button', name = 'Supprimer sa voiture', onSelect = effect('deletevehicle') },
        { type = 'button', name = 'Envoyer en l\'air', onSelect = effect('launch') },
        { type = 'button', name = 'Envoyer en l\'air (MEGA)', onSelect = effect('launch', 'mega') },
        { type = 'button', name = 'Shockwave', onSelect = effect('shockwave') },
        { type = 'button', name = 'Faire tomber', onSelect = effect('ragdoll', 10) },
        { type = 'button', name = 'Faire tomber 10s', onSelect = effect('ragdoll', 10000) },
        { type = 'button', name = 'Forcer à se relever', onSelect = effect('ragdoll', -1) },
        { type = 'button', name = 'Mettre en feu', onSelect = effect('fire', 1) },
        { type = 'button', name = 'Arrêter le feu', onSelect = effect('fire', 0) },
        { type = 'button', name = 'Faire une emote', onSelect = async(function()
            local emote = Joqer.Input('Emote')
            if emote == nil then return end
            run('effect', id, 'emote', emote)
        end) },
        { type = 'button', name = 'Stopper l\'emote', onSelect = effect('stopemote') },
        { type = 'button', name = 'Mettre nu', onSelect = effect('nu') },
        { type = 'button', name = 'Mettre une tenue (N°)', onSelect = askOutfit(function(number) run('effect', id, 'tenue', number) end) },
        { type = 'button', name = 'Mettre une tenue aléatoire', onSelect = effect('tenuealeatoire') },
        { type = 'button', name = 'Rendre sa tenue', onSelect = effect('rhabiller') },
        { type = 'button', name = 'Faire un /me', onSelect = withInput('Texte du /me', function(text) run('effect', id, 'me', text) end) },
        { type = 'button', name = 'Message au dessus de la tête', description = 'Vide pour l\'enlever', onSelect = async(function()
            local text = Joqer.Input('Message')
            if text then run('effect', id, 'texte', text) end
        end) },
        { type = 'button', name = 'Voler le skin', description = 'Prend son apparence jusqu\'à la prochaine connexion', onSelect = effect('volerskin') },
        { type = 'button', name = 'Mettre une cagoule', onSelect = effect('hood') },
        { type = 'button', name = 'Retirer la cagoule', onSelect = effect('unhood') },
        { type = 'list', name = 'Menotter', options = { 'Menotte classique', 'Menotte rose', 'Menotte serflex' }, index = state.cuffs, onChange = function(_, index) state.cuffs = index end,
            onSelect = async(function() run('effect', id, 'cuff', CUFFS[state.cuffs]) end) },
        { type = 'button', name = 'Retirer les menottes', onSelect = effect('uncuff') }
    }
    for _, item in ipairs(list) do items[#items + 1] = item end
    return { title = TITLE, subtitle = 'Troll', items = items }
end

local function historyItem(name, list)
    return { type = 'button', name = name, rightLabel = #list > 0 and ('%d %s'):format(#list, ARROW) or 'Aucun(e)', locked = #list == 0, submenu = #list > 0 and function()
        local items = {}
        for index, entry in ipairs(list) do
            items[index] = { type = 'button', name = entry.date, rightLabel = entry.author or 'Console', description = (entry.fin and ('Jusqu\'au : %s\n'):format(entry.fin) or '') .. (entry.reason ~= '' and entry.reason or 'Sans raison') }
        end
        return { title = TITLE, subtitle = name, items = items }
    end or nil }
end

local function buildRecordMenu(info)
    local id = info.character and info.character.id
    local flags, history = info.sanctions.flags, info.sanctions.list
    local function sanction(name, kind, commandName)
        local current = flags[kind]
        local description = current and ('%s%s'):format(current.reason ~= '' and current.reason or 'Sans raison', current.until_at > 0 and ' · encore ' .. formatDuration(current.until_at - info.now, 2) or '') or 'Durée avec son unité (30m, 12h, 3j…), 0 pour sans limite'
        return { type = 'checkbox', name = name, description = description, locked = not id or not can(commandName), checked = current ~= nil, onChange = async(function(item)
            if current then return run(commandName, id) end
            local duration = Joqer.Input('Durée (ex : 30m, 12h, 3j) · 0 = sans limite', '0', '0')
            local reason = duration and Joqer.Input('Raison')
            if not reason then
                item.checked = false
                return Joqer.RefreshMenu()
            end
            run(commandName, id, duration, reason)
        end) }
    end
    local items = {
        { type = 'button', name = 'Classement', description = 'Place du joueur au temps de jeu sur le serveur', rightLabel = info.rank and ('%d / %d'):format(info.rank.place, info.rank.total) or '-' }
    }
    if info.created then
        local seniority = info.now - info.created
        items[#items + 1] = { type = 'button', name = 'Ancienneté', rightLabel = formatDuration(seniority, 3), onSelect = function()
            Joqer.Notify(formatDuration(seniority))
        end }
    end
    items[#items + 1] = { type = 'button', name = 'Temps de jeu', rightLabel = formatDuration(info.sanctions.playtime * 60, 3) }
    if info.discordRegistration then
        items[#items + 1] = { type = 'button', name = 'Inscription discord', description = info.discordRegistration, rightLabel = info.discordRegistration }
    end
    items[#items + 1] = sanction('Banni de l\'illégal', 'illegal', 'banillegal')
    items[#items + 1] = sanction('Banni des armes', 'weapons', 'banarmes')
    if isOwner() then items[#items + 1] = Joqer.Admin.ReportAccessItem(info) end
    items[#items + 1] = sanction('Attend une mort RP', 'mort_rp', 'mortrp')
    items[#items + 1] = { type = 'subtitle', name = 'Historique' }
    items[#items + 1] = historyItem('Kicks', history.kick)
    items[#items + 1] = historyItem('Bans', history.ban)
    items[#items + 1] = historyItem('Warns/Avertissements', history.warn)
    items[#items + 1] = Joqer.Admin.ReportsHistoryItem(info)
    items[#items + 1] = { type = 'subtitle', name = 'Actions' }
    items[#items + 1] = sanction('🔇 Mute la voix', 'mute_voice', 'mutevoice')
    items[#items + 1] = sanction('🔇 Mute le chat', 'mute_chat', 'mutechat')
    items[#items + 1] = { type = 'button', name = 'Kick', rightLabel = '❗', locked = info.offline or not id or not can('kick'), onSelect = async(function()
        local reason = Joqer.Input('Raison du kick')
        if not reason then return Joqer.Notify('~r~Action annulée') end
        run('kick', id, reason)
    end) }
    items[#items + 1] = { type = 'button', name = 'Ban', rightLabel = '❗', locked = not id or not can('ban'), description = 'Étape 1 : la durée avec son unité (30m, 12h, 3j, 2sem, 1mois, 0 = définitif). Étape 2 : la raison. Étape 3 : confirmer.', onSelect = async(function()
        local duration = Joqer.Input('Durée (ex : 30m, 12h, 3j, 2sem, 1mois, 1an) · 0 = définitif')
        if not duration then return end
        duration = duration:gsub('^%s+', ''):gsub('%s+$', '')
        local number = tonumber(duration)
        if number and number > 0 then
            return Joqer.Notify('~r~Ajoutez une unité à la durée : m (minutes), h (heures), j (jours), sem (semaines), mois, an. Exemple : 3j')
        end
        local permanent = number ~= nil
        if not permanent and not duration:match('^%d+%a+$') then
            return Joqer.Notify(('~r~Action annulée (%s/nil)'):format(duration))
        end
        local reason = Joqer.Input('Raison du ban')
        if not reason then return Joqer.Notify('~r~Action annulée') end
        local description = ('Bannir %s, raison : %s ?'):format(permanent and 'définitivement' or ('pour ' .. duration), reason ~= '' and reason or 'Aucune raison')
        if Joqer.Prompt({ title = 'Bannir ' .. tostring(info.name), description = description }) ~= 2 then
            return Joqer.Notify('~o~Action annulée')
        end
        run('ban', id, permanent and '-1' or duration, reason)
    end) }
    items[#items + 1] = { type = 'button', name = 'Ban def', rightLabel = '❗', locked = not id or not can('ban'), onSelect = async(function()
        local reason = Joqer.Input('Raison du ban')
        if not reason then return Joqer.Notify('~r~Action annulée') end
        run('ban', id, '-1', reason)
    end) }
    items[#items + 1] = { type = 'list', name = 'Avertir', description = 'Notifier : le joueur voit l\'avertissement. Discrète : visible du staff seulement.', options = { '❗ Notifier', '❗ Discrète' }, index = state.warn, locked = not id or not can('avertir'),
        onChange = function(_, index) state.warn = index end,
        onSelect = withInput('Raison de l\'avertissement', function(reason)
            if state.warn == 2 then run('avertir', id, 'discret', reason) else run('avertir', id, reason) end
        end) }
    if not info.offline and id then
        items[#items + 1] = { type = 'button', name = 'Afficher un message rouge', rightLabel = '❗', locked = not can('effect'), onSelect = withInput('Message', function(text) run('effect', id, 'messagerouge', text) end) }
        items[#items + 1] = { type = 'button', name = 'Message', onSelect = withInput('Message privé', function(text) run('msg', id, text) end) }
    end
    return { title = TITLE, subtitle = 'Casier', items = items }
end

local function taskLabel(info)
    local bag = Player(info.source).state
    local tasks = {}
    for _, task in ipairs(TASKS) do
        if bag[task[1]] then tasks[#tasks + 1] = task[2] end
    end
    return #tasks > 0 and table.concat(tasks, ', ') or 'Aucun(e)'
end

local function buildPlayerItems(menu, info)
    local character = info.character
    local id = character and character.id
    local self = info.source == GetPlayerServerId(PlayerId())
    local items = { { type = 'subtitle', name = 'Actions' } }
    local function add(item) items[#items + 1] = item end
    if not info.offline then
        add({ type = 'button', name = 'Téléportation vers le joueur', onSelect = async(function() run('goto', id) end) })
        add({ type = 'button', name = 'Téléportation du joueur vers moi', onSelect = async(function() run('bring', id) end) })
        if info.back then
            add({ type = 'button', name = 'Ramener à la position de départ', onSelect = async(function() run('back', id) end) })
        end
        if not self and can('spectate') then
            add({ type = 'button', name = 'Spectate le joueur', onSelect = async(function() run('spectate', id) end) })
        end
        add({ type = 'button', name = 'Expulser du véhicule', locked = info.vehicle == nil or not can('effect'), onSelect = async(function() run('effect', id, 'eject') end) })
        add({ type = 'button', name = 'Aller dans son véhicule', locked = info.vehicle == nil or self or not can('entervehicle'), onSelect = async(function() run('entervehicle', id) end) })
        if not self then
            add({ type = 'button', name = 'Point sur la carte', rightLabel = trackedPlayer == info.source and 'Suivi actif' or '', onSelect = function()
                if trackedPlayer == info.source then
                    trackedPlayer = nil
                    return
                end
                trackPlayer(info.source, info.name)
            end })
        end
        add({ type = 'button', name = 'Message', onSelect = withInput('Message privé', function(text) run('msg', id, text) end) })
        add({ type = 'checkbox', name = 'Bypass conditions', locked = not can('bypass'), description = 'Permet de passer outre les vérifications de markers, entrer dans les propriétés sans les clés, être n\'importe quel job', checked = info.bypass, onChange = async(function()
            run('bypass', id)
        end) })
        if character and isAdmin() then
            add({ type = 'button', name = 'Inventaire', rightLabel = ARROW, onSelect = async(function() Joqer.Admin.OpenInventory('character-' .. id) end) })
            add({ type = 'list', name = 'Menu skin/ped', options = { 'Skin (définitif)', 'Ped (définitif)', 'Ped (temporaire)' }, index = state.skin,
                onChange = function(_, index) state.skin = index end,
                onSelect = async(function(item)
                    if item.index == 1 then return run('skin', id) end
                    local model = Joqer.Input('Modèle du ped')
                    if model and model ~= '' then run('effect', id, item.index == 2 and 'defped' or 'tmpped', model) end
                end) })
        end
        if can('effect') then add({ type = 'button', name = '🤡 Menu Troll', rightLabel = ARROW, submenu = function() return buildTrollMenu(info) end }) end
        if Joqer.Admin.IsStaffMode() then
            add({ type = 'button', name = '🩹 Menu Vie', rightLabel = ARROW, submenu = function() return buildHealthMenu(info) end })
            if not self and can('spectate') then
                add({ type = 'list', name = '📺 Regarder', description = 'Plusieurs POV : flèches gauche et droite pour passer d\'un joueur à l\'autre', options = { '📺 Regarder', '📺 Ajouter une nouvelle POV' }, index = state.watch,
                    onChange = function(_, index) state.watch = index end,
                    onSelect = async(function() Joqer.Admin.WatchPlayer(id, info.name, state.watch == 2) end) })
            end
        end
        add({ type = 'button', name = 'Options', rightLabel = ARROW, submenu = function() return buildPlayerOptionsMenu(info) end })
    else
        add({ type = 'button', name = 'Joueur hors ligne' })
    end
    add({ type = 'button', name = '⚖️ Casier / Sanctions', rightLabel = ARROW, submenu = function() return buildRecordMenu(info) end })
    add({ type = 'subtitle', name = 'Informations' })
    add({ type = 'button', name = 'Nom', rightLabel = info.name, onSelect = async(function()
        if not id or not can('setname') then return end
        local name = Joqer.Input('Entrez un pseudo')
        if not name or name == '' then return end
        run('setname', id, name)
    end) })
    add({ type = 'button', name = 'Discord', rightLabel = info.discord })
    for _, key in ipairs({ 'twitch', 'youtube', 'tiktok' }) do
        add({ type = 'button', name = PLATFORMS[key], description = 'Chaîne du joueur, notée par le staff', rightLabel = info.social[key] or 'Aucun', onSelect = async(function()
            if not can('setsocial') then return end
            local value = Joqer.Input('Chaîne ' .. PLATFORMS[key] .. ' (vide pour effacer)', nil, info.social[key])
            if value then TriggerServerEvent('joqer:personnages:setSocial', info.license, key, value) end
        end) })
    end
    if isOwner() then
        add({ type = 'button', name = 'Permission', description = 'Changer le rang', rightLabel = info.permission, onSelect = async(function()
            if not id then return end
            local rank = Joqer.Input('Rang (user, helper, moderator, admin, owner)')
            if not rank or rank == '' then return end
            run('setpermission', id, rank)
        end) })
    else
        add({ type = 'button', name = 'Permission', rightLabel = info.permission })
    end
    add({ type = 'button', name = 'Première connexion', rightLabel = info.createdLabel or 'N/A' })
    local registration = info.discordRegistration or 'N/A'
    add({ type = 'button', name = 'Inscription Discord', description = registration, rightLabel = registration })
    if not info.offline then
        add({ type = 'button', name = 'Instance', rightLabel = (info.routing or 0) == 0 and 'Aucun(e)' or tostring(info.routing) })
        add({ type = 'button', name = 'Tâche', rightLabel = taskLabel(info) })
    else
        add({ type = 'button', name = 'Dernière connexion: ', rightLabel = info.lastSeenLabel })
    end
    add({ type = 'subtitle', name = ('Slots personnages %d/%d'):format(#info.characters, info.slots) })
    if info.vip then add({ type = 'button', name = 'VIP', rightLabel = info.vip }) end
    if isAdmin() then
        add({ type = 'button', name = 'Transférer les personnages', description = 'Donne tous les personnages de ce compte à un autre compte (id perso du joueur qui les reçoit)', locked = #info.characters == 0, onSelect = async(function()
            local target = tonumber(Joqer.Input('Id perso d\'un personnage du compte qui reçoit'))
            if not target then return end
            if Joqer.Prompt({ title = 'Transférer les personnages', description = ('Donner les %d personnage(s) de %s au compte du personnage #%d ?'):format(#info.characters, tostring(info.name), target) }) ~= 2 then return Joqer.Notify('~o~Action annulée') end
            TriggerServerEvent('joqer:personnages:transfer', info.license, target)
        end) })
        add({ type = 'button', name = 'Ajouter un slot', onSelect = function() TriggerServerEvent('joqer:personnages:slots', info.license, 1) end })
        add({ type = 'button', name = 'Retirer un slot', description = 'Les personnages en trop sont verrouillés, jamais supprimés', locked = info.slots <= 1, onSelect = function() TriggerServerEvent('joqer:personnages:slots', info.license, -1) end })
    end
    add({ type = 'subtitle', name = 'Personnages' })
    for _, entry in ipairs(info.characters) do
        local current = not info.offline and entry.id == id
        add({ type = 'button', name = ('%s%s %s%s'):format(current and '~g~' or '', entry.firstname, entry.lastname, entry.locked and ' 🔒' or ''), rightLabel = tostring(entry.id), submenu = isAdmin() and function() return Joqer.Admin.CharacterManageMenu(menu, entry.id) end or nil })
    end
    menu.items = items
end

local function openPlayer(parent, entry)
    local info = Joqer.TriggerCallback('joqer:admin:playerInfo', entry.source, entry.license, entry.character and entry.character.id)
    if not info then return end
    local menu = { title = TITLE, subtitle = 'Gestion d\'un joueur', parent = parent, items = {} }
    buildPlayerItems(menu, info)
    menu.onClose = function()
        if not parent or not parent.rebuild then return unwatch() end
        watch(function()
            if fetchPlayers() then parent.rebuild() end
        end)
    end
    Joqer.OpenMenu(menu)
    watch(function()
        local fresh = Joqer.TriggerCallback('joqer:admin:playerInfo', info.source, info.license, info.character and info.character.id)
        if fresh then
            info = fresh
            buildPlayerItems(menu, info)
        end
    end)
end
Joqer.Admin.OpenPlayer = openPlayer

function Joqer.Admin.OpenPlayerPage(serverId)
    CreateThread(function() openPlayer(nil, { source = serverId }) end)
end

local function buildZoneMenu(parent)
    local distance = ZONES[state.zone]
    local here = GetEntityCoords(PlayerPedId())
    local count = 0
    for _, player in ipairs(GetActivePlayers()) do
        if #(GetEntityCoords(GetPlayerPed(player)) - here) < distance then count = count + 1 end
    end
    local function zone(effect, extra)
        return async(function() run('zone', effect, distance, state.includeSelf and 1 or 0, extra) end)
    end
    return {
        title = TITLE,
        subtitle = 'Gestion de la zone joueur',
        parent = parent,
        items = {
            { type = 'subtitle', name = 'Joueurs dans la zone : ' .. count },
            { type = 'checkbox', name = 'M\'inclure dedans', checked = state.includeSelf, onChange = function(_, checked) state.includeSelf = checked end },
            { type = 'button', name = 'Téléporter sur moi', onSelect = zone('bring') },
            { type = 'button', name = 'Soigner', onSelect = zone('heal') },
            { type = 'button', name = 'Donner de l\'armure', onSelect = zone('armor') },
            { type = 'button', name = 'Retirer l\'armure', onSelect = zone('removearmor') },
            { type = 'button', name = 'Nourrir', onSelect = zone('feed') },
            { type = 'button', name = 'Tuer', onSelect = zone('kill') },
            { type = 'button', name = 'Revive', onSelect = zone('revive') },
            { type = 'button', name = 'Envoyer en l\'air', onSelect = zone('launch') },
            { type = 'button', name = 'Envoyer en l\'air (MEGA)', onSelect = zone('launch', 'mega') },
            { type = 'button', name = 'Shockwave', onSelect = zone('shockwave') },
            { type = 'button', name = 'Faire tomber', onSelect = zone('ragdoll', 10) },
            { type = 'button', name = 'Faire tomber 10s', onSelect = zone('ragdoll', 10000) },
            { type = 'button', name = 'Forcer à se relever', onSelect = zone('ragdoll', -1) },
            { type = 'button', name = 'Mettre en feu', onSelect = zone('fire', 1) },
            { type = 'button', name = 'Arrêter le feu', onSelect = zone('fire', 0) },
            { type = 'button', name = 'Faire une emote', onSelect = async(function()
                local emote = Joqer.Input('Emote')
                if emote == nil then return end
                run('zone', 'emote', distance, state.includeSelf and 1 or 0, emote)
            end) },
            { type = 'button', name = 'Stopper l\'emote', onSelect = zone('stopemote') },
            { type = 'button', name = 'Mettre nu', onSelect = zone('nu') },
            { type = 'button', name = 'Mettre une tenue (N°)', onSelect = askOutfit(function(number) run('zone', 'tenue', distance, state.includeSelf and 1 or 0, number) end) },
            { type = 'button', name = 'Définir une tenue aléatoire', onSelect = zone('tenuealeatoire') },
            { type = 'button', name = 'Rendre les tenues', onSelect = zone('rhabiller') },
            { type = 'button', name = 'Faire un /me', onSelect = withInput('Texte du /me', function(text) run('zone', 'me', distance, state.includeSelf and 1 or 0, text) end) },
            { type = 'button', name = 'Message au dessus de la tête', onSelect = withInput('Message', function(text) run('zone', 'texte', distance, state.includeSelf and 1 or 0, text) end) },
            { type = 'button', name = 'Retirer les messages au dessus de la tête', onSelect = zone('texte') },
            { type = 'button', name = 'Mettre une cagoule', onSelect = zone('hood') },
            { type = 'button', name = 'Retirer la cagoule', onSelect = zone('unhood') },
            { type = 'button', name = 'Forcer l\'ouverture du menu skin', onSelect = zone('skin') },
            { type = 'button', name = 'Changer de ped (définitif)', onSelect = withInput('Modèle du ped', function(model) run('zone', 'defped', distance, state.includeSelf and 1 or 0, model) end) },
            { type = 'button', name = 'Changer de ped (temporaire)', onSelect = withInput('Modèle du ped', function(model) run('zone', 'tmpped', distance, state.includeSelf and 1 or 0, model) end) }
        }
    }
end

local function buildOptionsMenu(list)
    local function option(name, description, key, kvp, enabledValue)
        return { type = 'checkbox', name = name, description = description, checked = options[key], onChange = function(_, checked)
            options[key] = checked
            SetResourceKvpInt(kvp, checked and enabledValue or 1 - enabledValue)
            list.rebuild()
        end }
    end
    return {
        title = TITLE,
        subtitle = 'Options',
        items = {
            option('Afficher les nbr par groupe', '', 'groupCounts', 'joqer:admin_groupcounts', 1),
            option('Afficher le pseudo', 'Ajoute le pseudo dans la liste des joueurs en ligne', 'username', 'joqer:admin_username', 0),
            option('Afficher le prénom RP', 'Ajoute le prénom RP dans la liste des joueurs en ligne', 'firstname', 'joqer:admin_firstname', 0),
            option('Afficher le tag', 'Ajoute le tag dans la liste des joueurs en ligne', 'tag', 'joqer:admin_tag', 0),
            option('Afficher le nom RP', 'Ajoute le nom RP dans la liste des joueurs en ligne', 'lastname', 'joqer:admin_lastname', 0),
            option('Staff en haut de liste', 'Afficher les staff en haut de la liste pour mieux les reconnaîtres', 'staffFirst', 'joqer:staff_first', 1),
            option('Pseudo en couleur', '', 'coloredNames', 'joqer:colored_names', 0)
        }
    }
end

local function buildListItems(menu)
    local streamed = #GetActivePlayers()
    menu.subtitle = ('Joueurs dans la zone : %d%s/%d'):format(streamed, (inZone > 0 and inZone ~= streamed) and ('|' .. inZone) or '', total)
    local items = {}
    local function add(item) items[#items + 1] = item end
    if isOwner() then
        add({ type = 'button', name = '👮 Staff en service', rightLabel = ARROW, submenu = function()
            local items = {}
            for index, staff in ipairs(Joqer.TriggerCallback('joqer:admin:staffOnDuty') or {}) do
                items[index] = { type = 'button', name = (staff.onDuty and '🟢 ' or '🔴 ') .. staff.name, rightLabel = staff.group, description = staff.onDuty and 'Mode staff activé' or 'Mode staff désactivé', onSelect = function() Joqer.Admin.OpenPlayerPage(staff.source) end }
            end
            if #items == 0 then items[1] = { type = 'button', name = 'Aucun staff en ligne' } end
            return { title = TITLE, subtitle = 'Staff en service', parent = menu, items = items }
        end })
    end
    local modeLabels = {}
    for index, mode in ipairs(SEARCH_MODES) do modeLabels[index] = mode.label end
    add({ type = 'list', name = state.term and ('~r~Supprimer la recherche en cours (%s)'):format(state.term) or '~b~Rechercher', options = modeLabels, index = state.mode,
        description = '🔎 Sélectionnez un mode et validez pour lancer la recherche',
        onChange = function(_, index) state.mode = index end,
        onSelect = async(function()
            if state.term then
                state.term = nil
                state.offline = false
                players = {}
            else
                local mode = SEARCH_MODES[state.mode].value
                if mode == 'newbie' then
                    state.term = '<noobs>'
                elseif mode == 'instance' then
                    state.term = '<instance>'
                else
                    local term = Joqer.Input(mode == 'group' and 'Recherche par groupId ou nom de métier' or 'Entrez votre recherche')
                    if term == nil then return end
                    state.term = term:lower()
                end
            end
            fetchPlayers()
            menu.rebuild()
            Joqer.RefreshMenu()
        end) })
    local zoneLabels = {}
    for index, distance in ipairs(ZONES) do zoneLabels[index] = distance .. 'm' end
    if can('zone') then add({ type = 'list', name = '~o~Zone', options = zoneLabels, index = state.zone, description = '',
        onChange = function(_, index) state.zone = index end,
        submenu = function() return buildZoneMenu(menu) end }) end
    if options.groupCounts then
        local lines = {}
        for name, count in pairs(groupCounts) do lines[#lines + 1] = ('%s : %d'):format(name, count) end
        add({ type = 'button', name = 'Nombre par groupe', description = #lines > 0 and table.concat(lines, '\n') or 'Rien' })
    end
    add({ type = 'button', name = 'Options', rightLabel = ARROW, submenu = function() return buildOptionsMenu(menu) end })
    add({ type = 'checkbox', name = 'Joueurs hors ligne', description = 'Inclut les comptes hors ligne dans la recherche (nom, ID perso, Discord)', checked = state.offline,
        onChange = async(function(item)
            state.offline = item.checked == true
            players = {}
            fetchPlayers()
            menu.rebuild()
            Joqer.RefreshMenu()
        end) })
    local sortLabels = {}
    for index, sort in ipairs(SORTS) do sortLabels[index] = sort.label end
    add({ type = 'list', name = 'Trier par', options = sortLabels, index = state.sortChoice, description = 'Trier l\'affichage des joueurs par la chose spécifiée, ordre alphabétique par défaut',
        onChange = function(_, index)
            state.sortChoice = index
            menu.rebuild()
        end })
    add({ type = 'checkbox', name = 'Uniquement dans l\'instance', checked = state.onlyInstance, onChange = function(_, checked)
        state.onlyInstance = checked == true
        menu.rebuild()
    end })
    add({ type = 'list', name = 'TP Aléatoire', options = { 'Tout', 'Instance' }, index = state.tpType, description = 'Vous téléporte aléatoirement sur un joueur',
        onChange = function(_, index) state.tpType = index end,
        onSelect = async(function()
            if not Joqer.Admin.IsNoclip() then return Joqer.Notify('~r~Vous devez être en noclip pour utiliser cette fonction') end
            run('randomtp', state.tpType == 2 and 1 or 0)
        end) })
    add({ type = 'button', name = 'Débannir (Discord ou license)', description = 'Lève tous les bans actifs de cet identifiant', rightLabel = ARROW, onSelect = async(function()
        local identifier = Joqer.Input('Discord ou license à débannir')
        if identifier and identifier ~= '' then run('unbanid', identifier) end
    end) })
    add({ type = 'subtitle', name = state.offline and 'Joueurs' or 'Joueurs en ligne' })
    local count = 0
    for _, entry in ipairs(sortedPlayers()) do
        if not state.onlyInstance or entry.inInstance then
            count = count + 1
            add({ type = 'button', name = rowLabel(entry), rightLabel = entry.offline and 'Hors-Ligne' or (entry.character and tostring(entry.character.id)) or 'X',
                onSelect = async(function() openPlayer(menu, entry) end) })
        end
    end
    if count == 0 then
        add({ type = 'button', name = state.term and 'Aucun résultat (actualisation en cours...)' or 'Actualisation en cours ...' })
    elseif count >= 30 then
        add({ type = 'button', name = 'Et +' })
    end
    menu.items = items
end

function Joqer.Admin.OpenPlayersMenu(parent)
    if not fetchPlayers() then return end
    local menu = { title = TITLE, parent = parent, onClose = unwatch }
    menu.rebuild = function() buildListItems(menu) end
    menu.rebuild()
    Joqer.OpenMenu(menu)
    watch(function()
        if fetchPlayers() then menu.rebuild() end
    end)
end
