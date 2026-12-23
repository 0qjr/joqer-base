local Config = JoqerConfig.Groupes

local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS `joqer_groups` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `name` VARCHAR(64) NOT NULL,
        `tag` VARCHAR(16) NULL DEFAULT NULL,
        `owner_character_id` INT UNSIGNED NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_group_ranks` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `group_id` INT UNSIGNED NOT NULL,
        `name` VARCHAR(64) NOT NULL,
        `rank` INT NOT NULL DEFAULT 0,
        `permissions` LONGTEXT NULL DEFAULT NULL,
        PRIMARY KEY (`id`),
        KEY `group_id` (`group_id`),
        CONSTRAINT `fk_group_ranks_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_group_members` (
        `group_id` INT UNSIGNED NOT NULL,
        `character_id` INT UNSIGNED NOT NULL,
        `rank_id` INT UNSIGNED NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`group_id`, `character_id`),
        KEY `character_id` (`character_id`),
        CONSTRAINT `fk_group_members_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE,
        CONSTRAINT `fk_group_members_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_group_invites` (
        `group_id` INT UNSIGNED NOT NULL,
        `character_id` INT UNSIGNED NOT NULL,
        `invited_by` INT UNSIGNED NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`group_id`, `character_id`),
        CONSTRAINT `fk_group_invites_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE,
        CONSTRAINT `fk_group_invites_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[ALTER TABLE `joqer_groups` ADD COLUMN IF NOT EXISTS `type` INT NOT NULL DEFAULT 5, ADD COLUMN IF NOT EXISTS `money` INT NOT NULL DEFAULT 0,
        ADD COLUMN IF NOT EXISTS `ads_week` VARCHAR(8) NULL DEFAULT NULL, ADD COLUMN IF NOT EXISTS `ads_used` INT NOT NULL DEFAULT 0]],
    [[ALTER TABLE `joqer_group_ranks` ADD COLUMN IF NOT EXISTS `pay_amount` INT NULL DEFAULT NULL, ADD COLUMN IF NOT EXISTS `pay_time` INT NULL DEFAULT NULL]],
    [[ALTER TABLE `joqer_group_members` ADD COLUMN IF NOT EXISTS `duty` TINYINT(1) NOT NULL DEFAULT 0]],
    [[ALTER TABLE `joqer_groups` ADD COLUMN IF NOT EXISTS `is_default` TINYINT(1) NOT NULL DEFAULT 0, ADD COLUMN IF NOT EXISTS `icon_url` VARCHAR(255) NULL DEFAULT NULL,
        ADD COLUMN IF NOT EXISTS `ads_limit` INT NULL DEFAULT NULL, ADD COLUMN IF NOT EXISTS `color` INT NULL DEFAULT NULL]],
    [[INSERT IGNORE INTO `joqer_groups` (`id`, `name`, `tag`, `type`) VALUES
        (46, 'Benny''s Original Motor Works', 'BENNYS', 2),
        (48, 'Bahama Mamas', 'BAHAMAS', 2)]],
    [[INSERT IGNORE INTO `joqer_group_ranks` (`id`, `group_id`, `name`, `rank`, `pay_amount`, `pay_time`, `permissions`) VALUES
        (183, 46, 'Apprenti', 0, 150, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}'),
        (184, 46, 'Mecanicien', 1, 200, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}'),
        (185, 46, 'Chef d''atelier', 2, 250, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}'),
        (186, 46, 'Patron', 3, 300, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}'),
        (190, 48, 'Serveur', 0, 100, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}'),
        (191, 48, 'Barman', 1, 150, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}'),
        (192, 48, 'Manager', 2, 200, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}'),
        (193, 48, 'Patron', 3, 250, 900, '{"knowledge.duty":true,"knowledge.createbill":true,"knowledge.displayads":true}')]],
    'UPDATE `joqer_group_members` SET `duty` = 0 WHERE `duty` <> 0'
}

Joqer.Groupes = Joqer.Groupes or {}

local groups = {}
local creating = {}
local ready = false

local function trim(text)
    return (text:match('^%s*(.-)%s*$'))
end

local function fullName(character)
    return ('%s %s'):format(character.firstname, character.lastname)
end

local function permKey(groupId, suffix)
    return ('group.%d.%s'):format(groupId, suffix)
end

local function charIdOf(src)
    local character = Joqer.GetCharacter(src)
    return character and character.id
end

local function sourceOf(charId)
    local player = Joqer.GetPlayerByCharId(charId)
    return player and player.source
end

local function isAdmin(src)
    return Joqer.HasGroup(src, 'admin')
end

local function groupOf(value)
    local groupId = tonumber(value)
    return groupId and groups[groupId]
end

local function count(map)
    local total = 0
    for _ in pairs(map) do total = total + 1 end
    return total
end

local function ownerPermissions(groupId)
    local perms = {}
    for _, permission in ipairs(Config.Permissions) do
        perms[permKey(groupId, permission.key)] = true
    end
    return perms
end

local function knownPermission(g, perm)
    for _, permission in ipairs(Config.Permissions) do
        if perm == permKey(g.id, permission.key) then return true end
    end
    for _, permission in ipairs(Config.Metier(g.type)) do
        if perm == permission.key then return true end
    end
    return false
end

local function isPublicPower(perm)
    for _, permission in ipairs(Config.ServicePermissions) do
        if perm == permission.key then return true end
    end
    return false
end

local function topRank(g, rankId)
    local target = rankId and g.ranks[rankId]
    if not target then return false end
    local below = false
    for _, rank in pairs(g.ranks) do
        if rank.rank > target.rank then return false end
        if rank.rank < target.rank then below = true end
    end
    return below
end

local function myPermissions(g, charId)
    local perms = {}
    local member = g.members[charId]
    local rank = member and member.rankId and g.ranks[member.rankId]
    if rank then
        for perm, value in pairs(rank.permissions) do perms[perm] = value end
    end
    if g.ownerCharId == charId then
        for perm in pairs(ownerPermissions(g.id)) do perms[perm] = true end
    elseif member and topRank(g, member.rankId) then
        local destroy = permKey(g.id, 'manage.destroy')
        for perm in pairs(ownerPermissions(g.id)) do
            if perm ~= destroy then perms[perm] = true end
        end
    end
    return perms
end

local function can(src, g, suffix)
    if isAdmin(src) then return true end
    local charId = charIdOf(src)
    return charId ~= nil and myPermissions(g, charId)[permKey(g.id, suffix)] == true
end

local function outranksAll(src, g)
    local charId = charIdOf(src)
    return isAdmin(src) or (charId ~= nil and g.ownerCharId == charId)
end

local function levelOf(src, g)
    local charId = charIdOf(src)
    local member = charId and g.members[charId]
    local rank = member and member.rankId and g.ranks[member.rankId]
    return rank and rank.rank or -1
end

local function rankBelow(src, g, rankId)
    if outranksAll(src, g) then return true end
    local rank = g.ranks[rankId]
    return rank ~= nil and rank.rank < levelOf(src, g)
end

local function lowestRank(g)
    local lowest
    for rankId, rank in pairs(g.ranks) do
        if not lowest or rank.rank < g.ranks[lowest].rank or (rank.rank == g.ranks[lowest].rank and rankId < lowest) then
            lowest = rankId
        end
    end
    return lowest
end

local function snapshot(g, charId)
    return {
        groupId = g.id,
        name = g.name,
        tag = g.tag or false,
        groupType = g.type,
        adsUsedThisWeek = g.adsWeek == os.date('%Y-%W') and g.adsUsed or 0,
        adsLimit = g.adsLimit,
        created = os.date('%d/%m/%Y %H:%M', g.createdAt),
        myPermissions = myPermissions(g, charId),
        ranks = g.ranks,
        members = g.members,
        invites = g.invites
    }
end

local function refresh(g)
    for charId in pairs(g.members) do
        local src = sourceOf(charId)
        if src then
            TriggerClientEvent('joqer:groupes:sync', src, g.id, snapshot(g, charId))
        end
    end
    TriggerEvent('joqer:groupes:refreshed', g.id)
end

local function pushInvite(charId, g, visible)
    local src = sourceOf(charId)
    if src then
        TriggerClientEvent('joqer:groupes:invite', src, g.id, visible and { name = g.name, tag = g.tag or false } or nil)
    end
end

local function pushAll(src)
    local charId = charIdOf(src)
    if not charId then return end
    for _, g in pairs(groups) do
        if g.members[charId] then
            TriggerClientEvent('joqer:groupes:sync', src, g.id, snapshot(g, charId))
        end
        if g.invites[charId] then
            TriggerClientEvent('joqer:groupes:invite', src, g.id, { name = g.name, tag = g.tag or false })
        end
    end
end

local function addRank(g, name, level, perms)
    local rankId = MySQL.insert.await('INSERT INTO `joqer_group_ranks` (`group_id`, `name`, `rank`, `permissions`) VALUES (?, ?, ?, ?)',
        { g.id, name, level, json.encode(perms) })
    if not rankId then return nil end
    g.ranks[rankId] = { id = rankId, name = name, rank = level, permissions = perms }
    return rankId
end

local function saveRankPermissions(rank)
    MySQL.update.await('UPDATE `joqer_group_ranks` SET `permissions` = ? WHERE `id` = ?', { json.encode(rank.permissions), rank.id })
end

local function addMember(g, charId, rankId, name)
    MySQL.insert.await('INSERT INTO `joqer_group_members` (`group_id`, `character_id`, `rank_id`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `rank_id` = VALUES(`rank_id`)',
        { g.id, charId, rankId })
    g.members[charId] = { rankId = rankId, name = name, duty = g.members[charId] and g.members[charId].duty or false }
end

local function removeMember(g, charId)
    MySQL.query.await('DELETE FROM `joqer_group_members` WHERE `group_id` = ? AND `character_id` = ?', { g.id, charId })
    g.members[charId] = nil
    local src = sourceOf(charId)
    if src then
        TriggerClientEvent('joqer:groupes:sync', src, g.id, nil)
    end
end

local function removeInvite(g, charId)
    MySQL.query.await('DELETE FROM `joqer_group_invites` WHERE `group_id` = ? AND `character_id` = ?', { g.id, charId })
    g.invites[charId] = nil
    pushInvite(charId, g, false)
end

local function isFull(g)
    return count(g.members) >= Config.MaxMembers
end

local function cleanTag(tag)
    if type(tag) ~= 'string' then return nil end
    tag = tag:gsub('%s', '')
    if tag == '' or not utf8.len(tag) then return nil end
    local cut = utf8.offset(tag, 5)
    return (cut and tag:sub(1, cut - 1) or tag):upper()
end

local function on(name, event)
    RegisterNetEvent('joqer:groupes:' .. name, function(...)
        if not ready then return end
        event(source, ...)
    end)
end

on('create', function(src, name, tag)
    local character = Joqer.GetCharacter(src)
    if not character or type(name) ~= 'string' then return end
    name = trim(name)
    if #name < 2 or #name > 32 then
        return Joqer.Notify(src, '~r~Nom de groupe invalide (2 à 32 caractères).')
    end
    for _, g in pairs(groups) do
        if g.ownerCharId == character.id then
            return Joqer.Notify(src, '~r~Vous avez déjà créé un groupe.')
        end
    end
    if creating[src] then return end
    creating[src] = true
    tag = cleanTag(tag)
    local groupId = MySQL.insert.await('INSERT INTO `joqer_groups` (`name`, `tag`, `owner_character_id`) VALUES (?, ?, ?)', { name, tag, character.id })
    if not groupId then
        creating[src] = nil
        return Joqer.Notify(src, '~r~Impossible de créer le groupe, réessayez.')
    end
    local g = { id = groupId, name = name, tag = tag, ownerCharId = character.id, type = 5, money = 0, adsUsed = 0, createdAt = os.time(), ranks = {}, members = {}, invites = {} }
    groups[groupId] = g
    local founder = addRank(g, 'Fondateur', 10, ownerPermissions(groupId))
    addRank(g, 'Membre', Config.MaxRanks - 1, {})
    addMember(g, character.id, founder, fullName(character))
    creating[src] = nil
    refresh(g)
    Joqer.Notify(src, ('~g~Groupe %s créé : %d membres maximum, gérez grades et invitations depuis le menu Groupes.'):format(name, Config.MaxMembers))
    Joqer.Log('groupes', '%s : groupe #%d \'%s\' créé', src, groupId, name)
end)

on('invite', function(src, groupId, targetSrc)
    local g = groupOf(groupId)
    if not g then return end
    if not can(src, g, 'members.invite') then return Joqer.Notify(src, '~r~Permission refusée') end
    local target = tonumber(targetSrc)
    local character = target and Joqer.GetCharacter(target)
    if not character or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > Config.InviteCheckDistance then
        return Joqer.Notify(src, 'Cible introuvable ou sans personnage chargé')
    end
    if g.members[character.id] then
        return Joqer.Notify(src, 'Déjà membre du groupe')
    end
    if isFull(g) then
        return Joqer.Notify(src, ('~r~Le groupe est complet (%d membres maximum)'):format(Config.MaxMembers))
    end
    MySQL.insert.await('INSERT INTO `joqer_group_invites` (`group_id`, `character_id`, `invited_by`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `invited_by` = VALUES(`invited_by`)',
        { g.id, character.id, charIdOf(src) })
    g.invites[character.id] = fullName(character)
    pushInvite(character.id, g, true)
    refresh(g)
end)

on('cancelInvite', function(src, groupId, charId)
    local g = groupOf(groupId)
    charId = tonumber(charId)
    if not g or not charId or not g.invites[charId] then return end
    if not can(src, g, 'members.invite') then return Joqer.Notify(src, '~r~Permission refusée') end
    removeInvite(g, charId)
    refresh(g)
end)

on('acceptInvite', function(src, groupId)
    local g = groupOf(groupId)
    local character = Joqer.GetCharacter(src)
    if not g or not character or not g.invites[character.id] then return end
    if isFull(g) then
        return Joqer.Notify(src, ('~r~Le groupe %s est complet (%d membres maximum)'):format(g.name, Config.MaxMembers))
    end
    removeInvite(g, character.id)
    addMember(g, character.id, lowestRank(g), fullName(character))
    refresh(g)
    Joqer.Notify(src, ('Vous avez rejoint \'%s\''):format(g.name))
end)

on('declineInvite', function(src, groupId)
    local g = groupOf(groupId)
    local charId = charIdOf(src)
    if not g or not charId or not g.invites[charId] then return end
    removeInvite(g, charId)
    refresh(g)
end)

on('kick', function(src, groupId, charId)
    local g = groupOf(groupId)
    charId = tonumber(charId)
    if not g or not charId or not g.members[charId] then return end
    if not can(src, g, 'members.kick') then return Joqer.Notify(src, '~r~Permission refusée') end
    if charId == g.ownerCharId and not isAdmin(src) then
        return Joqer.Notify(src, 'Impossible d\'expulser le propriétaire du groupe')
    end
    local rankId = g.members[charId].rankId
    if rankId and not rankBelow(src, g, rankId) then
        return Joqer.Notify(src, 'Impossible d\'expulser un membre de grade égal ou supérieur')
    end
    removeMember(g, charId)
    refresh(g)
end)

on('leave', function(src, groupId)
    local g = groupOf(groupId)
    local charId = charIdOf(src)
    if not g or not charId or not g.members[charId] then
        return Joqer.Notify(src, '~r~Vous n\'êtes pas membre de ce groupe')
    end
    removeMember(g, charId)
    refresh(g)
    Joqer.Notify(src, ('Vous avez quitté \'%s\''):format(g.name))
end)

local function moveMember(src, groupId, charId, up)
    local g = groupOf(groupId)
    charId = tonumber(charId)
    local member = g and charId and g.members[charId]
    if not member then return end
    if not can(src, g, 'members.ranks') then
        return Joqer.Notify(src, '~r~Votre grade ne permet pas de gérer les grades des membres')
    end
    local limited = not outranksAll(src, g)
    if limited and charIdOf(src) == charId then
        return Joqer.Notify(src, '~r~Impossible de modifier votre propre grade')
    end
    if limited and member.rankId and not rankBelow(src, g, member.rankId) then
        return Joqer.Notify(src, '~r~Impossible de modifier le grade d\'un membre de grade égal ou supérieur')
    end
    local current = member.rankId and g.ranks[member.rankId] and g.ranks[member.rankId].rank or -1
    local best
    for rankId, rank in pairs(g.ranks) do
        if up and rank.rank > current and (not best or rank.rank < g.ranks[best].rank) then
            best = rankId
        elseif not up and rank.rank < current and (not best or rank.rank > g.ranks[best].rank) then
            best = rankId
        end
    end
    if not best then
        return Joqer.Notify(src, up and '~o~Ce membre a déjà le grade le plus haut' or '~o~Ce membre a déjà le grade le plus bas')
    end
    if limited and g.ranks[best].rank >= levelOf(src, g) then
        return Joqer.Notify(src, '~r~Impossible de donner un grade égal ou supérieur au vôtre')
    end
    MySQL.update.await('UPDATE `joqer_group_members` SET `rank_id` = ? WHERE `group_id` = ? AND `character_id` = ?', { best, g.id, charId })
    member.rankId = best
    refresh(g)
    local rankName = g.ranks[best].name
    local target = sourceOf(charId)
    if target and target ~= src then
        Joqer.Notify(target, ('~b~%s~s~ : vous passez au grade %s'):format(g.name, rankName))
    end
    Joqer.Notify(src, ('Grade %s attribué'):format(rankName))
end

on('promote', function(src, groupId, charId)
    moveMember(src, groupId, charId, true)
end)

on('demote', function(src, groupId, charId)
    moveMember(src, groupId, charId, false)
end)

local function validName(name)
    if type(name) ~= 'string' then return nil end
    name = trim(name)
    if #name < 2 or #name > 32 then return nil end
    return name
end

on('createRank', function(src, groupId, name)
    local g = groupOf(groupId)
    name = validName(name)
    if not g or not name or not can(src, g, 'ranks.create') then return end
    if count(g.ranks) >= Config.MaxRanks then
        return Joqer.Notify(src, ('~r~Ce groupe a déjà le nombre maximum de grades (%d)'):format(Config.MaxRanks))
    end
    local lowestId = lowestRank(g)
    local lowest = lowestId and g.ranks[lowestId]
    if lowest and lowest.rank <= 0 then
        for rankId, rank in pairs(g.ranks) do
            rank.rank = rank.rank + 1
            MySQL.update.await('UPDATE `joqer_group_ranks` SET `rank` = ? WHERE `id` = ?', { rank.rank, rankId })
        end
    end
    local level = lowest and lowest.rank - 1 or 0
    if not outranksAll(src, g) then
        level = math.min(level, levelOf(src, g) - 1)
        if level < 0 or (lowest and level == lowest.rank) then
            return Joqer.Notify(src, '~r~Aucun niveau disponible sous votre grade')
        end
    end
    if not addRank(g, name, level, {}) then return end
    refresh(g)
end)

on('renameRank', function(src, groupId, rankId, name)
    local g = groupOf(groupId)
    rankId = tonumber(rankId)
    name = validName(name)
    if not g or not rankId or not g.ranks[rankId] or not name then return end
    if not can(src, g, 'ranks.rename') or not rankBelow(src, g, rankId) then return end
    MySQL.update.await('UPDATE `joqer_group_ranks` SET `name` = ? WHERE `id` = ?', { name, rankId })
    g.ranks[rankId].name = name
    refresh(g)
end)

on('moveRank', function(src, groupId, rankId, level)
    local g = groupOf(groupId)
    rankId = tonumber(rankId)
    level = math.tointeger(tonumber(level))
    if not g or not rankId or not g.ranks[rankId] or not level or level < 0 then return end
    if not can(src, g, 'ranks.rename') or not rankBelow(src, g, rankId) then return end
    if not outranksAll(src, g) and level >= levelOf(src, g) then return end
    MySQL.update.await('UPDATE `joqer_group_ranks` SET `rank` = ? WHERE `id` = ?', { level, rankId })
    g.ranks[rankId].rank = level
    refresh(g)
end)

local function isBossRank(g, rankId)
    local target = g.ranks[rankId]
    for _, rank in pairs(g.ranks) do
        if rank.rank > target.rank then
            local owner = g.ownerCharId and g.members[g.ownerCharId]
            return owner ~= nil and owner.rankId == rankId
        end
    end
    return true
end

on('removeRank', function(src, groupId, rankId)
    local g = groupOf(groupId)
    rankId = tonumber(rankId)
    if not g or not rankId or not g.ranks[rankId] then return end
    if not can(src, g, 'ranks.delete') or not rankBelow(src, g, rankId) then return end
    if isBossRank(g, rankId) and not Joqer.HasGroup(src, 'owner') then
        return Joqer.Notify(src, '~r~Le grade patron ne peut pas être supprimé')
    end
    MySQL.update.await('UPDATE `joqer_group_members` SET `rank_id` = NULL WHERE `rank_id` = ?', { rankId })
    MySQL.query.await('DELETE FROM `joqer_group_ranks` WHERE `id` = ?', { rankId })
    g.ranks[rankId] = nil
    for _, member in pairs(g.members) do
        if member.rankId == rankId then member.rankId = nil end
    end
    refresh(g)
end)

on('setPermission', function(src, groupId, rankId, perm, value)
    local g = groupOf(groupId)
    rankId = tonumber(rankId)
    if not g or not rankId or not g.ranks[rankId] or type(perm) ~= 'string' or not knownPermission(g, perm) then return end
    if not can(src, g, 'ranks.permissions') or not rankBelow(src, g, rankId) then return end
    local trusted = isPublicPower(perm) and isAdmin(src) or not isPublicPower(perm) and outranksAll(src, g)
    if value and not trusted and not myPermissions(g, charIdOf(src))[perm] then
        return Joqer.Notify(src, '~r~Vous ne pouvez pas accorder une permission que vous n\'avez pas')
    end
    local rank = g.ranks[rankId]
    rank.permissions[perm] = value and true or nil
    saveRankPermissions(rank)
    refresh(g)
end)

on('rename', function(src, groupId, name)
    local g = groupOf(groupId)
    name = validName(name)
    if not g or not name then return end
    if not can(src, g, 'manage.rename') then return Joqer.Notify(src, '~r~Permission refusée') end
    if not isAdmin(src) then
        for id, other in pairs(groups) do
            if id ~= g.id and trim(other.name):upper() == name:upper() then
                return Joqer.Notify(src, 'Ce nom est réservé ou déjà pris par un autre groupe')
            end
        end
    end
    MySQL.update.await('UPDATE `joqer_groups` SET `name` = ? WHERE `id` = ?', { name, g.id })
    g.name = name
    refresh(g)
end)

on('destroy', function(src, groupId)
    local g = groupOf(groupId)
    if not g then return end
    if not can(src, g, 'manage.destroy') then return Joqer.Notify(src, '~r~Permission refusée') end
    MySQL.query.await('DELETE FROM `joqer_groups` WHERE `id` = ?', { g.id })
    groups[g.id] = nil
    for charId in pairs(g.members) do
        local target = sourceOf(charId)
        if target then
            TriggerClientEvent('joqer:groupes:sync', target, g.id, nil)
        end
    end
    for charId in pairs(g.invites) do
        pushInvite(charId, g, false)
    end
    Joqer.Notify(src, ('Groupe \'%s\' dissous'):format(g.name))
    Joqer.Log('groupes', '%s : groupe #%d \'%s\' dissous', src, g.id, g.name)
end)

AddEventHandler('joqer:core:characterLoaded', function(src)
    if ready then pushAll(src) end
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    creating[src] = nil
end)

Joqer.OnDatabaseReady(function()
    for _, statement in ipairs(SCHEMA) do
        MySQL.query.await(statement)
    end
    Joqer.Once('groupes-services', function()
        local police = { 'knowledge.duty', 'knowledge.createbill', 'knowledge.displayads', 'knowledge.police', 'knowledge.dispatch', 'knowledge.impound', 'knowledge.resetvehiclekeys', 'knowledge.pulloutvehicle', 'chest.access' }
        local medic = { 'knowledge.duty', 'knowledge.createbill', 'knowledge.displayads', 'knowledge.medic', 'knowledge.addata', 'knowledge.dispatch', 'knowledge.pulloutvehicle', 'chest.access' }
        local services = {
            { 'San Andreas State Police', 'SASP', police, { { 'Cadet', 200 }, { 'Officier', 250 }, { 'Sergent', 300 }, { 'Lieutenant', 350 }, { 'Capitaine', 400 } } },
            { 'San Andreas Medical Services', 'SAMS', medic, { { 'Stagiaire', 200 }, { 'Ambulancier', 250 }, { 'Médecin', 350 }, { 'Chef de service', 400 } } }
        }
        for _, service in ipairs(services) do
            if not MySQL.scalar.await('SELECT 1 FROM `joqer_groups` WHERE `tag` = ?', { service[2] }) then
                local id = MySQL.insert.await('INSERT INTO `joqer_groups` (`name`, `tag`, `type`) VALUES (?, ?, ?)', { service[1], service[2], Config.ServiceType })
                local perms = {}
                for _, key in ipairs(service[3]) do perms[key:find('^knowledge') and key or permKey(id, key)] = true end
                for level, rank in ipairs(service[4]) do
                    if level == #service[4] then
                        perms['knowledge.displayimportantads'] = true
                        perms[permKey(id, 'chest.manage')] = true
                    end
                    MySQL.insert.await('INSERT INTO `joqer_group_ranks` (`group_id`, `name`, `rank`, `pay_amount`, `pay_time`, `permissions`) VALUES (?, ?, ?, ?, 900, ?)', { id, rank[1], level - 1, rank[2], json.encode(perms) })
                end
            end
        end
    end)
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `name`, `tag`, `owner_character_id`, `type`, `money`, `ads_week`, `ads_used`, `icon_url`, `ads_limit`, `color`, UNIX_TIMESTAMP(`created_at`) AS `created` FROM `joqer_groups`') or {}) do
        groups[row.id] = {
            id = row.id,
            name = row.name,
            tag = row.tag,
            ownerCharId = row.owner_character_id,
            type = row.type,
            money = row.money,
            adsWeek = row.ads_week,
            adsUsed = row.ads_used,
            iconUrl = row.icon_url,
            adsLimit = row.ads_limit,
            color = row.color,
            createdAt = math.floor(tonumber(row.created) or os.time()),
            ranks = {},
            members = {},
            invites = {}
        }
    end
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `group_id`, `name`, `rank`, `pay_amount`, `pay_time`, `permissions` FROM `joqer_group_ranks`') or {}) do
        local g = groups[row.group_id]
        if g then
            local perms = row.permissions and json.decode(row.permissions) or {}
            g.ranks[row.id] = { id = row.id, name = row.name, rank = row.rank, permissions = type(perms) == 'table' and perms or {}, payAmount = row.pay_amount, payTime = row.pay_time }
        end
    end
    for _, row in ipairs(MySQL.query.await('SELECT m.`group_id`, m.`character_id`, m.`rank_id`, c.`firstname`, c.`lastname` FROM `joqer_group_members` m JOIN `joqer_characters` c ON c.`id` = m.`character_id`') or {}) do
        local g = groups[row.group_id]
        if g then
            g.members[row.character_id] = { rankId = row.rank_id, name = fullName(row), duty = false }
        end
    end
    for _, row in ipairs(MySQL.query.await('SELECT i.`group_id`, i.`character_id`, c.`firstname`, c.`lastname` FROM `joqer_group_invites` i JOIN `joqer_characters` c ON c.`id` = i.`character_id`') or {}) do
        local g = groups[row.group_id]
        if g then
            g.invites[row.character_id] = fullName(row)
        end
    end
    ready = true
    for src in pairs(Joqer.GetPlayers()) do
        pushAll(src)
    end
end)

function Joqer.Groupes.Get(groupId)
    return groupOf(groupId)
end

function Joqer.Groupes.All()
    return groups
end

function Joqer.Groupes.Permissions(groupId, charId)
    local g = groupOf(groupId)
    return g and charId and myPermissions(g, charId) or {}
end

Joqer.Groupes.Refresh = refresh
Joqer.Groupes.AddMember = addMember
Joqer.Groupes.RemoveMember = removeMember
