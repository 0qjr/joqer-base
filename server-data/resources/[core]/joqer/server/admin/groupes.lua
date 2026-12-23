local PAY_TIMES = { [900] = true, [86400] = true, [604800] = true }
local MAX_PAYMENT = 1000000
local LIST_LIMIT = 200
local TYPE_COUNT = 8
local TEMP_TYPE = 5

local function staff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

local function fullName(character)
    return ('%s %s'):format(character.firstname, character.lastname)
end

local function discordOf(id)
    local identifier = GetPlayerIdentifierByType(tostring(id), 'discord')
    return identifier and identifier:gsub('^discord:', '') or ''
end

local function characterName(charId)
    local player = Joqer.GetPlayerByCharId(charId)
    if player and player.character then return fullName(player.character) end
    local row = MySQL.single.await('SELECT `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { charId })
    return row and fullName(row)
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

local function addMember(g, charId)
    local name = characterName(charId)
    if not name then return false end
    Joqer.Groupes.AddMember(g, charId, lowestRank(g), name)
    Joqer.Groupes.Refresh(g)
    return true
end

local function pay(src, g, charId, amount)
    if not Joqer.Banque.PayCharacter(charId, amount, g.name, 'paie ponctuelle') then return end
    local player = Joqer.GetPlayerByCharId(charId)
    if player and player.character then
        Joqer.Notify(player.source, ('\'%s\' vous a versé %d$'):format(g.name, amount))
    end
    Joqer.Log('admin', '%s : paye %d$ au personnage #%d via le groupe #%d', src, amount, charId, g.id)
end

local function validAmount(value)
    local amount = math.tointeger(tonumber(value))
    if not amount or amount <= 0 or amount > MAX_PAYMENT then return nil end
    return amount
end

local function saveRankPermissions(g, rankId)
    MySQL.update.await('UPDATE `joqer_group_ranks` SET `permissions` = ? WHERE `id` = ?', { json.encode(g.ranks[rankId].permissions), rankId })
end

local ACTIONS = {}

function ACTIONS.create(src, _, name, primary)
    local character = Joqer.GetCharacter(src)
    if not character or type(name) ~= 'string' or #name < 2 or #name > 32 then return end
    local groupId = MySQL.insert.await('INSERT INTO `joqer_groups` (`name`, `type`, `owner_character_id`, `is_default`) VALUES (?, ?, ?, ?)',
        { name, TEMP_TYPE, character.id, primary == true and 1 or 0 })
    if not groupId then return end
    local g = { id = groupId, name = name, ownerCharId = character.id, type = TEMP_TYPE, money = 0, adsUsed = 0, createdAt = os.time(), ranks = {}, members = {}, invites = {} }
    Joqer.Groupes.All()[groupId] = g
    local ownerPerms = {}
    for _, permission in ipairs(JoqerConfig.Groupes.Permissions) do
        ownerPerms[('group.%d.%s'):format(groupId, permission.key)] = true
    end
    local ranks = { { 'Fondateur', 10, ownerPerms }, { 'Membre', 0, { ['knowledge.duty'] = true } } }
    for _, rank in ipairs(ranks) do
        local rankId = MySQL.insert.await('INSERT INTO `joqer_group_ranks` (`group_id`, `name`, `rank`, `permissions`) VALUES (?, ?, ?, ?)',
            { groupId, rank[1], rank[2], json.encode(rank[3]) })
        if rankId then g.ranks[rankId] = { id = rankId, name = rank[1], rank = rank[2], permissions = rank[3] } end
        rank.id = rankId
    end
    Joqer.Groupes.AddMember(g, character.id, ranks[1].id, fullName(character))
    Joqer.Groupes.Refresh(g)
    Joqer.Notify(src, ('groupe \'%s\' créé'):format(name))
    Joqer.Log('admin', '%s : groupe #%d \'%s\' créé (primaire=%s)', src, groupId, name, tostring(primary == true))
end

function ACTIONS.setTag(src, g, tag)
    if tag ~= nil and (type(tag) ~= 'string' or tag == '' or (utf8.len(tag) or 5) > 4) then return end
    tag = tag and tag:upper()
    MySQL.update.await('UPDATE `joqer_groups` SET `tag` = ? WHERE `id` = ?', { tag, g.id })
    g.tag = tag
    Joqer.Groupes.Refresh(g)
    Joqer.Log('admin', '%s : groupe #%d, tag -> %s', src, g.id, tostring(tag))
end

function ACTIONS.setType(src, g, groupType)
    groupType = math.tointeger(tonumber(groupType))
    if not groupType or groupType < 1 or groupType > TYPE_COUNT then return end
    MySQL.update.await('UPDATE `joqer_groups` SET `type` = ? WHERE `id` = ?', { groupType, g.id })
    g.type = groupType
    Joqer.Groupes.Refresh(g)
    Joqer.Log('admin', '%s : groupe #%d, type -> %d', src, g.id, groupType)
end

function ACTIONS.creditAds(src, g, credit)
    credit = math.tointeger(tonumber(credit))
    if not credit or credit == 0 then return end
    local week = os.date('%Y-%W')
    local used = math.max(0, (g.adsWeek == week and g.adsUsed or 0) - credit)
    MySQL.update.await('UPDATE `joqer_groups` SET `ads_week` = ?, `ads_used` = ? WHERE `id` = ?', { week, used, g.id })
    g.adsWeek, g.adsUsed = week, used
    Joqer.Groupes.Refresh(g)
    Joqer.Notify(src, ('groupe #%d : %d annonce(s) utilisée(s) cette semaine'):format(g.id, used))
    Joqer.Log('admin', '%s : crédit de %d annonce(s) au groupe #%d', src, credit, g.id)
end

function ACTIONS.addPlayer(src, g, charId)
    charId = math.tointeger(tonumber(charId))
    if not charId or g.members[charId] then return end
    if not addMember(g, charId) then return Joqer.Notify(src, 'personnage inconnu') end
    Joqer.Log('admin', '%s : ajout forcé du personnage #%d au groupe #%d', src, charId, g.id)
end

function ACTIONS.forceAddMember(src, g, target)
    local charId
    if type(target) == 'number' then
        local character = Joqer.GetCharacter(target)
        charId = character and character.id
    elseif type(target) == 'string' then
        for id, player in pairs(Joqer.GetPlayers()) do
            if player.character and (discordOf(id) == target or player.license == target) then
                charId = player.character.id
                break
            end
        end
    end
    if not charId or g.members[charId] then
        return Joqer.Notify(src, 'cible introuvable, sans personnage, ou déjà membre')
    end
    addMember(g, charId)
    Joqer.Log('admin', '%s : ajout forcé du personnage #%d au groupe #%d', src, charId, g.id)
end

function ACTIONS.kickAllMembers(src, g)
    for charId in pairs(g.members) do
        Joqer.Groupes.RemoveMember(g, charId)
    end
    Joqer.Groupes.Refresh(g)
    Joqer.Log('admin', '%s : a expulsé tous les membres du groupe #%d', src, g.id)
end

function ACTIONS.payMember(src, g, charId, amount)
    charId = math.tointeger(tonumber(charId))
    amount = validAmount(amount)
    if not charId or not g.members[charId] or not amount then return end
    pay(src, g, charId, amount)
    local player = Joqer.GetPlayerByCharId(charId)
    if not player or player.source ~= src then
        Joqer.Notify(src, ('Prime de %d$ versée'):format(amount))
    end
end

function ACTIONS.payRank(src, g, rankId, amount)
    rankId = math.tointeger(tonumber(rankId))
    if not rankId or not g.ranks[rankId] then return end
    amount = validAmount(amount)
    if not amount then return Joqer.Notify(src, '~r~Montant invalide') end
    local paid = {}
    for charId, member in pairs(g.members) do
        if member.rankId == rankId then paid[#paid + 1] = charId end
    end
    if #paid == 0 then return Joqer.Notify(src, '~r~Aucun membre dans ce grade') end
    for _, charId in ipairs(paid) do
        pay(src, g, charId, amount)
    end
    Joqer.Notify(src, ('%d personne(s) payée(s), %d$ au total'):format(#paid, amount * #paid))
end

function ACTIONS.setRankSalary(_, g, rankId, amount)
    rankId = math.tointeger(tonumber(rankId))
    if not rankId or not g.ranks[rankId] then return end
    amount = math.tointeger(tonumber(amount))
    if amount and amount <= 0 then amount = nil end
    MySQL.update.await('UPDATE `joqer_group_ranks` SET `pay_amount` = ? WHERE `id` = ?', { amount, rankId })
    g.ranks[rankId].payAmount = amount
    Joqer.Groupes.Refresh(g)
end

function ACTIONS.setRankPayTime(_, g, rankId, payTime)
    rankId = math.tointeger(tonumber(rankId))
    if not rankId or not g.ranks[rankId] then return end
    payTime = math.tointeger(tonumber(payTime))
    if not PAY_TIMES[payTime] then payTime = nil end
    MySQL.update.await('UPDATE `joqer_group_ranks` SET `pay_time` = ? WHERE `id` = ?', { payTime, rankId })
    g.ranks[rankId].payTime = payTime
    Joqer.Groupes.Refresh(g)
end

function ACTIONS.setRankPermission(_, g, rankId, perm, value)
    if type(perm) ~= 'string' or perm == '' or #perm > 64 then return end
    local targetGroup = perm:match('^group%.(%d+)%.')
    if targetGroup and tonumber(targetGroup) ~= g.id then return end
    local targets = {}
    if rankId == false then
        for id in pairs(g.ranks) do targets[#targets + 1] = id end
    else
        rankId = math.tointeger(tonumber(rankId))
        if not rankId or not g.ranks[rankId] then return end
        targets[1] = rankId
    end
    for _, id in ipairs(targets) do
        g.ranks[id].permissions[perm] = value and true or nil
        saveRankPermissions(g, id)
    end
    Joqer.Groupes.Refresh(g)
end

function ACTIONS.setIcon(src, g, url)
    url = type(url) == 'string' and url ~= '' and url or nil
    if url and (#url > 255 or not url:match('^https://[%w%-%.]+/[%w%-%._~:/%?@!%$&\'%(%)%*%+,;=%%]+$')) then return Joqer.Notify(src, '~r~Il faut une adresse d\'image en https.') end
    MySQL.update.await('UPDATE `joqer_groups` SET `icon_url` = ? WHERE `id` = ?', { url, g.id })
    g.iconUrl = url
    Joqer.Log('admin', '%s : groupe #%d, icône %s', src, g.id, url and 'changée' or 'retirée')
end

function ACTIONS.setAdsLimit(src, g, limit)
    limit = math.tointeger(tonumber(limit))
    if limit and (limit < 0 or limit > 1000) then return end
    MySQL.update.await('UPDATE `joqer_groups` SET `ads_limit` = ? WHERE `id` = ?', { limit, g.id })
    g.adsLimit = limit
    Joqer.Groupes.Refresh(g)
    Joqer.Log('admin', '%s : groupe #%d, annonces par semaine -> %s', src, g.id, tostring(limit or 'réglage du serveur'))
end

function ACTIONS.setColor(src, g, color)
    color = math.tointeger(tonumber(color))
    if not color or color < 0 or color > 85 then return end
    MySQL.update.await('UPDATE `joqer_groups` SET `color` = ? WHERE `id` = ?', { color, g.id })
    g.color = color
    TriggerEvent('joqer:groupes:colorChanged', g.id, color)
    Joqer.Log('admin', '%s : groupe #%d, couleur de zone -> %d', src, g.id, color)
end

function ACTIONS.clearPermissions(src, g, rankId, family)
    if type(family) ~= 'string' or not family:match('^%l+$') then return end
    local removed = 0
    for id, rank in pairs(g.ranks) do
        if not rankId or id == rankId then
            for key in pairs(rank.permissions) do
                local bare = key:gsub('^group%.%d+%.', '')
                if (family == 'group' and bare ~= key) or bare:sub(1, #family + 1) == family .. '.' then
                    rank.permissions[key] = nil
                    removed = removed + 1
                end
            end
            saveRankPermissions(g, id)
        end
    end
    Joqer.Groupes.Refresh(g)
    Joqer.Notify(src, ('%d permission(s) retirée(s).'):format(removed))
    Joqer.Log('admin', '%s : groupe #%d, permissions %s.* retirées (%d)', src, g.id, family, removed)
end

function ACTIONS.placeChest(src, g)
    local coords = GetEntityCoords(GetPlayerPed(src))
    Joqer.Markers.CreateAt({ x = coords.x, y = coords.y, z = coords.z, w = 0.0, routing = GetPlayerRoutingBucket(src) }, 'Coffre ' .. g.name, 'group_chest', { groupId = g.id }, { (g.tag or g.name):upper() })
    Joqer.Notify(src, ('~g~Coffre de %s posé.'):format(g.name))
    Joqer.Log('admin', '%s : coffre du groupe #%d posé', src, g.id)
end

function ACTIONS.lockAll(src, g, locked)
    local mine, count = Joqer.GetCharacter(src), 0
    for charId in pairs(g.members) do
        if not (locked and mine and mine.id == charId) then
            Joqer.Personnages.SetLocked(charId, locked == true)
            count = count + 1
        end
    end
    Joqer.Notify(src, ('%d personnage(s) %s.'):format(count, locked and 'verrouillé(s)' or 'déverrouillé(s)'))
    Joqer.Log('admin', '%s : groupe #%d, %d personnage(s) %s', src, g.id, count, locked and 'verrouillés' or 'déverrouillés')
end

local function hours(minutes)
    minutes = math.floor(tonumber(minutes) or 0)
    return ('%dh%02d'):format(minutes // 60, minutes % 60)
end

local REPORTS = {}

function REPORTS.presence(g, charId)
    local out = {}
    for _, row in ipairs(Joqer.Groupes.Presence(g.id, math.tointeger(tonumber(charId)))) do out[#out + 1] = { name = row.jour, value = hours(row.minutes) } end
    return out
end

function REPORTS.stats(g)
    local online, duty, members = 0, 0, 0
    for charId, member in pairs(g.members) do
        members = members + 1
        if Joqer.GetPlayerByCharId(charId) then online = online + 1 end
        if member.duty then duty = duty + 1 end
    end
    local since = os.time() - 7 * 86400
    local bills = MySQL.single.await('SELECT COUNT(*) AS `total`, COALESCE(SUM(`paid`), 0) AS `paid`, COALESCE(SUM(IF(`paid` = 1, `amount`, 0)), 0) AS `amount` FROM `joqer_bills` WHERE `from_group_id` = ? AND `created_epoch` >= ?', { g.id, since }) or {}
    local minutes = MySQL.scalar.await('SELECT COALESCE(SUM(`minutes`), 0) FROM `joqer_group_presence` WHERE `group_id` = ? AND `day` >= DATE_SUB(CURDATE(), INTERVAL 7 DAY)', { g.id })
    local balance = 0
    for _, account in ipairs(Joqer.Banque.GroupAccounts(g.id)) do balance = balance + (tonumber(account.balance) or 0) end
    return {
        { name = 'Membres', value = tostring(members) }, { name = 'En ligne', value = tostring(online) }, { name = 'En service', value = tostring(duty) },
        { name = 'Heures de service (7 jours)', value = hours(minutes) }, { name = 'Factures envoyées (7 jours)', value = tostring(bills.total or 0) },
        { name = 'Factures payées (7 jours)', value = ('%d (%d$)'):format(tonumber(bills.paid) or 0, tonumber(bills.amount) or 0) }, { name = 'Argent sur les comptes', value = ('%d$'):format(balance) }
    }
end

function REPORTS.weapons(g)
    local out = {}
    local function collect(where, items)
        for _, entry in ipairs(items or {}) do
            if type(entry.name) == 'string' and entry.name:find('^weapon_') then
                local def = Joqer.Inventaire.Define(entry.name)
                local serial = type(entry.vars) == 'table' and entry.vars.serie
                out[#out + 1] = { name = ('%s - %s'):format(where, def and def.label or entry.name), value = serial and tostring(serial) or ('x%d'):format(tonumber(entry.count) or 1) }
            end
        end
    end
    local stash = Joqer.Coffres.Get('group-' .. g.id)
    collect('Coffre', stash and stash.items)
    for charId, member in pairs(g.members) do
        local player = Joqer.GetPlayerByCharId(charId)
        if player and player.character then
            collect(member.name, Joqer.Inventaire.Get(player.source))
        else
            local ok, items = pcall(json.decode, MySQL.scalar.await('SELECT `inventory` FROM `joqer_characters` WHERE `id` = ?', { charId }) or '[]')
            collect(member.name, ok and type(items) == 'table' and items or nil)
        end
    end
    return out
end

function REPORTS.vehicles(g)
    local out = {}
    for _, key in ipairs(MySQL.query.await('SELECT `plate` FROM `joqer_vehicle_keys` WHERE `group_id` = ?', { g.id }) or {}) do
        local row = MySQL.single.await('SELECT `id`, `plate`, `model` FROM `joqer_vehicles` WHERE `plate` = ?', { key.plate })
        if row then out[#out + 1] = { name = ('%s (%s)'):format(row.model:upper(), row.plate), value = '→→→', vehicleId = row.id } end
    end
    return out
end

Joqer.RegisterCallback('joqer:admin:groupes:report', function(src, groupId, kind, extra)
    local report = type(kind) == 'string' and REPORTS[kind]
    local g = Joqer.Groupes.Get(groupId)
    if not report or not g or not staff(src) then return nil end
    return report(g, extra)
end)

Joqer.RegisterCallback('joqer:admin:groupes:list', function(src, filter)
    if not staff(src) then return nil end
    filter = type(filter) == 'table' and filter or {}
    local defaults
    if filter.default ~= nil then
        defaults = {}
        for _, row in ipairs(MySQL.query.await('SELECT `id` FROM `joqer_groups` WHERE `is_default` = ?', { filter.default and 1 or 0 }) or {}) do
            defaults[row.id] = true
        end
    end
    local name = type(filter.name) == 'string' and filter.name ~= '' and filter.name:lower() or nil
    local groupId, groupType = tonumber(filter.groupId), tonumber(filter.groupType)
    local list = {}
    for id, g in pairs(Joqer.Groupes.All()) do
        if (not defaults or defaults[id]) and (not groupId or id == groupId) and (not groupType or g.type == groupType)
            and (not name or g.name:lower():find(name, 1, true)) then
            list[#list + 1] = { groupId = id, name = g.name, tag = g.tag }
        end
    end
    table.sort(list, function(a, b) return a.groupId < b.groupId end)
    for index = #list, LIST_LIMIT + 1, -1 do list[index] = nil end
    return list
end)

Joqer.RegisterCallback('joqer:admin:groupes:get', function(src, groupId)
    if not staff(src) then return nil end
    local g = Joqer.Groupes.Get(groupId)
    if not g then return nil end
    local ranks, members, invites = {}, {}, {}
    for rankId, rank in pairs(g.ranks) do
        ranks[#ranks + 1] = { id = rankId, name = rank.name, rank = rank.rank, permissions = rank.permissions, payAmount = rank.payAmount, payTime = rank.payTime }
    end
    for charId, member in pairs(g.members) do
        local player = Joqer.GetPlayerByCharId(charId)
        local online = player ~= nil and player.character ~= nil
        members[#members + 1] = {
            characterId = charId,
            name = member.name,
            rankId = member.rankId,
            duty = member.duty == true,
            online = online,
            discord = online and discordOf(player.source) or ''
        }
    end
    for charId, name in pairs(g.invites) do
        invites[#invites + 1] = { characterId = charId, name = name }
    end
    local character = Joqer.GetCharacter(src)
    return {
        groupId = g.id,
        name = g.name,
        tag = g.tag,
        groupType = g.type,
        created = os.date('%d/%m/%Y %H:%M', g.createdAt),
        adsUsed = g.adsWeek == os.date('%Y-%W') and g.adsUsed or 0,
        adsLimit = g.adsLimit or JoqerConfig.Jobs.Ads.WeeklyLimit,
        icon = g.iconUrl ~= nil,
        color = g.color,
        isMember = character ~= nil and g.members[character.id] ~= nil,
        myCharId = character and character.id,
        ranks = ranks,
        members = members,
        invites = invites
    }
end)

Joqer.RegisterCallback('joqer:admin:groupes:action', function(src, action, groupId, ...)
    local run = type(action) == 'string' and ACTIONS[action]
    if not run or not staff(src) then return false end
    local g = Joqer.Groupes.Get(groupId)
    if action ~= 'create' and not g then return false end
    run(src, g, ...)
    return true
end)
