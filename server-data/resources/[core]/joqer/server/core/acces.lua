Joqer.Acces = {}
Joqer.Vip = {}

local DAY = 86400

local accepted = {}
local grants = {}

function Joqer.CleanIdentifier(value)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('%s', ''):lower()
    if value:match('^license:%x+$') and #value == 48 then return value end
    if value:match('^discord:%d+$') or value:match('^fivem:%d+$') then return #value <= 40 and value or nil end
    if value:match('^%x+$') and #value == 40 then return 'license:' .. value end
    if value:match('^%d+$') then
        if #value >= 17 and #value <= 20 then return 'discord:' .. value end
        if #value <= 10 then return 'fivem:' .. value end
    end
    return nil
end

function Joqer.IdentifiersOf(src)
    local list = {}
    for _, kind in ipairs({ 'license', 'discord', 'fivem' }) do
        local value = GetPlayerIdentifierByType(tostring(src), kind)
        if value then list[#list + 1] = value end
    end
    return list
end

local function identifiersOfAccount(license)
    for src, player in pairs(Joqer.Players) do
        if player.license == license then return Joqer.IdentifiersOf(src) end
    end
    local row = MySQL.single.await('SELECT `discord`, `fivem` FROM `joqer_users` WHERE `license` = ?', { license }) or {}
    local list = { license }
    if row.discord then list[#list + 1] = row.discord end
    if row.fivem then list[#list + 1] = row.fivem end
    return list
end

function Joqer.Acces.Remember(src, license)
    MySQL.update('UPDATE `joqer_users` SET `discord` = ?, `fivem` = ? WHERE `license` = ?', { GetPlayerIdentifierByType(tostring(src), 'discord'), GetPlayerIdentifierByType(tostring(src), 'fivem'), license })
end

function Joqer.Acces.IsAccepted(identifiers)
    for _, identifier in ipairs(identifiers) do
        if accepted[identifier] then return true end
        for _, entry in ipairs(JoqerConfig.Acces.Joueurs) do
            if Joqer.CleanIdentifier(entry) == identifier then return true end
        end
    end
    return false
end

function Joqer.Acces.Refusal(src, license)
    if JoqerConfig.Acces.Mode ~= 'whitelist' or Joqer.IsOwnerLicense(license) then return nil end
    local group = MySQL.scalar.await('SELECT `grp` FROM `joqer_users` WHERE `license` = ?', { license })
    if group and Joqer.GroupRank(group) >= Joqer.Groups.helper then return nil end
    if Joqer.Acces.IsAccepted(Joqer.IdentifiersOf(src)) then return nil end
    return JoqerConfig.Acces.MessageRefus
end

function Joqer.Acces.Add(identifier, name, author)
    local clean = Joqer.CleanIdentifier(identifier)
    if not clean then return false end
    accepted[clean] = { name = name, author = author }
    MySQL.insert.await('INSERT INTO `joqer_whitelist` (`identifier`, `name`, `author`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `name` = VALUES(`name`)', { clean, name, author })
    return true
end

function Joqer.Acces.Remove(identifier)
    local clean = Joqer.CleanIdentifier(identifier)
    if not clean or not accepted[clean] then return false end
    accepted[clean] = nil
    MySQL.update.await('DELETE FROM `joqer_whitelist` WHERE `identifier` = ?', { clean })
    return true
end

function Joqer.Acces.List()
    local list = {}
    for identifier, entry in pairs(accepted) do list[#list + 1] = { identifier = identifier, name = entry.name, author = entry.author } end
    table.sort(list, function(a, b) return (a.name or a.identifier):lower() < (b.name or b.identifier):lower() end)
    return list
end

function Joqer.Vip.Offer(id)
    for _, offer in ipairs(JoqerConfig.Vip.Offres) do
        if offer.id == id then return offer end
    end
    return nil
end

function Joqer.Vip.Of(license)
    local mine = {}
    for _, identifier in ipairs(identifiersOfAccount(license)) do mine[identifier] = true end
    local now, list = os.time(), {}
    for _, grant in pairs(grants) do
        local offer = mine[grant.identifier] and (grant.untilAt == 0 or grant.untilAt > now) and Joqer.Vip.Offer(grant.offer)
        if offer then list[#list + 1] = { offer = offer, untilAt = grant.untilAt } end
    end
    table.sort(list, function(a, b) return (tonumber(a.offer.personnages) or 0) > (tonumber(b.offer.personnages) or 0) end)
    return list
end

function Joqer.Vip.Refresh(src)
    local player = Joqer.Players[src]
    if not player then return end
    local best = Joqer.Vip.Of(player.license)[1]
    player.vip = best and best.offer or nil
    Player(src).state:set('vip', best and { nom = best.offer.nom, etiquette = best.offer.etiquette, couleur = best.offer.couleur } or nil, true)
end

local function refreshIdentifier(identifier)
    for src in pairs(Joqer.Players) do
        for _, mine in ipairs(Joqer.IdentifiersOf(src)) do
            if mine == identifier then Joqer.Vip.Refresh(src) end
        end
    end
end

function Joqer.Vip.Give(identifier, offerId, days)
    local clean, offer = Joqer.CleanIdentifier(identifier), Joqer.Vip.Offer(offerId)
    if not clean then return false, 'identifiant invalide' end
    if not offer then return false, 'offre inconnue' end
    days = tonumber(days) or tonumber(offer.jours) or 0
    if days < 0 or days > 3650 then return false, 'durée invalide' end
    local now = os.time()
    for _, grant in pairs(grants) do
        if grant.identifier == clean and grant.offer == offer.id and (grant.untilAt == 0 or grant.untilAt > now) then
            grant.untilAt = (days == 0 or grant.untilAt == 0) and 0 or grant.untilAt + math.floor(days * DAY)
            MySQL.update.await('UPDATE `joqer_vip` SET `until_at` = ? WHERE `id` = ?', { grant.untilAt, grant.id })
            refreshIdentifier(clean)
            return true, ('%s prolongé pour %s'):format(offer.nom, clean)
        end
    end
    local untilAt = days == 0 and 0 or now + math.floor(days * DAY)
    local id = MySQL.insert.await('INSERT INTO `joqer_vip` (`identifier`, `offer`, `until_at`) VALUES (?, ?, ?)', { clean, offer.id, untilAt })
    if not id then return false, 'enregistrement impossible' end
    grants[id] = { id = id, identifier = clean, offer = offer.id, untilAt = untilAt }
    refreshIdentifier(clean)
    return true, ('%s donné à %s'):format(offer.nom, clean)
end

function Joqer.Vip.Take(identifier, offerId)
    local clean, removed = Joqer.CleanIdentifier(identifier), 0
    for id, grant in pairs(grants) do
        if grant.identifier == clean and (not offerId or grant.offer == offerId) then
            grants[id] = nil
            removed = removed + 1
            MySQL.update.await('DELETE FROM `joqer_vip` WHERE `id` = ?', { id })
        end
    end
    if removed > 0 then refreshIdentifier(clean) end
    return removed
end

RegisterCommand('joqer:vip', function(src, args)
    if src ~= 0 and not Joqer.HasGroup(src, 'owner') then return end
    local function say(text)
        if src == 0 then print('[joqer:vip] ' .. text) else Joqer.Notify(src, text) end
    end
    CreateThread(function()
        while not Joqer.IsDatabaseReady() do Wait(100) end
        local action, identifier, offer = args[1], args[2], args[3]
        if action == 'donner' and identifier and offer then
            local ok, message = Joqer.Vip.Give(identifier, offer, args[4])
            Joqer.Log('vip', '%s : %s', src == 0 and 'console' or src, message)
            return say(message)
        elseif action == 'retirer' and identifier then
            local removed = Joqer.Vip.Take(identifier, offer)
            Joqer.Log('vip', '%s : %d offre(s) retirée(s) à %s', src == 0 and 'console' or src, removed, tostring(identifier))
            return say(('%d offre(s) retirée(s)'):format(removed))
        elseif action == 'liste' and identifier then
            local clean = Joqer.CleanIdentifier(identifier)
            for _, grant in pairs(grants) do
                if grant.identifier == clean then say(('%s : %s'):format(grant.offer, grant.untilAt == 0 and 'sans limite' or os.date('jusqu\'au %d/%m/%Y %H:%M', grant.untilAt))) end
            end
            return
        end
        say('joqer:vip donner <identifiant> <offre> [jours] | retirer <identifiant> [offre] | liste <identifiant>')
    end)
end, true)

Joqer.RegisterCallback('joqer:vip:mine', function(src)
    local player = Joqer.GetPlayer(src)
    if not player then return nil end
    local mine = {}
    for index, entry in ipairs(Joqer.Vip.Of(player.license)) do
        mine[index] = { id = entry.offer.id, nom = entry.offer.nom, fin = entry.untilAt == 0 and 'sans limite' or os.date('%d/%m/%Y %H:%M', entry.untilAt) }
    end
    local slots, base = Joqer.Personnages.Slots(player.license), JoqerConfig.Personnages.Emplacements
    return { offres = mine, emplacements = slots, base = base }
end)

AddEventHandler('joqer:core:playerJoined', function(src, player)
    CreateThread(function()
        Joqer.Acces.Remember(src, player.license)
        Joqer.Vip.Refresh(src)
    end)
end)

CreateThread(function()
    while true do
        Wait(60000)
        for src, player in pairs(Joqer.Players) do
            if player.vip then Joqer.Vip.Refresh(src) end
        end
    end
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_whitelist` (
        `identifier` VARCHAR(64) NOT NULL,
        `name` VARCHAR(64) NULL DEFAULT NULL,
        `author` VARCHAR(64) NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`identifier`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_vip` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `identifier` VARCHAR(64) NOT NULL,
        `offer` VARCHAR(32) NOT NULL,
        `until_at` INT UNSIGNED NOT NULL DEFAULT 0,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `idx_identifier` (`identifier`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_whitelist`') or {}) do accepted[row.identifier] = { name = row.name, author = row.author } end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_vip`') or {}) do
        grants[row.id] = { id = row.id, identifier = row.identifier, offer = row.offer, untilAt = tonumber(row.until_at) or 0 }
    end
    Joqer.Acces.Ready = true
end)
