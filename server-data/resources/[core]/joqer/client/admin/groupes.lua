Joqer.Admin = Joqer.Admin or {}

local GroupesConfig = JoqerConfig.Groupes
local ARROW = '→→→'
local TITLE = 'Admin'
local CONFIRM_TITLE = 'Groupe: '
local EVENT_DELAY_MS = 300
local TYPE_KEYS = { 'UNKNOWN', 'LEGAL', 'PUBLIC_SERVICE', 'ILLEGAL', 'TEMP', 'STAFF', 'SOCIETY', 'OTHER' }
local TYPE_NAMES = { 'Inconnu', 'Légal', 'Service public', 'Illégal', 'Temporaire', 'Staff', 'Société', 'Autre' }
local PAY_TIMES = { { 'N/A', 0 }, { '15 minutes', 900 }, { '24 heures', 86400 }, { '7 jours', 604800 } }
local RANK_ACTIONS = { 'Gestion permissions', 'Gestion des payes', '⬆️', '⬇️', 'Renommer', 'Supprimer' }

local PERMISSION_FAMILIES = { { 'knowledge', 'Métier et service' }, { 'chest', 'Coffre' }, { 'group', 'Gestion du groupe' }, { 'property', 'Propriétés' } }
local COLORS = { { 1, 'Rouge' }, { 2, 'Vert' }, { 3, 'Bleu' }, { 5, 'Jaune' }, { 8, 'Rose' }, { 27, 'Violet' }, { 40, 'Noir' }, { 47, 'Orange' }, { 53, 'Turquoise' }, { 0, 'Blanc' } }

local searchType = 1

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function confirm(description)
    return Joqer.Prompt({ title = CONFIRM_TITLE, description = description }) == 2
end

local function validName(name)
    return name ~= nil and #name >= 2 and #name <= 32
end

local function closestPlayer()
    local coords = GetEntityCoords(PlayerPedId())
    local best, bestDistance = nil, GroupesConfig.InviteDistance
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local distance = #(GetEntityCoords(GetPlayerPed(player)) - coords)
            if distance <= bestDistance then
                best, bestDistance = player, distance
            end
        end
    end
    return best and GetPlayerServerId(best)
end

local function statusOf(member)
    if not member.online then return '🔴' end
    return member.duty and '🟢' or '🟡'
end

local function reload(ctx)
    local data = Joqer.TriggerCallback('joqer:admin:groupes:get', ctx.id)
    if not data then return end
    ctx.data = data
    for _, menu in pairs(ctx.menus) do menu.rebuild() end
    Joqer.RefreshMenu()
end

local function act(ctx, action, ...)
    Joqer.TriggerCallback('joqer:admin:groupes:action', action, ctx.id, ...)
    reload(ctx)
end

local function emit(ctx, event, ...)
    TriggerServerEvent('joqer:groupes:' .. event, ctx.id, ...)
    Wait(EVENT_DELAY_MS)
    reload(ctx)
end

local function newMenu(ctx, key, subtitle, build)
    local menu = { title = TITLE, subtitle = subtitle, items = {} }
    menu.rebuild = function() menu.items = build(ctx, menu) end
    menu.rebuild()
    ctx.menus[key] = menu
    return menu
end

local function rankOf(ctx, rankId)
    for _, rank in ipairs(ctx.data.ranks) do
        if rank.id == rankId then return rank end
    end
end

local function sortedRanks(ctx)
    local ranks = {}
    for _, rank in ipairs(ctx.data.ranks) do ranks[#ranks + 1] = rank end
    table.sort(ranks, function(a, b) return a.rank > b.rank end)
    return ranks
end

local function memberOf(ctx, charId)
    for _, member in ipairs(ctx.data.members) do
        if member.characterId == charId then return member end
    end
end

local function addPermissionCheckbox(ctx, items, search, key, label, checked, rankId)
    if search and not label:lower():find(search, 1, true) and not key:lower():find(search, 1, true) then return end
    items[#items + 1] = { type = 'checkbox', name = label, description = 'Permission : ' .. key, checked = checked, onChange = async(function(_, value)
        act(ctx, 'setRankPermission', rankId, key, value)
    end) }
end

local function globalPermissions(ctx)
    return GroupesConfig.Metier(ctx.data.groupType)
end

local function allPermissionsMenu(ctx, rankId, adding)
    return newMenu(ctx, 'allPermissions', 'Gestion groupe', function()
        local items = { { type = 'button', name = ctx.permSearch and '~r~Supprimer la recherche en cours' or '~b~Rechercher une permission', rightLabel = ctx.permSearch or '🔎', onSelect = async(function()
            if ctx.permSearch then
                ctx.permSearch = nil
            else
                local term = Joqer.Input('Entrez votre recherche')
                if not term then return end
                ctx.permSearch = term
            end
            ctx.menus.allPermissions.rebuild()
            Joqer.RefreshMenu()
        end) } }
        local permissions = adding and globalPermissions(ctx) or GroupesConfig.Metier(GroupesConfig.ServiceType)
        for _, permission in ipairs(permissions) do
            local search = ctx.permSearch
            if not search or permission.label:find(search, 1, true) or permission.key:find(search, 1, true) then
                items[#items + 1] = { type = 'button', name = permission.label, description = 'Permission : ' .. permission.key .. '\n', onSelect = async(function()
                    act(ctx, 'setRankPermission', rankId, permission.key, adding)
                    Joqer.CloseMenu()
                end) }
            end
        end
        return items
    end)
end

local function clearPermissionsMenu(ctx, rankId)
    return newMenu(ctx, 'clearPermissions', 'Retirer les permissions', function()
        local items = {}
        for index, family in ipairs(PERMISSION_FAMILIES) do
            items[index] = { type = 'button', name = family[2], description = 'Retire toutes les permissions ' .. family[1] .. '.*', onSelect = async(function()
                if confirm(('Retirer toutes les permissions « %s » ?'):format(family[2])) then act(ctx, 'clearPermissions', rankId, family[1]) end
            end) }
        end
        return items
    end)
end

local function reportMenu(ctx, kind, title, extra)
    local menu = { title = TITLE, subtitle = title, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local rows = Joqer.TriggerCallback('joqer:admin:groupes:report', ctx.id, kind, extra) or {}
        menu.items = {}
        for index, row in ipairs(rows) do
            menu.items[index] = { type = 'button', name = row.name, rightLabel = row.value, onSelect = row.vehicleId and async(function() Joqer.Admin.OpenPersistentVehicle(menu, row.vehicleId) end) or nil }
        end
        if #rows == 0 then menu.items[1] = { type = 'button', name = 'Rien à afficher...', locked = true } end
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

local function adsMenu(ctx)
    local menu = { title = TITLE, subtitle = 'Annonces d\'entreprises', items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local templates = Joqer.TriggerCallback('joqer:jobs:getAdTemplates', ctx.id) or {}
        menu.items = {}
        for index, template in ipairs(templates) do
            menu.items[index] = { type = 'button', name = ('N°%d | %s'):format(template.id, template.name), description = template.message, rightLabel = '~r~X', onSelect = async(function(item)
                if not confirm('Supprimer ce modèle d\'annonce ?') then return end
                if Joqer.TriggerCallback('joqer:jobs:deleteAdTemplate', template.id) then
                    item.locked, item.rightLabel = true, 'Supprimé'
                    Joqer.RefreshMenu()
                end
            end) }
        end
        if #templates == 0 then menu.items[1] = { type = 'button', name = 'Aucun modèle d\'annonce...', locked = true } end
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

local function rankPermissionsMenu(ctx, rankId)
    ctx.permSearch = nil
    return newMenu(ctx, 'rankPermissions', 'Gestion groupe', function()
        local rank = rankOf(ctx, rankId)
        if not rank then return { { type = 'button', name = 'Chargement...', locked = true } } end
        local items = { { type = 'button', name = ctx.permSearch and '~r~Supprimer la recherche en cours' or '~b~Rechercher une permission', rightLabel = ctx.permSearch or '🔎', onSelect = async(function()
            if ctx.permSearch then
                ctx.permSearch = nil
            else
                local term = Joqer.Input('Entrez votre recherche')
                if not term then return end
                ctx.permSearch = term
            end
            ctx.menus.rankPermissions.rebuild()
            Joqer.RefreshMenu()
        end) } }
        local search = ctx.permSearch and ctx.permSearch:lower()
        local shown = {}
        for _, permission in ipairs(GroupesConfig.Permissions) do
            local key = ('group.%d.%s'):format(ctx.id, permission.key)
            shown[key] = true
            addPermissionCheckbox(ctx, items, search, key, permission.label, rank.permissions[key] == true, rankId)
        end
        for _, permission in ipairs(globalPermissions(ctx)) do
            shown[permission.key] = true
            addPermissionCheckbox(ctx, items, search, permission.key, permission.label, rank.permissions[permission.key] == true, rankId)
        end
        local extra = {}
        for _, other in ipairs(ctx.data.ranks) do
            for key in pairs(other.permissions) do
                if not shown[key] then
                    shown[key] = true
                    extra[#extra + 1] = key
                end
            end
        end
        table.sort(extra)
        for _, key in ipairs(extra) do
            addPermissionCheckbox(ctx, items, search, key, key, rank.permissions[key] == true, rankId)
        end
        items[#items + 1] = { type = 'button', name = 'Ajouter une permission custom', rightLabel = ARROW, submenu = function() return allPermissionsMenu(ctx, rankId, true) end }
        items[#items + 1] = { type = 'button', name = 'Retirer une permission custom', rightLabel = ARROW, submenu = function() return allPermissionsMenu(ctx, rankId, false) end }
        items[#items + 1] = { type = 'button', name = 'Retirer les permissions du type', rightLabel = ARROW, submenu = function() return clearPermissionsMenu(ctx, rankId) end }
        return items
    end)
end

local function rankPayMenu(ctx, rankId)
    return newMenu(ctx, 'rankPay', 'Paye', function(_, menu)
        local rank = rankOf(ctx, rankId)
        if not rank then return { { type = 'button', name = 'Chargement...', locked = true } } end
        menu.subtitle = 'Paye - ' .. rank.name
        local timeIndex = 1
        for index, entry in ipairs(PAY_TIMES) do
            if entry[2] == rank.payTime then timeIndex = index end
        end
        local times = {}
        for index, entry in ipairs(PAY_TIMES) do times[index] = entry[1] end
        return {
            { type = 'subtitle', name = 'Paye régulière' },
            { type = 'button', name = 'Montant de la paye', rightLabel = '$' .. (rank.payAmount or 0), onSelect = async(function()
                local amount = tonumber(Joqer.Input('Entrez votre montant'))
                act(ctx, 'setRankSalary', rankId, amount and math.floor(amount))
            end) },
            { type = 'list', name = 'Temps de paye', options = times, index = timeIndex, onChange = async(function(_, index)
                act(ctx, 'setRankPayTime', rankId, PAY_TIMES[index][2])
            end) },
            { type = 'subtitle', name = 'Paye ponctuelle' },
            { type = 'button', name = 'Payer ponctuellement', rightLabel = ARROW, onSelect = async(function()
                local amount = tonumber(Joqer.Input('Entrez votre montant'))
                if not amount or amount <= 0 then return end
                act(ctx, 'payRank', rankId, math.floor(amount))
            end) }
        }
    end)
end

local function buildRanks(ctx)
    local items = {
        { type = 'button', name = 'Créer un grade', rightLabel = ARROW, onSelect = async(function()
            local name = Joqer.Input('Nom du grade')
            if not validName(name) then return Joqer.Notify('~r~Nom de grade invalide...') end
            emit(ctx, 'createRank', name)
        end) },
        { type = 'subtitle', name = 'Permission générales' },
        { type = 'button', name = 'Ajouter une permission à tous les grades', rightLabel = ARROW, submenu = function() return allPermissionsMenu(ctx, false, true) end },
        { type = 'button', name = 'Retirer une permission à tous les grades', rightLabel = ARROW, submenu = function() return allPermissionsMenu(ctx, false, false) end },
        { type = 'button', name = 'Retirer les permissions du type à tous les grades', rightLabel = ARROW, submenu = function() return clearPermissionsMenu(ctx, false) end },
        { type = 'subtitle', name = 'Grades' }
    }
    for _, rank in ipairs(sortedRanks(ctx)) do
        local rankId = rank.id
        local item = { type = 'list', name = rank.name, options = RANK_ACTIONS, index = ctx.rankIndex[rankId] or 1,
            description = ('Grade N°%d\n\nRang : %d'):format(rankId, rank.rank) }
        item.onChange = function(_, index) ctx.rankIndex[rankId] = index end
        item.onSelect = async(function()
            local index = item.index or 1
            if index == 3 then
                emit(ctx, 'moveRank', rankId, rank.rank + 1)
            elseif index == 4 then
                if rank.rank < 1 then return Joqer.Notify('~r~Impossible de diminuer plus le rang du grade') end
                emit(ctx, 'moveRank', rankId, rank.rank - 1)
            elseif index == 5 then
                local name = Joqer.Input('Nom du grade')
                if not validName(name) then return Joqer.Notify('~r~Nom de grade invalide...') end
                emit(ctx, 'renameRank', rankId, name)
            elseif index == 6 then
                emit(ctx, 'removeRank', rankId)
            end
        end)
        item.submenu = function()
            if item.index == 1 then return rankPermissionsMenu(ctx, rankId) end
            if item.index == 2 then return rankPayMenu(ctx, rankId) end
        end
        items[#items + 1] = item
    end
    return items
end

local function memberMenu(ctx, charId)
    return newMenu(ctx, 'member', 'Gestion groupe', function()
        local member = memberOf(ctx, charId)
        if not member then return { { type = 'button', name = 'Chargement...', locked = true } } end
        local rank = member.rankId and rankOf(ctx, member.rankId)
        return {
            { type = 'button', name = 'Status', rightLabel = statusOf(member) },
            { type = 'button', name = 'Nom', rightLabel = member.name },
            { type = 'button', name = 'Grade', rightLabel = rank and rank.name or '???' },
            { type = 'button', name = 'Payer ponctuellement', onSelect = async(function()
                local amount = tonumber(Joqer.Input('Montant'))
                if not amount or amount <= 0 then return end
                act(ctx, 'payMember', charId, math.floor(amount))
            end) },
            { type = 'button', name = 'Monter en grade', onSelect = async(function() emit(ctx, 'promote', charId) end) },
            { type = 'button', name = 'Desc en grade', onSelect = async(function() emit(ctx, 'demote', charId) end) },
            { type = 'button', name = 'Gestion Perso', rightLabel = ARROW, submenu = function() return Joqer.Admin.CharacterManageMenu(ctx.menus.member, charId) end },
            { type = 'button', name = 'Présence', description = 'Temps de service par jour', rightLabel = ARROW, submenu = function() return reportMenu(ctx, 'presence', 'Présence', charId) end },
            { type = 'button', name = 'Exclure', onSelect = async(function()
                if not confirm('Êtes vous sûr de vouloir expulser ce joueur du groupe ?') then return Joqer.Notify('~r~Expulsion annulée') end
                emit(ctx, 'kick', charId)
            end) }
        }
    end)
end

local function addMemberSection(ctx, items, title, members)
    local search = ctx.search and ctx.search:lower()
    local shown = {}
    for _, member in ipairs(members) do
        if not search or (member.name .. ' ' .. member.discord .. ' ' .. member.characterId):lower():find(search, 1, true) then
            shown[#shown + 1] = member
        end
    end
    if #members == 0 then return end
    items[#items + 1] = { type = 'subtitle', name = title }
    for _, member in ipairs(shown) do
        local charId = member.characterId
        items[#items + 1] = { type = 'button', name = statusOf(member) .. member.name, rightLabel = ARROW, submenu = function() return memberMenu(ctx, charId) end }
    end
end

local function buildMembers(ctx, menu)
    local data = ctx.data
    local items = {
        { type = 'subtitle', name = 'Invitations' },
        { type = 'button', name = 'Inviter la personne proche', rightLabel = ARROW, onSelect = async(function()
            emit(ctx, 'invite', closestPlayer())
        end) }
    }
    if #data.invites > 0 then
        for _, invite in ipairs(data.invites) do
            local charId = invite.characterId
            items[#items + 1] = { type = 'list', name = invite.name, options = { 'Annuler' }, index = 1, onSelect = async(function()
                emit(ctx, 'cancelInvite', charId)
            end) }
        end
    else
        items[#items + 1] = { type = 'button', name = 'Aucune invitation en cours...', locked = true }
    end
    items[#items + 1] = { type = 'subtitle', name = 'Staff' }
    if data.myCharId then
        if data.isMember then
            items[#items + 1] = { type = 'button', name = 'Quitter', description = 'Quitter le groupe', onSelect = async(function() emit(ctx, 'leave') end) }
        end
    else
        items[#items + 1] = { type = 'button', name = 'Rejoindre le groupe', rightLabel = ARROW, locked = true }
    end
    items[#items + 1] = { type = 'button', name = 'Forcer l\'ajout d\'un personnage', rightLabel = ARROW, onSelect = async(function()
        local charId = tonumber(Joqer.Input('Id du personnage'))
        if not charId or charId <= 0 then return Joqer.Notify('~r~Id invalide') end
        act(ctx, 'addPlayer', charId)
    end) }
    items[#items + 1] = { type = 'button', name = 'Forcer l\'ajout d\'un joueur par id', rightLabel = ARROW, onSelect = async(function()
        local target = tonumber(Joqer.Input('Id du joueur'))
        if not target or target <= 0 then return Joqer.Notify('~r~Id invalide') end
        act(ctx, 'forceAddMember', math.floor(target))
    end) }
    items[#items + 1] = { type = 'button', name = 'Forcer l\'ajout d\'un joueur par id discord', rightLabel = ARROW, onSelect = async(function()
        local discord = Joqer.Input('Id discord')
        if not discord then return Joqer.Notify('~r~Id invalide') end
        act(ctx, 'forceAddMember', discord)
    end) }
    items[#items + 1] = { type = 'button', name = 'Exclure tous les membres', rightLabel = ARROW, onSelect = async(function()
        if not confirm('Êtes-vous sûr de vouloir expulser tous les joueurs du groupe ?') then return Joqer.Notify('~r~Expulsions annulée') end
        act(ctx, 'kickAllMembers')
    end) }
    local onDuty = 0
    for _, member in ipairs(data.members) do
        if member.duty then onDuty = onDuty + 1 end
    end
    items[#items + 1] = { type = 'subtitle', name = ('Membres (%d) (%d en service)'):format(#data.members, onDuty) }
    items[#items + 1] = { type = 'button', name = 'Recherche', rightLabel = ctx.search or ARROW, onSelect = async(function()
        local term = Joqer.Input('Recherche')
        if not term then return Joqer.Notify('~r~Id invalide') end
        ctx.search = term ~= '' and term or nil
        menu.rebuild()
        Joqer.RefreshMenu()
    end) }
    local byRank, unknown = {}, {}
    for _, member in ipairs(data.members) do
        if member.rankId and rankOf(ctx, member.rankId) then
            byRank[member.rankId] = byRank[member.rankId] or {}
            table.insert(byRank[member.rankId], member)
        else
            unknown[#unknown + 1] = member
        end
    end
    local byName = function(a, b) return a.name < b.name end
    for _, rank in ipairs(sortedRanks(ctx)) do
        local members = byRank[rank.id] or {}
        table.sort(members, byName)
        addMemberSection(ctx, items, 'Grade: ' .. rank.name, members)
    end
    table.sort(unknown, byName)
    addMemberSection(ctx, items, 'Grade: Inconnu', unknown)
    return items
end

local function colorItem(ctx)
    local names, index = {}, 1
    for position, color in ipairs(COLORS) do
        names[position] = color[2]
        if color[1] == ctx.data.color then index = position end
    end
    return { type = 'list', name = 'Couleur zone de drogue', description = 'Couleur du territoire du groupe sur la carte. Entrée pour valider.', options = names, index = index, onSelect = async(function(item)
        act(ctx, 'setColor', COLORS[item.index or 1][1])
    end) }
end

local function buildManage(ctx)
    local data = ctx.data
    local items = {
        { type = 'subtitle', name = 'Informations' },
        { type = 'button', name = 'Id du groupe', rightLabel = tostring(data.groupId) },
        { type = 'button', name = 'Tag', rightLabel = data.tag or '', onSelect = async(function()
            local tag = Joqer.Input('Tag du groupe')
            if tag == '' then return Joqer.Notify('~r~Tag de groupe invalide...') end
            act(ctx, 'setTag', tag and tag:upper())
        end) },
        { type = 'button', name = 'Icône', description = 'Image affichée dans les annonces du groupe', rightLabel = data.icon and '✅' or 'Aucune', onSelect = async(function()
            local url = Joqer.Input('Adresse de l\'image en https (vide = retirer)')
            if url then act(ctx, 'setIcon', url) end
        end) },
        { type = 'button', name = 'Nom', description = 'Nom défini au groupe par son créateur', rightLabel = data.name, onSelect = async(function()
            local name = Joqer.Input('Nom du groupe')
            if not validName(name) then return Joqer.Notify('~r~Nom de groupe invalide...') end
            emit(ctx, 'rename', name)
        end) },
        { type = 'button', name = 'Création', description = 'Date de création originale du groupe', rightLabel = data.created },
        { type = 'button', name = 'Annonces cette semaine', description = 'Nombre d\'annonces diffusées par ce groupe cette semaine (réinitialisé chaque lundi).',
            rightLabel = ('%d / %d'):format(data.adsUsed, data.adsLimit), onSelect = async(function()
                local credit = tonumber(Joqer.Input('Annonces à créditer cette semaine (négatif pour en retirer)'))
                if not credit or credit == 0 then return end
                act(ctx, 'creditAds', math.floor(credit))
            end) },
        { type = 'button', name = 'Limite de pub / semaine', description = 'Vide : réglage du serveur', rightLabel = tostring(data.adsLimit), onSelect = async(function()
            local limit = Joqer.Input('Nombre d\'annonces par semaine (vide = réglage du serveur)')
            if limit then act(ctx, 'setAdsLimit', tonumber(limit)) end
        end) },
        { type = 'button', name = 'Recherche armes', description = 'Armes du coffre et des membres', rightLabel = ARROW, submenu = function() return reportMenu(ctx, 'weapons', 'Armes du groupe') end },
        { type = 'button', name = 'Stats activitées', rightLabel = ARROW, submenu = function() return reportMenu(ctx, 'stats', 'Stats activitées') end },
        { type = 'button', name = 'Présence', description = 'Temps de service du groupe par jour', rightLabel = ARROW, submenu = function() return reportMenu(ctx, 'presence', 'Présence') end },
        colorItem(ctx),
        { type = 'button', name = 'Comptes bancaires', rightLabel = ARROW, submenu = function() return Joqer.Admin.BankAccountsMenu(nil, { groupId = data.groupId }) end },
        { type = 'button', name = 'Voitures', description = 'Véhicules dont le groupe a les clés', rightLabel = ARROW, submenu = function() return reportMenu(ctx, 'vehicles', 'Voitures') end },
        { type = 'button', name = 'Annonces d\'entreprises', description = 'Modèles enregistrés par le groupe', rightLabel = ARROW, submenu = function() return adsMenu(ctx) end },
        { type = 'list', name = 'Type de groupe', options = TYPE_NAMES, index = data.groupType, description = 'Id : ' .. tostring(data.groupType), onChange = async(function(_, index)
            act(ctx, 'setType', index)
        end) },
        { type = 'button', name = 'Membres', description = 'Gestion des membres du groupe', rightLabel = ARROW, submenu = function()
            return ctx.menus.members or newMenu(ctx, 'members', 'Gestion groupe', buildMembers)
        end },
        { type = 'button', name = 'Grades', description = 'Gestion des grades du groupe', rightLabel = ARROW, submenu = function()
            return ctx.menus.ranks or newMenu(ctx, 'ranks', 'Gestion groupe', buildRanks)
        end },
        { type = 'button', name = 'Poser le coffre du groupe', description = 'Crée le point du coffre à votre position', onSelect = async(function()
            if confirm('Poser le coffre du groupe ici ?') then act(ctx, 'placeChest') end
        end) },
        { type = 'subtitle', name = 'Actions' },
        { type = 'button', name = 'Verrouiller tous les personnages du groupe', description = 'Les membres ne peuvent plus jouer ces personnages', onSelect = async(function()
            if confirm('Verrouiller tous les personnages de ce groupe ?') then act(ctx, 'lockAll', true) end
        end) },
        { type = 'button', name = 'Déverrouiller tous les personnages du groupe', onSelect = async(function() act(ctx, 'lockAll', false) end) },
        Joqer.Admin.WebhookItem('groupe-' .. data.groupId)
    }
    if data.isMember then
        items[#items + 1] = { type = 'button', name = 'Quitter', description = 'Quitter le groupe', onSelect = async(function()
            if not confirm('Êtes vous sûr de vouloir quitter le groupe ?') then return Joqer.Notify('~o~Action annulée') end
            TriggerServerEvent('joqer:groupes:leave', ctx.id)
            Joqer.CloseMenu()
        end) }
    end
    items[#items + 1] = { type = 'button', name = 'Supprimer', description = 'Détruire le groupe', rightLabel = '~r~X', onSelect = async(function()
        if not confirm('Êtes vous sûr de vouloir supprimer le groupe ?') then return Joqer.Notify('~o~Suppression annulée') end
        TriggerServerEvent('joqer:groupes:destroy', ctx.id)
        Joqer.CloseMenu()
    end) }
    return items
end

local function openGroup(parent, groupId)
    local data = Joqer.TriggerCallback('joqer:admin:groupes:get', groupId)
    if not data then return end
    local ctx = { id = groupId, data = data, menus = {}, rankIndex = {} }
    local menu = newMenu(ctx, 'manage', 'Gestion groupe', buildManage)
    menu.parent = parent
    Joqer.OpenMenu(menu)
end

Joqer.Admin.OpenGroup = openGroup

local function openList(parent, filter)
    local list = Joqer.TriggerCallback('joqer:admin:groupes:list', filter)
    if not list then return end
    local menu = { title = TITLE, subtitle = 'Liste des groupes', parent = parent, items = {} }
    for _, group in ipairs(list) do
        local label = ('(%d)'):format(group.groupId)
        if group.tag then label = label .. ' [' .. group.tag .. ']' end
        menu.items[#menu.items + 1] = { type = 'button', name = label .. ' ' .. group.name, rightLabel = ARROW, onSelect = async(function()
            openGroup(menu, group.groupId)
        end) }
    end
    Joqer.OpenMenu(menu)
end

local function createGroup(name, primary)
    if not validName(name) then return Joqer.Notify('~r~Nom de groupe invalide...') end
    Joqer.TriggerCallback('joqer:admin:groupes:action', 'create', 0, name, primary)
end

function Joqer.Admin.BuildGroupsMenu(parent)
    local menu = { title = TITLE, subtitle = '👪 Groupes', parent = parent }
    menu.items = {
        { type = 'button', name = 'Liste des groupes (Primaire)', rightLabel = ARROW, onSelect = async(function() openList(menu, { default = true }) end) },
        { type = 'button', name = 'Liste des groupes (Non primaire)', rightLabel = ARROW, onSelect = async(function() openList(menu, { default = false }) end) },
        { type = 'button', name = 'Recherche groupe par nom', description = 'Chercher un group à partir de son nom', rightLabel = '-', onSelect = async(function()
            local name = Joqer.Input('Entrez un nom')
            if name == nil then return end
            openList(menu, { name = name })
        end) },
        { type = 'button', name = 'Recherche groupe par id', description = 'Chercher un group à partir de son groupId', rightLabel = '-', onSelect = async(function()
            local groupId = tonumber(Joqer.Input('Entrez un id'))
            if groupId == nil then return end
            openList(menu, { groupId = groupId })
        end) },
        { type = 'list', name = 'Recherche par type', options = TYPE_KEYS, index = searchType, description = 'Id : ' .. searchType,
            onChange = function(item, index)
                searchType = index
                item.description = 'Id : ' .. index
            end,
            onSelect = async(function() openList(menu, { groupType = searchType }) end) },
        { type = 'subtitle', name = 'Actions' },
        { type = 'button', name = 'Créer un groupe (staff)', rightLabel = ARROW, onSelect = async(function()
            createGroup(Joqer.Input('Nom du groupe'), false)
        end) },
        { type = 'button', name = 'Créer un groupe primaire (staff)', rightLabel = ARROW, onSelect = async(function()
            createGroup(Joqer.Input('Nom du groupe'), true)
        end) }
    }
    return menu
end
