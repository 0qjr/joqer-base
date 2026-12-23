Joqer.Groupes = Joqer.Groupes or {}

local Config = JoqerConfig.Groupes
local ARROW = '→→→'
local RANK_ACTIONS = { 'Gestion permissions', '⬆️', '⬇️', 'Renommer', 'Supprimer' }

local groups = {}
local invites = {}
local live = {}
local listIndex = {}

local function isAdmin()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.admin
end

local function hasPermission(g, suffix)
    return isAdmin() or g.myPermissions[('group.%d.%s'):format(g.groupId, suffix)] == true
end

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function confirm(text)
    return Joqer.Prompt({ title = 'Groupe', description = text }) == 2
end

local function subtitle(name)
    return { type = 'subtitle', name = name }
end

local function loading()
    return { { type = 'button', name = 'Chargement...', locked = true } }
end

local function sorted(map, less)
    local list = {}
    for id, value in pairs(map) do
        list[#list + 1] = { id = id, value = value }
    end
    table.sort(list, less)
    return list
end

local function byId(a, b)
    return a.id < b.id
end

local function byName(a, b)
    local left = type(a.value) == 'table' and a.value.name or a.value
    local right = type(b.value) == 'table' and b.value.name or b.value
    return left < right
end

local function byRankDesc(a, b)
    return a.value.rank > b.value.rank
end

local function track(menu)
    menu.title = JoqerConfig.ServerName
    menu.items = menu.build()
    menu.onClose = function()
        if Joqer.IsMenuOpen() then
            live[menu] = nil
        else
            live = {}
        end
    end
    live[menu] = true
    return menu
end

local function refreshLive()
    if not next(live) then return end
    for menu in pairs(live) do
        menu.items = menu.build()
    end
    Joqer.RefreshMenu()
end

local function rememberIndex(key, item)
    item.index = listIndex[key] or 1
    item.onChange = function(_, index) listIndex[key] = index end
    return item
end

local function closestPlayer()
    local coords = GetEntityCoords(PlayerPedId())
    local best, bestDistance = nil, Config.InviteDistance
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

local function permissionsMenu(groupId, rankId)
    return track({
        subtitle = 'Gestion groupe',
        build = function()
            local g = groups[groupId]
            local rank = g and g.ranks[rankId]
            if not rank then return loading() end
            local items = {}
            local entries = {}
            for _, permission in ipairs(Config.Permissions) do
                entries[#entries + 1] = { perm = ('group.%d.%s'):format(groupId, permission.key), label = permission.label }
            end
            for _, permission in ipairs(Config.Metier(g.groupType)) do
                entries[#entries + 1] = { perm = permission.key, label = permission.label }
            end
            for _, entry in ipairs(entries) do
                local perm, permission = entry.perm, entry
                items[#items + 1] = {
                    type = 'checkbox',
                    name = permission.label,
                    description = 'Permission : ' .. perm,
                    checked = rank.permissions[perm] == true,
                    onChange = function(_, checked)
                        TriggerServerEvent('joqer:groupes:setPermission', groupId, rankId, perm, checked)
                    end
                }
            end
            return items
        end
    })
end

local function rankItem(groupId, rankId, rank)
    local key = ('rank_%d_%d'):format(groupId, rankId)
    return rememberIndex(key, {
        type = 'list',
        name = rank.name,
        description = ('Grade N°%d\n\nRang : %d'):format(rankId, rank.rank),
        options = RANK_ACTIONS,
        onSelect = async(function(item)
            local action = item.index or 1
            if action == 2 then
                TriggerServerEvent('joqer:groupes:moveRank', groupId, rankId, rank.rank + 1)
            elseif action == 3 then
                if rank.rank < 1 then
                    Joqer.Notify('~r~Impossible de diminuer plus le rang du grade')
                else
                    TriggerServerEvent('joqer:groupes:moveRank', groupId, rankId, rank.rank - 1)
                end
            elseif action == 4 then
                local name = Joqer.Input('Nom du grade')
                if not name or #name < 2 or #name > 32 then
                    return Joqer.Notify('~r~Nom de grade invalide...')
                end
                TriggerServerEvent('joqer:groupes:renameRank', groupId, rankId, name)
            elseif action == 5 then
                TriggerServerEvent('joqer:groupes:removeRank', groupId, rankId)
            end
        end),
        submenu = function()
            if (listIndex[key] or 1) == 1 then
                return permissionsMenu(groupId, rankId)
            end
        end
    })
end

local function ranksMenu(groupId)
    return track({
        subtitle = 'Gestion groupe',
        build = function()
            local g = groups[groupId]
            if not g then return loading() end
            local items = {
                { type = 'button', name = 'Créer un grade', rightLabel = ARROW, onSelect = async(function()
                    local name = Joqer.Input('Nom du grade')
                    if not name or #name < 2 or #name > 32 then
                        return Joqer.Notify('~r~Nom de grade invalide...')
                    end
                    TriggerServerEvent('joqer:groupes:createRank', groupId, name)
                end) },
                subtitle('Grades')
            }
            for _, entry in ipairs(sorted(g.ranks, byRankDesc)) do
                items[#items + 1] = rankItem(groupId, entry.id, entry.value)
            end
            return items
        end
    })
end

local function memberMenu(groupId, charId)
    return track({
        subtitle = 'Gestion groupe',
        build = function()
            local g = groups[groupId]
            local member = g and g.members[charId]
            if not member then return loading() end
            local rank = member.rankId and g.ranks[member.rankId]
            return {
                { type = 'button', name = 'Nom', rightLabel = member.name },
                { type = 'button', name = 'Grade', rightLabel = rank and rank.name or '???' },
                { type = 'button', name = 'Monter en grade', onSelect = function()
                    TriggerServerEvent('joqer:groupes:promote', groupId, charId)
                end },
                { type = 'button', name = 'Desc en grade', onSelect = function()
                    TriggerServerEvent('joqer:groupes:demote', groupId, charId)
                end },
                { type = 'button', name = 'Exclure', onSelect = async(function()
                    if confirm('Êtes vous sûr de vouloir expulser ce joueur du groupe ?') then
                        TriggerServerEvent('joqer:groupes:kick', groupId, charId)
                    else
                        Joqer.Notify('~r~Expulsion annulée')
                    end
                end) }
            }
        end
    })
end

local function addMemberButtons(items, groupId, list)
    for _, entry in ipairs(list) do
        items[#items + 1] = {
            type = 'button',
            name = entry.value.name,
            rightLabel = ARROW,
            submenu = function() return memberMenu(groupId, entry.id) end
        }
    end
end

local function membersMenu(groupId)
    return track({
        subtitle = 'Gestion groupe',
        build = function()
            local g = groups[groupId]
            if not g then return loading() end
            local items = {
                subtitle('Invitations'),
                { type = 'button', name = 'Inviter la personne proche', rightLabel = ARROW, onSelect = function()
                    TriggerServerEvent('joqer:groupes:invite', groupId, closestPlayer())
                end }
            }
            local pending = sorted(g.invites, byName)
            if #pending == 0 then
                items[#items + 1] = { type = 'button', name = 'Aucune invitation en cours...', locked = true }
            end
            for _, entry in ipairs(pending) do
                items[#items + 1] = {
                    type = 'list',
                    name = entry.value,
                    options = { 'Annuler' },
                    onSelect = function()
                        TriggerServerEvent('joqer:groupes:cancelInvite', groupId, entry.id)
                    end
                }
            end
            local byRank, unknown, total = {}, {}, 0
            for charId, member in pairs(g.members) do
                total = total + 1
                local bucket = member.rankId and g.ranks[member.rankId] and member.rankId
                if bucket then
                    byRank[bucket] = byRank[bucket] or {}
                    byRank[bucket][charId] = member
                else
                    unknown[charId] = member
                end
            end
            items[#items + 1] = subtitle(('Membres (%d)'):format(total))
            for _, entry in ipairs(sorted(g.ranks, byRankDesc)) do
                if byRank[entry.id] then
                    items[#items + 1] = subtitle('Grade: ' .. entry.value.name)
                    addMemberButtons(items, groupId, sorted(byRank[entry.id], byName))
                end
            end
            if next(unknown) then
                items[#items + 1] = subtitle('Grade: Inconnu')
                addMemberButtons(items, groupId, sorted(unknown, byName))
            end
            return items
        end
    })
end

local function groupMenu(groupId)
    return track({
        subtitle = 'Gestion groupe',
        build = function()
            local g = groups[groupId]
            if not g then return loading() end
            local items = {
                subtitle('Informations'),
                { type = 'button', name = 'Id du groupe', rightLabel = tostring(g.groupId) },
                { type = 'button', name = 'Tag', rightLabel = g.tag or '' },
                { type = 'button', name = 'Nom', description = 'Nom défini au groupe par son créateur', rightLabel = g.name,
                    locked = not hasPermission(g, 'manage.rename'), onSelect = async(function()
                        local name = Joqer.Input('Nom du groupe')
                        if not name or #name < 2 or #name > 32 then
                            return Joqer.Notify('~r~Nom de groupe invalide...')
                        end
                        TriggerServerEvent('joqer:groupes:rename', groupId, name)
                    end) },
                { type = 'button', name = 'Création', description = 'Date de création originale du groupe', rightLabel = g.created },
                { type = 'button', name = 'Membres', description = 'Gestion des membres du groupe', rightLabel = ARROW,
                    submenu = function() return membersMenu(groupId) end },
                { type = 'button', name = 'Grades', description = 'Gestion des grades du groupe', rightLabel = ARROW,
                    submenu = function() return ranksMenu(groupId) end }
            }
            local character = Joqer.PlayerData.character
            if character and g.members[character.id] then
                items[#items + 1] = { type = 'button', name = 'Quitter', description = 'Quitter le groupe', onSelect = async(function()
                    if confirm('Êtes vous sûr de vouloir quitter le groupe ?') then
                        TriggerServerEvent('joqer:groupes:leave', groupId)
                        Joqer.CloseMenu()
                    else
                        Joqer.Notify('~o~Action annulée')
                    end
                end) }
            end
            items[#items + 1] = { type = 'button', name = 'Supprimer', description = 'Détruire le groupe', rightLabel = '~r~X',
                locked = not hasPermission(g, 'manage.destroy'), onSelect = async(function()
                    if confirm('Êtes vous sûr de vouloir supprimer le groupe ?') then
                        TriggerServerEvent('joqer:groupes:destroy', groupId)
                        Joqer.CloseMenu()
                    else
                        Joqer.Notify('~o~Suppression annulée')
                    end
                end) }
            return items
        end
    })
end

local function createGroup()
    local name = Joqer.Input('Nom du groupe')
    if not name or #name < 2 or #name > 32 then
        return Joqer.Notify('~r~Nom de groupe invalide...')
    end
    local tag = Joqer.Input('Sigle (4 lettres, facultatif)')
    TriggerServerEvent('joqer:groupes:create', name, tag)
end

function Joqer.Groupes.BuildMenu()
    return track({
        subtitle = '👪 Groupes',
        build = function()
            local items = {}
            local pending = sorted(invites, byId)
            if #pending > 0 then
                items[#items + 1] = subtitle('Invitations')
                for _, entry in ipairs(pending) do
                    items[#items + 1] = rememberIndex('invite_' .. entry.id, {
                        type = 'list',
                        name = entry.value.name,
                        options = { 'Accepter', 'Refuser' },
                        onSelect = function(item)
                            local event = (item.index or 1) == 1 and 'acceptInvite' or 'declineInvite'
                            TriggerServerEvent('joqer:groupes:' .. event, entry.id)
                        end
                    })
                end
                items[#items + 1] = subtitle('👪 Groupes')
            end
            local mine = sorted(groups, byId)
            for _, entry in ipairs(mine) do
                items[#items + 1] = {
                    type = 'button',
                    name = entry.value.name,
                    description = 'Id du groupe: ' .. entry.id,
                    rightLabel = ARROW,
                    submenu = function() return groupMenu(entry.id) end
                }
            end
            if #pending == 0 and #mine == 0 then
                items[#items + 1] = { type = 'button', name = 'Aucun groupe', locked = true }
            end
            items[#items + 1] = subtitle('Actions')
            items[#items + 1] = {
                type = 'button',
                name = 'Créer mon groupe',
                description = ('Groupe illégal indépendant : %d membres maximum.'):format(Config.MaxMembers),
                rightLabel = ARROW,
                onSelect = async(createGroup)
            }
            return items
        end
    })
end

RegisterNetEvent('joqer:groupes:sync', function(groupId, data)
    groups[groupId] = data or nil
    refreshLive()
end)

RegisterNetEvent('joqer:groupes:invite', function(groupId, data)
    invites[groupId] = data or nil
    refreshLive()
end)

function Joqer.Groupes.GetAll()
    return groups
end
