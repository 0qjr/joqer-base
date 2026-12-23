Joqer.Sanctions = {}

local KINDS = { warn = true, kick = true, ban = true, mute_voice = true, mute_chat = true, illegal = true, weapons = true, mort_rp = true }
local ACTIVES = { mute_voice = true, mute_chat = true, illegal = true, weapons = true, mort_rp = true }
local EXPIRY_MS = 15000
local PLAYTIME_MS = 60000

local active = {}
local pendingMinutes = {}

local function sourceOf(license)
    for id, player in pairs(Joqer.GetPlayers()) do
        if player.license == license then return id end
    end
end

local function applyEffect(license, kind, enabled)
    if kind == 'mute_voice' then
        local src = sourceOf(license)
        if src then
            MumbleSetPlayerMuted(src, enabled)
            Player(src).state:set('muetStaff', enabled, true)
        end
    end
    TriggerEvent('joqer:core:sanction', license, kind, enabled)
end

function Joqer.Sanctions.Add(license, kind, data)
    if not KINDS[kind] or type(license) ~= 'string' then return nil end
    local seconds = math.max(0, math.floor(tonumber(data.seconds) or 0))
    local untilAt = seconds > 0 and os.time() + seconds or 0
    local author = data.author and data.author ~= 0 and Joqer.GetPlayer(data.author)
    local reason = tostring(data.reason or ''):gsub('%c', ' '):sub(1, 200)
    local id = MySQL.insert.await('INSERT INTO `joqer_sanctions` (`license`, `character_id`, `kind`, `reason`, `author_license`, `author_name`, `until_at`, `created_epoch`) VALUES (?, ?, ?, ?, ?, ?, ?, ?)', {
        license, data.charId, kind, reason, author and author.license or nil, author and author.name or data.authorName or 'console', untilAt, os.time()
    })
    if id and ACTIVES[kind] then
        active[license] = active[license] or {}
        active[license][kind] = { id = id, until_at = untilAt, reason = reason }
        applyEffect(license, kind, true)
    end
    return id
end

function Joqer.Sanctions.Lift(license, kind)
    if not ACTIVES[kind] then return false end
    MySQL.update.await('UPDATE `joqer_sanctions` SET `revoked` = 1 WHERE `license` = ? AND `kind` = ? AND `revoked` = 0', { license, kind })
    if active[license] then active[license][kind] = nil end
    applyEffect(license, kind, false)
    return true
end

function Joqer.Sanctions.Active(license, kind)
    local row = active[license] and active[license][kind]
    if row and row.until_at > 0 and row.until_at <= os.time() then return nil end
    return row
end

function Joqer.Sanctions.ActiveFor(src, kind)
    local player = Joqer.GetPlayer(src)
    return player ~= nil and Joqer.Sanctions.Active(player.license, kind) ~= nil
end

local function load(license)
    active[license] = {}
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `kind`, `reason`, `until_at` FROM `joqer_sanctions` WHERE `license` = ? AND `revoked` = 0 AND `kind` IN (\'mute_voice\', \'mute_chat\', \'illegal\', \'weapons\', \'mort_rp\') AND (`until_at` = 0 OR `until_at` > ?) ORDER BY `id`', { license, os.time() }) or {}) do
        active[license][row.kind] = { id = row.id, until_at = row.until_at, reason = row.reason }
    end
end

function Joqer.Sanctions.Summary(license)
    if not active[license] then
        load(license)
        if not sourceOf(license) then
            local flags = active[license]
            active[license] = nil
            return { flags = flags, list = Joqer.Sanctions.List(license), playtime = Joqer.Sanctions.Playtime(license) }
        end
    end
    local flags = {}
    for kind in pairs(ACTIVES) do flags[kind] = Joqer.Sanctions.Active(license, kind) end
    return { flags = flags, list = Joqer.Sanctions.List(license), playtime = Joqer.Sanctions.Playtime(license) }
end

function Joqer.Sanctions.List(license)
    local out = { kick = {}, ban = {}, warn = {} }
    for _, row in ipairs(MySQL.query.await('SELECT `kind`, `reason`, `author_name`, `until_at`, `created_epoch` FROM `joqer_sanctions` WHERE `license` = ? AND `kind` IN (\'kick\', \'ban\', \'warn\') ORDER BY `id` DESC LIMIT 60', { license }) or {}) do
        out[row.kind][#out[row.kind] + 1] = {
            reason = row.reason, author = row.author_name,
            date = os.date('%d/%m/%Y %H:%M', row.created_epoch),
            fin = row.kind == 'ban' and (row.until_at == 0 and 'définitif' or os.date('%d/%m/%Y %H:%M', row.until_at)) or nil
        }
    end
    return out
end

function Joqer.Sanctions.Playtime(license)
    return (tonumber(MySQL.scalar.await('SELECT `playtime` FROM `joqer_users` WHERE `license` = ?', { license })) or 0) + (pendingMinutes[license] or 0)
end

AddEventHandler('joqer:core:playerJoined', function(src, player)
    CreateThread(function()
        load(player.license)
        for kind in pairs(active[player.license] or {}) do applyEffect(player.license, kind, true) end
    end)
end)

local function savePlaytime(license)
    local minutes = pendingMinutes[license]
    if not minutes or minutes == 0 then return end
    pendingMinutes[license] = nil
    MySQL.update('UPDATE `joqer_users` SET `playtime` = `playtime` + ? WHERE `license` = ?', { minutes, license })
end

AddEventHandler('joqer:core:playerDropped', function(_, player)
    if not player then return end
    savePlaytime(player.license)
    active[player.license] = nil
end)

CreateThread(function()
    local rounds = 0
    while true do
        Wait(PLAYTIME_MS)
        rounds = rounds + 1
        for _, player in pairs(Joqer.GetPlayers()) do
            pendingMinutes[player.license] = (pendingMinutes[player.license] or 0) + 1
            local character = player.character
            if character then character.meta.minutes = (tonumber(character.meta.minutes) or 0) + 1 end
            if rounds % 5 == 0 then savePlaytime(player.license) end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(EXPIRY_MS)
        local now = os.time()
        for license, kinds in pairs(active) do
            for kind, row in pairs(kinds) do
                if row.until_at > 0 and row.until_at <= now then
                    kinds[kind] = nil
                    applyEffect(license, kind, false)
                end
            end
        end
    end
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await('ALTER TABLE `joqer_users` ADD COLUMN IF NOT EXISTS `playtime` INT UNSIGNED NOT NULL DEFAULT 0')
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_sanctions` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `license` VARCHAR(64) NOT NULL,
        `character_id` INT UNSIGNED NULL DEFAULT NULL,
        `kind` VARCHAR(16) NOT NULL,
        `reason` VARCHAR(255) NOT NULL DEFAULT '',
        `author_license` VARCHAR(64) NULL DEFAULT NULL,
        `author_name` VARCHAR(64) NOT NULL DEFAULT '',
        `until_at` INT NOT NULL DEFAULT 0,
        `revoked` TINYINT(1) NOT NULL DEFAULT 0,
        `created_epoch` INT NOT NULL,
        PRIMARY KEY (`id`),
        KEY `license` (`license`, `kind`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end)
