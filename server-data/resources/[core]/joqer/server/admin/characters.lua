local SEARCH_LIMIT = 30

local SCHEMA = [[CREATE TABLE IF NOT EXISTS `joqer_character_activity` (
    `character_id` INT UNSIGNED NOT NULL,
    `loaded_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`character_id`),
    CONSTRAINT `fk_character_activity_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

local ready = false

Joqer.OnDatabaseReady(function()
    MySQL.query.await(SCHEMA)
    ready = true
end)

local function allowed(src, group)
    return Joqer.HasGroup(src, group or 'admin') and Joqer.Admin.IsStaffMode(src)
end

local function cleanName(value)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('%c', ''):gsub('^%s+', ''):gsub('%s+$', '')
    local length = utf8.len(value)
    if not length or length < 2 or length > 32 then return nil end
    return value
end

local function parseDate(value)
    if type(value) ~= 'string' then return nil end
    local d, m, y = value:match('^%s*(%d%d)/(%d%d)/(%d%d%d%d)%s*$')
    if not y then y, m, d = value:match('^%s*(%d%d%d%d)%-(%d%d)%-(%d%d)%s*$') end
    if not y then return nil end
    return tonumber(y), tonumber(m), tonumber(d)
end

local function computedAge(birthdate, created)
    local y, m, d = parseDate(birthdate)
    if not y then return nil end
    local at = os.date('*t', created)
    if y > at.year or (y == at.year and (m > at.month or (m == at.month and d > at.day))) then return nil end
    local age = at.year - y
    if m > at.month or (m == at.month and d > at.day) then age = age - 1 end
    local now = os.date('*t')
    local months = (now.year - at.year) * 12 + (now.month - at.month)
    if at.day > now.day then months = months - 1 end
    return age + math.max(months, 0)
end

local function formatDate(ts)
    ts = tonumber(ts)
    return ts and os.date('%d/%m/%Y %H:%M', math.floor(ts)) or nil
end

local function record(charId)
    local row = MySQL.single.await([[SELECT c.`id`, c.`license`, c.`firstname`, c.`lastname`, c.`birthdate`, c.`sex`, c.`appearance`, c.`locked`, c.`playtime`, c.`meta`,
        UNIX_TIMESTAMP(c.`created_at`) AS `created`, UNIX_TIMESTAMP(a.`loaded_at`) AS `loaded`, u.`name` AS `creator`
        FROM `joqer_characters` c LEFT JOIN `joqer_users` u ON u.`license` = c.`license`
        LEFT JOIN `joqer_character_activity` a ON a.`character_id` = c.`id` WHERE c.`id` = ?]], { charId })
    if not row then return nil end
    local player = Joqer.GetPlayerByCharId(charId)
    local appearance = player and player.character and player.character.appearance
    if not appearance and row.appearance then
        local ok, decoded = pcall(json.decode, row.appearance)
        appearance = ok and decoded or nil
    end
    local model = type(appearance) == 'table' and appearance.model
    if not model then
        model = (row.sex == 'f' and 'mp_f_freemode_01' or 'mp_m_freemode_01') .. ' (sans apparence)'
    end
    local created = math.floor(tonumber(row.created) or os.time())
    local meta = player and player.character.meta
    if not meta then
        local ok, decoded = pcall(json.decode, row.meta or '{}')
        meta = ok and type(decoded) == 'table' and decoded or {}
    end
    local groups = {}
    for _, g in pairs(Joqer.Groupes.All()) do
        local member = g.members[charId]
        if member then groups[#groups + 1] = { id = g.id, name = g.name, rank = g.ranks[member.rankId] and g.ranks[member.rankId].name or '-' } end
    end
    table.sort(groups, function(a, b) return a.id < b.id end)
    return {
        locked = row.locked == 1 or row.locked == true,
        playtime = math.floor(tonumber(row.playtime) or 0),
        mortRp = Joqer.Sanctions.Summary(row.license).flags.mort_rp ~= nil,
        bigBag = meta.grandSac == true,
        injuries = player and Joqer.Medecins.Injuries(player.source) or {},
        groups = groups,
        characterId = row.id,
        firstname = row.firstname,
        lastname = row.lastname,
        creatorName = row.creator,
        birthdate = row.birthdate,
        createdLabel = formatDate(created),
        lastUseLabel = formatDate(row.loaded),
        age = computedAge(row.birthdate, created),
        man = row.sex ~= 'f',
        model = tostring(model),
        loadedBy = player and player.source or nil,
        loadedByName = player and player.name or nil
    }
end

Joqer.RegisterCallback('joqer:personnages:search', function(src, search)
    if not allowed(src) or not ready then return nil end
    local rows
    if type(search) == 'number' then
        rows = MySQL.query.await('SELECT `id`, `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { math.floor(search) })
    elseif type(search) == 'table' and type(search.creatorName) == 'string' and search.creatorName ~= '' then
        local like = '%' .. search.creatorName:sub(1, 32):gsub('[%%_\\]', '\\%0') .. '%'
        rows = MySQL.query.await('SELECT c.`id`, c.`firstname`, c.`lastname` FROM `joqer_characters` c JOIN `joqer_users` u ON u.`license` = c.`license` WHERE u.`name` LIKE ? ORDER BY c.`id` LIMIT ' .. SEARCH_LIMIT, { like })
    elseif type(search) == 'string' and search ~= '' then
        local like = '%' .. search:sub(1, 32):gsub('[%%_\\]', '\\%0') .. '%'
        rows = MySQL.query.await('SELECT `id`, `firstname`, `lastname` FROM `joqer_characters` WHERE CONCAT(`firstname`, \' \', `lastname`) LIKE ? ORDER BY `id` LIMIT ' .. SEARCH_LIMIT, { like })
    end
    local list = {}
    for _, row in ipairs(rows or {}) do
        list[#list + 1] = { characterId = row.id, firstname = row.firstname, lastname = row.lastname }
    end
    return { list = list, more = #list >= SEARCH_LIMIT }
end)

Joqer.RegisterCallback('joqer:personnages:stats', function(src)
    if not allowed(src) or not ready then return nil end
    local row = MySQL.single.await([[SELECT COUNT(*) AS `numberCharacters`,
        (SELECT COUNT(*) FROM `joqer_users`) AS `numberPlayers`,
        SUM(c.`sex` = 'f') AS `numberWoman`,
        SUM(c.`sex` <> 'f') AS `numberMan`,
        SUM(a.`loaded_at` >= NOW() - INTERVAL 1 DAY) AS `activeLastDay`,
        SUM(a.`loaded_at` >= NOW() - INTERVAL 7 DAY) AS `activeLastWeek`,
        SUM(a.`loaded_at` >= NOW() - INTERVAL 14 DAY) AS `weeksActive`,
        SUM(c.`created_at` >= NOW() - INTERVAL 7 DAY) AS `createdLastWeek`,
        SUM(c.`locked` = 1) AS `lockedCharacters`,
        SUM(c.`locked` = 0) AS `unlockedCharacters`,
        SUM(a.`loaded_at` >= NOW() - INTERVAL 14 DAY AND EXISTS (SELECT 1 FROM `joqer_group_members` m JOIN `joqer_groups` g ON g.`id` = m.`group_id` WHERE m.`character_id` = c.`id` AND g.`type` = 4)) AS `illegalPlayers`,
        SUM(a.`loaded_at` >= NOW() - INTERVAL 14 DAY AND EXISTS (SELECT 1 FROM `joqer_group_members` m JOIN `joqer_groups` g ON g.`id` = m.`group_id` WHERE m.`character_id` = c.`id` AND g.`type` = 2)) AS `legalPlayers`,
        SUM(a.`loaded_at` >= NOW() - INTERVAL 14 DAY AND EXISTS (SELECT 1 FROM `joqer_group_members` m JOIN `joqer_groups` g ON g.`id` = m.`group_id` WHERE m.`character_id` = c.`id` AND g.`type` = 3)) AS `publicPlayers`
        FROM `joqer_characters` c LEFT JOIN `joqer_character_activity` a ON a.`character_id` = c.`id`]])
    if not row then return nil end
    local stats = {}
    for key, value in pairs(row) do stats[key] = math.floor(tonumber(value) or 0) end
    return stats
end)

Joqer.RegisterCallback('joqer:personnages:record', function(src, charId)
    charId = tonumber(charId)
    if not charId or not allowed(src) or not ready then return nil end
    return record(math.floor(charId))
end)

local function patchLive(charId, field, value)
    local player = Joqer.GetPlayerByCharId(charId)
    if player and player.character then player.character[field] = value end
end

for event, column in pairs({ setLastname = 'lastname', setFirstname = 'firstname' }) do
    RegisterNetEvent('joqer:personnages:' .. event, function(charId, value)
        local src = source
        charId, value = tonumber(charId), cleanName(value)
        if not charId or not value or not allowed(src) then return end
        if MySQL.update.await(('UPDATE `joqer_characters` SET `%s` = ? WHERE `id` = ?'):format(column), { value, charId }) > 0 then
            patchLive(charId, column, value)
            Joqer.Log('admin', '%s : %s du personnage #%d -> %s', src, column, charId, value)
        end
    end)
end

RegisterNetEvent('joqer:personnages:setBirthdate', function(charId, value)
    local src = source
    charId = tonumber(charId)
    if not charId or not parseDate(value) or not allowed(src) then return end
    value = value:gsub('%s', '')
    if MySQL.update.await('UPDATE `joqer_characters` SET `birthdate` = ? WHERE `id` = ?', { value, charId }) > 0 then
        patchLive(charId, 'birthdate', value)
        Joqer.Log('admin', '%s : naissance du personnage #%d -> %s', src, charId, value)
    end
end)

RegisterNetEvent('joqer:personnages:setCreationDate', function(charId, value)
    local src = source
    charId = tonumber(charId)
    if not charId or type(value) ~= 'string' or value == '' or not allowed(src) then return end
    local y, m, d = parseDate(value)
    if not y then return Joqer.Notify(src, '~r~Date invalide (AAAA-MM-JJ ou JJ/MM/AAAA).') end
    local date = ('%04d-%02d-%02d 12:00:00'):format(y, m, d)
    if MySQL.update.await('UPDATE `joqer_characters` SET `created_at` = ? WHERE `id` = ?', { date, charId }) > 0 then
        Joqer.Log('admin', '%s : création du personnage #%d -> %s', src, charId, date)
    end
end)

RegisterNetEvent('joqer:personnages:kill', function(charId)
    local src = source
    charId = tonumber(charId)
    if not charId or not allowed(src) then return end
    local player = Joqer.GetPlayerByCharId(charId)
    if player then
        TriggerClientEvent('joqer:admin:setHealth', player.source, 0)
    elseif MySQL.update.await('UPDATE `joqer_characters` SET `is_dead` = 1 WHERE `id` = ?', { charId }) == 0 then
        return
    end
    Joqer.Log('admin', '%s : tue le personnage #%d', src, charId)
end)

RegisterNetEvent('joqer:personnages:addToGroup', function(groupId, charId)
    local src = source
    charId = tonumber(charId)
    local g = Joqer.Groupes.Get(tonumber(groupId))
    if not charId or not g or g.members[charId] or not allowed(src) then return end
    local row = MySQL.single.await('SELECT `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not row then return Joqer.Notify(src, 'personnage inconnu') end
    local lowest
    for rankId, rank in pairs(g.ranks) do
        if not lowest or rank.rank < g.ranks[lowest].rank or (rank.rank == g.ranks[lowest].rank and rankId < lowest) then lowest = rankId end
    end
    Joqer.Groupes.AddMember(g, charId, lowest, ('%s %s'):format(row.firstname, row.lastname))
    Joqer.Groupes.Refresh(g)
    Joqer.Log('admin', '%s : ajout forcé du personnage #%d au groupe #%d', src, charId, g.id)
end)

RegisterNetEvent('joqer:personnages:delete', function(charId)
    local src = source
    charId = tonumber(charId)
    if not charId or not allowed(src, 'owner') then
        return Joqer.Log('admin', '%s : suppression du personnage %s refusée', src, tostring(charId))
    end
    local row = MySQL.single.await('SELECT `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not row then return Joqer.Notify(src, '~r~Personnage introuvable ou déjà supprimé.', nil, 6000) end
    Joqer.Personnages.Delete(charId, src)
    Joqer.Notify(src, ('~b~Personnage #%d supprimé.'):format(charId), nil, 6000)
end)

local function action(event, group, fn)
    RegisterNetEvent('joqer:personnages:' .. event, function(...)
        local src = source
        if not allowed(src, group) then return end
        local message = fn(src, ...)
        if message then Joqer.Notify(src, message, nil, 6000) end
    end)
end

action('lock', nil, function(src, charId, locked)
    charId = math.tointeger(tonumber(charId))
    if not charId then return end
    Joqer.Personnages.SetLocked(charId, locked == true)
    Joqer.Log('admin', '%s : personnage #%d %s', src, charId, locked == true and 'verrouillé' or 'déverrouillé')
    TriggerClientEvent('joqer:joueur:charactersChanged', src)
    return locked == true and '~g~Personnage verrouillé.' or '~g~Personnage déverrouillé.'
end)

action('unload', nil, function(src, charId)
    local player = Joqer.GetPlayerByCharId(math.tointeger(tonumber(charId)) or 0)
    if not player then return '~r~Personnage déjà hors ligne.' end
    Joqer.Personnages.Unload(player.source)
    Joqer.Log('admin', '%s : décharge le personnage #%d', src, charId)
    return '~g~Personnage déchargé : le joueur est revenu au choix du personnage.'
end)

action('loadOnSelf', nil, function(src, charId)
    charId = math.tointeger(tonumber(charId))
    if not charId then return end
    local ok, reason = Joqer.Personnages.LoadOnSelf(src, charId)
    if not ok then return '~r~' .. (reason or 'Chargement impossible.') end
    Joqer.Log('admin', '%s : joue le personnage #%d', src, charId)
end)

action('slots', nil, function(src, license, delta)
    if type(license) ~= 'string' or (delta ~= 1 and delta ~= -1) then return end
    local row = MySQL.single.await('SELECT `char_slots` FROM `joqer_users` WHERE `license` = ?', { license })
    if not row then return end
    local slots = math.max(tonumber(row.char_slots) or 0, delta == 1 and Joqer.Personnages.Slots(license) or 0, JoqerConfig.Personnages.Emplacements)
    Joqer.Personnages.SetSlots(license, slots + delta)
    local now = Joqer.Personnages.Slots(license)
    Joqer.Log('admin', '%s : %d emplacement(s) de personnage pour %s', src, now, license)
    return ('~g~%d emplacement(s) de personnage.'):format(now)
end)

action('transfer', nil, function(src, license, charId)
    charId = math.tointeger(tonumber(charId))
    local to = charId and MySQL.scalar.await('SELECT `license` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if type(license) ~= 'string' or not to then return '~r~Personnage introuvable.' end
    local moved = Joqer.Personnages.Transfer(license, to)
    if moved > 0 then Joqer.Log('admin', '%s : %d personnage(s) transféré(s) de %s à %s', src, moved, license, to) end
    return moved > 0 and ('~g~%d personnage(s) transféré(s).'):format(moved) or '~r~Rien à transférer.'
end)

action('bigBag', nil, function(src, charId, enabled)
    charId = math.tointeger(tonumber(charId))
    if not charId then return end
    enabled = enabled == true or nil
    local player = Joqer.GetPlayerByCharId(charId)
    if player then
        player.character.meta.grandSac = enabled
        TriggerClientEvent('joqer:inventaire:bigBag', player.source, enabled)
    else
        local ok, meta = pcall(json.decode, MySQL.scalar.await('SELECT `meta` FROM `joqer_characters` WHERE `id` = ?', { charId }) or '{}')
        meta = ok and type(meta) == 'table' and meta or {}
        meta.grandSac = enabled
        MySQL.update.await('UPDATE `joqer_characters` SET `meta` = ? WHERE `id` = ?', { json.encode(meta), charId })
    end
    Joqer.Log('admin', '%s : grand inventaire %s pour le personnage #%d', src, enabled and 'activé' or 'désactivé', charId)
end)

local CARDS = { idcard = 'Carte d\'identité', card_driver_license = 'Permis de conduire' }
action('card', nil, function(src, charId, item)
    local row = CARDS[item] and MySQL.single.await('SELECT `id`, `firstname`, `lastname`, `birthdate`, `sex`, `meta` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not row then return end
    local ok, meta = pcall(json.decode, row.meta or '{}')
    local joueur = ok and type(meta) == 'table' and type(meta.joueur) == 'table' and meta.joueur or {}
    local added = Joqer.Inventaire.AddItem(src, item, 1, { characterId = row.id, firstname = row.firstname, lastname = row.lastname, dob = row.birthdate, sex = row.sex == 'f' and 2 or 1, url = joueur.mugshot, insertTime = os.time() * 1000 })
    if not added then return '~r~Votre sac est plein.' end
    Joqer.Log('admin', '%s : %s du personnage #%d obtenu', src, CARDS[item], row.id)
end)

local PLATFORMS = { twitch = true, youtube = true, tiktok = true }
RegisterNetEvent('joqer:personnages:setSocial', function(license, platform, value)
    local src = source
    if not Joqer.HasGroup(src, Joqer.CommandGroup('setsocial')) or not PLATFORMS[platform] or type(license) ~= 'string' or not MySQL.scalar.await('SELECT 1 FROM `joqer_users` WHERE `license` = ?', { license }) then return end
    local social = Joqer.KV.Get('social-' .. license, {})
    social[platform] = Joqer.CleanText(value, 60)
    Joqer.KV.Set('social-' .. license, social)
    Joqer.Log('admin', '%s : %s de %s -> %s', src, platform, license, social[platform] or 'effacé')
end)

AddEventHandler('joqer:core:characterLoaded', function(_, character)
    if not ready then return end
    MySQL.insert.await('INSERT INTO `joqer_character_activity` (`character_id`) VALUES (?) ON DUPLICATE KEY UPDATE `loaded_at` = CURRENT_TIMESTAMP', { character.id })
end)
