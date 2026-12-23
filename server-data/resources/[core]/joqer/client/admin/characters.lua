Joqer.Admin = Joqer.Admin or {}

local CUFFS = { 'police', 'rose', 'serflex' }
local ARROW = '→→→'
local TITLE = 'Admin'

local watchToken = 0
local cuffs = 1
local stats = nil

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function watch(refresh, immediate)
    watchToken = watchToken + 1
    local token = watchToken
    CreateThread(function()
        while true do
            if not immediate then Wait(JoqerConfig.Admin.PlayersRefreshMs) end
            immediate = false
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

local function run(name, ...)
    Joqer.TriggerCallback('joqer:admin:run', name, { ... })
end

local function percent(value, total)
    return math.floor(value / math.max(total, 1) * 100 + 0.5) .. '%'
end

local function buildManageItems(menu, data)
    if not data then
        menu.items = { { type = 'button', name = 'Chargement...', locked = true } }
        return
    end
    local id = data.characterId
    local function edit(event, title)
        return async(function()
            local value = Joqer.Input(title)
            if value == nil or value == '' then return end
            TriggerServerEvent('joqer:personnages:' .. event, id, value)
        end)
    end
    local items = {
        { type = 'button', name = 'Id du personnage', description = 'Id', rightLabel = tostring(id) },
        { type = 'button', name = 'Nom', description = 'Nom du personnage défini lors de la création du personnage', rightLabel = data.lastname, onSelect = edit('setLastname', 'Entrez le nom de famille') },
        { type = 'button', name = 'Prénom', description = 'Prénom du personnage défini lors de la création du personnage', rightLabel = data.firstname, onSelect = edit('setFirstname', 'Entrez un prénom') },
        { type = 'button', name = 'Nom du créateur', description = 'Nom du créateur de ce personnage', rightLabel = data.creatorName },
        { type = 'button', name = 'Date de création', rightLabel = data.createdLabel },
        { type = 'button', name = 'Dernière utilisation', rightLabel = data.lastUseLabel or '-' },
        { type = 'button', name = 'Date de naissance', rightLabel = data.birthdate, onSelect = edit('setBirthdate', 'Entrez une date') },
        { type = 'button', name = 'Date de création (âge)', description = 'Remplace la date de création utilisée pour calculer l\'âge sur les papiers. Vide = date réelle.', rightLabel = '-', onSelect = async(function()
            local value = Joqer.Input('Entrez une date (JJ/MM/AAAA), vide pour réinitialiser')
            if value == nil then return end
            TriggerServerEvent('joqer:personnages:setCreationDate', id, value)
        end) },
        { type = 'button', name = 'Âge calculé', description = 'Âge affiché sur la carte d\'identité et le permis', rightLabel = data.age and (data.age .. ' ans') or '?' },
        { type = 'button', name = 'Sexe', description = 'Homme ou Femme', rightLabel = data.man and 'Homme' or 'Femme' },
        { type = 'button', name = 'Ped', description = 'Modèle du personnage, les modèles mp_X_freemode_01 sont des personnages classique du multijoueur', rightLabel = data.model },
        { type = 'button', name = 'Temps de jeu', description = 'Temps passé avec ce personnage', rightLabel = ('%d h %02d'):format(data.playtime // 60, data.playtime % 60) }
    }
    local function add(item) items[#items + 1] = item end
    if data.loadedByName then
        add({ type = 'button', name = '~g~Chargé par', description = 'Le personnage est chargé par un joueur', rightLabel = data.loadedByName })
        add({ type = 'button', name = '~g~Forcer le déchargement du personnage', description = 'Le joueur revient au choix du personnage', rightLabel = ARROW, onSelect = async(function()
            if Joqer.Prompt({ title = 'Personnage', description = 'Renvoyer ce joueur au choix du personnage ?' }) == 2 then TriggerServerEvent('joqer:personnages:unload', id) end
        end) })
    else
        add({ type = 'button', name = '~g~Charger le personnage sur soi', description = 'Votre personnage actuel est enregistré, puis vous jouez celui-ci', rightLabel = ARROW, onSelect = async(function()
            if Joqer.Prompt({ title = 'Personnage', description = 'Quitter votre personnage pour jouer celui-ci ?' }) == 2 then TriggerServerEvent('joqer:personnages:loadOnSelf', id) end
        end) })
    end
    add({ type = 'subtitle', name = 'Management' })
    add({ type = 'checkbox', name = 'Verrouiller le personnage', description = 'Un personnage verrouillé reste enregistré mais ne peut plus être joué', checked = data.locked, onChange = function(_, checked)
        TriggerServerEvent('joqer:personnages:lock', id, checked)
    end })
    if Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner then
        add({ type = 'button', name = 'Supprimer le personnage', description = 'Supprime définitivement le personnage (il disparaît de la sélection du joueur)', rightLabel = ARROW, onSelect = async(function()
            if Joqer.Prompt({ title = 'Personnage', description = 'Supprimer definitivement ce personnage ?' }) ~= 2 then
                return Joqer.Notify('~o~Action annulée')
            end
            TriggerServerEvent('joqer:personnages:delete', id)
        end) })
    end
    add({ type = 'checkbox', name = 'Case Mort RP', description = 'Le joueur attend une mort RP', checked = data.mortRp, onChange = async(function() run('mortrp', id) end) })
    add({ type = 'button', name = 'Inventaire', rightLabel = ARROW, onSelect = async(function() Joqer.Admin.OpenInventory('character-' .. id) end) })
    add({ type = 'button', name = 'Groupes', rightLabel = #data.groups > 0 and ('%d %s'):format(#data.groups, ARROW) or 'Aucun', locked = #data.groups == 0, submenu = #data.groups > 0 and function()
        local list = { title = TITLE, subtitle = 'Groupes du personnage', parent = menu, items = {} }
        for index, group in ipairs(data.groups) do
            list.items[index] = { type = 'button', name = ('(%d) %s'):format(group.id, group.name), rightLabel = group.rank, onSelect = async(function() Joqer.Admin.OpenGroup(list, group.id) end) }
        end
        return list
    end or nil })
    add({ type = 'button', name = 'Comptes bancaires', rightLabel = ARROW, submenu = function() return Joqer.Admin.BankAccountsMenu(nil, { characterId = id }) end })
    add({ type = 'subtitle', name = 'Actions' })
    add({ type = 'button', name = 'Se téléporter au personnage', description = 'Se téléporter au joueur/personnage, fonctionne même si le joueur est hors ligne', onSelect = async(function() run('gotoxcharacter', id) end) })
    add({ type = 'button', name = 'Téléporter le personnage ici', description = 'Téléporter le joueur/personnage sur soi, fonctionne même si le joueur est hors-ligne', onSelect = async(function() run('bringxcharacter', id) end) })
    add({ type = 'button', name = 'Tuer le personnage', description = 'Tue le joueur/personnage, le joueur se reconnectera mort s\'il était déconnecté', onSelect = function()
        TriggerServerEvent('joqer:personnages:kill', id)
    end })
    add({ type = 'button', name = 'Ajouter à un groupe', rightLabel = ARROW, onSelect = async(function()
        local groupId = tonumber(Joqer.Input('Id du groupe'))
        if not groupId or groupId <= 0 then return Joqer.Notify('ID invalide') end
        TriggerServerEvent('joqer:personnages:addToGroup', groupId, id)
    end) })
    add({ type = 'button', name = 'Revive le personnage', onSelect = async(function() run('revive', id) end) })
    add({ type = 'button', name = 'Afficher les blessures', locked = not data.loadedByName, onSelect = function()
        local lines = {}
        for part, label in pairs({ haut = 'Haut du corps', bas = 'Bas du corps' }) do
            if data.injuries[part] then lines[#lines + 1] = ('%s : encore %d min'):format(label, math.ceil(data.injuries[part] / 60)) end
        end
        Joqer.Notify(#lines > 0 and table.concat(lines, '\n') or 'Aucune blessure.', nil, 7000)
    end })
    add({ type = 'button', name = 'Obtenir une carte d\'identité', description = 'Met dans votre sac une carte au nom de ce personnage', onSelect = function() TriggerServerEvent('joqer:personnages:card', id, 'idcard') end })
    add({ type = 'button', name = 'Obtenir un permis', description = 'Met dans votre sac un permis de conduire au nom de ce personnage', onSelect = function() TriggerServerEvent('joqer:personnages:card', id, 'card_driver_license') end })
    add({ type = 'list', name = 'Menotter', options = { 'Menotte classique', 'Menotte rose', 'Menotte serflex', 'Retirer' }, index = cuffs, locked = not data.loadedByName, onChange = function(_, index) cuffs = index end,
        onSelect = async(function()
            if CUFFS[cuffs] then run('effect', id, 'cuff', CUFFS[cuffs]) else run('effect', id, 'uncuff') end
        end) })
    add({ type = 'checkbox', name = 'Grand inventaire', description = ('Le sac peut porter %d kg'):format(math.floor(JoqerConfig.Inventaire.GrandInventaire)), checked = data.bigBag, onChange = function(_, checked)
        TriggerServerEvent('joqer:personnages:bigBag', id, checked)
    end })
    menu.items = items
end

local function manageMenu(parent, charId)
    local menu = { title = TITLE, subtitle = 'Gestion des personnages', parent = parent }
    buildManageItems(menu, nil)
    return menu
end

local function watchManage(menu, charId)
    watch(function()
        local data = Joqer.TriggerCallback('joqer:personnages:record', charId)
        if data then buildManageItems(menu, data) end
    end, true)
end

local function listMenu(parent, search)
    local menu = { title = TITLE, subtitle = 'Liste des personnages', parent = parent, onClose = unwatch }
    local function rebuild(result)
        if not result then
            menu.items = { { type = 'button', name = 'Chargement...', locked = true } }
            return
        end
        local items = {}
        for _, entry in ipairs(result.list) do
            items[#items + 1] = { type = 'button', name = ('(%d) %s %s'):format(entry.characterId, entry.firstname, entry.lastname), rightLabel = ARROW, submenu = function()
                local manage = manageMenu(menu, entry.characterId)
                manage.onClose = function() watch(function() rebuild(Joqer.TriggerCallback('joqer:personnages:search', search)) end) end
                watchManage(manage, entry.characterId)
                return manage
            end }
        end
        if result.more then
            items[#items + 1] = { type = 'button', name = 'Et +', description = 'Non affiché pour l\'opti', locked = true }
        end
        menu.items = items
    end
    rebuild(Joqer.TriggerCallback('joqer:personnages:search', search))
    menu.rebuild = rebuild
    return menu
end

local function openList(menu, search)
    local list = listMenu(menu, search)
    Joqer.OpenMenu(list)
    watch(function() list.rebuild(Joqer.TriggerCallback('joqer:personnages:search', search)) end)
end

local function buildRootItems(menu)
    local items = {
        { type = 'button', name = 'Recherche personnage par pseudo', description = 'Chercher un personnage à partir du pseudo de son créateur', rightLabel = '-', onSelect = async(function()
            local value = Joqer.Input('Entrez un pseudo')
            if value == nil then return end
            openList(menu, { creatorName = value })
        end) },
        { type = 'button', name = 'Recherche personnage par nom/prénom', description = 'Chercher un personnage à partir de son nom ou prénom', rightLabel = '-', onSelect = async(function()
            local value = Joqer.Input('Entrez un nom')
            if value == nil then return end
            openList(menu, value)
        end) },
        { type = 'button', name = 'Recherche personnage par id', description = 'Chercher un personnage à partir de son characterId, ceci ne permet pas de chercher à partir de l\'id du joueur en ligne !', rightLabel = '-', onSelect = async(function()
            local value = Joqer.Input('Entrez un id')
            if value == nil then return end
            openList(menu, tonumber(value))
        end) },
        { type = 'subtitle', name = 'Infos générales' },
        { type = 'button', name = 'Charger les données...', rightLabel = ARROW, onSelect = async(function()
            stats = Joqer.TriggerCallback('joqer:personnages:stats')
            buildRootItems(menu)
            Joqer.RefreshMenu()
        end) }
    }
    if stats then
        local list = {
            { type = 'button', name = 'Nombre total de personnages', description = 'Nombre de personnage existant sur le serveur entier, même bloqué ou inutilisé', rightLabel = tostring(stats.numberCharacters) },
            { type = 'button', name = 'Total de joueurs', description = 'Nombre total de joueur enregistré sur le serveur', rightLabel = tostring(stats.numberPlayers) },
            { type = 'button', name = '% illégal', rightLabel = percent(stats.illegalPlayers, stats.weeksActive) },
            { type = 'button', name = '% légal', rightLabel = percent(stats.legalPlayers, stats.weeksActive) },
            { type = 'button', name = '% service public', rightLabel = percent(stats.publicPlayers, stats.weeksActive) },
            { type = 'button', name = 'Actif dans les 2 semaines', rightLabel = tostring(stats.weeksActive) },
            { type = 'button', name = 'Actif dans les 24h', description = 'Nombre de personnage actif dans les dernières 24h, les dates correspondent au dernier chargement du personnage par un joueur ou staff', rightLabel = tostring(stats.activeLastDay) },
            { type = 'button', name = 'Actif dans la semaine', description = 'Nombre de personnage actif dans les derniers 7 jours, ceci ne se reset pas le lundi ! Les dates correspondent au dernier chargement du personnage par un joueur ou staff', rightLabel = tostring(stats.activeLastWeek) },
            { type = 'button', name = 'Créé dans la semaine', description = 'Nombre de personnage créé dans les derniers 7 jours, ceci ne se reset pas le lundi ! Les dates correspondent à la première création du personnage', rightLabel = tostring(stats.createdLastWeek) },
            { type = 'button', name = 'Personnages verrouillés', rightLabel = tostring(stats.lockedCharacters) },
            { type = 'button', name = 'Personnages déverrouillés', rightLabel = tostring(stats.unlockedCharacters) },
            { type = 'button', name = 'Nombre d\'hommes', description = 'Nombre de personnage homme existant (déverrouillé uniquement)', rightLabel = tostring(stats.numberMan) },
            { type = 'button', name = 'Nombre de femmes', description = 'Nombre de personnage femme existant (déverrouillé uniquement)', rightLabel = tostring(stats.numberWoman) }
        }
        for _, item in ipairs(list) do items[#items + 1] = item end
    end
    menu.items = items
end

function Joqer.Admin.CharactersMenu(parent)
    local menu = { title = TITLE, subtitle = 'Personnages', parent = parent }
    buildRootItems(menu)
    return menu
end

function Joqer.Admin.CharacterManageMenu(parent, charId)
    local manage = manageMenu(parent, charId)
    manage.onClose = unwatch
    watchManage(manage, charId)
    return manage
end

for _, name in ipairs({ 'xcharactermenu', 'menuxcharacter', 'menuperso', 'mxc' }) do
    RegisterCommand(name, function(_, args)
        if Joqer.GroupRank(Joqer.PlayerData.group) < Joqer.Groups.admin or Joqer.HasFocus() then return end
        local charId = tonumber(args[1])
        if not charId then return Joqer.Notify(('~r~Usage : /%s <id perso>'):format(name)) end
        CreateThread(function()
            local list = listMenu(Joqer.Admin.CharactersMenu(Joqer.Admin.BuildMenu()), charId)
            local manage = manageMenu(list, charId)
            manage.onClose = function() watch(function() list.rebuild(Joqer.TriggerCallback('joqer:personnages:search', charId)) end) end
            Joqer.OpenMenu(manage)
            watchManage(manage, charId)
        end)
    end, false)
end
