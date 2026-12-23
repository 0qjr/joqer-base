Joqer = Joqer or {}

local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS `joqer_users` (
        `license` VARCHAR(64) NOT NULL,
        `name` VARCHAR(64) NOT NULL DEFAULT '',
        `grp` VARCHAR(16) NOT NULL DEFAULT 'user',
        `ban_until` DATETIME NULL DEFAULT NULL,
        `ban_reason` VARCHAR(255) NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        `last_seen` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (`license`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_characters` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `license` VARCHAR(64) NOT NULL,
        `firstname` VARCHAR(32) NOT NULL,
        `lastname` VARCHAR(32) NOT NULL,
        `birthdate` VARCHAR(10) NOT NULL,
        `sex` CHAR(1) NOT NULL DEFAULT 'm',
        `position` LONGTEXT NULL DEFAULT NULL,
        `cash` INT NOT NULL DEFAULT 0,
        `bank` INT NOT NULL DEFAULT 0,
        `appearance` LONGTEXT NULL DEFAULT NULL,
        `hunger` FLOAT NOT NULL DEFAULT 100,
        `thirst` FLOAT NOT NULL DEFAULT 100,
        `is_dead` TINYINT(1) NOT NULL DEFAULT 0,
        `inventory` LONGTEXT NULL DEFAULT NULL,
        `meta` LONGTEXT NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        `locked` TINYINT(1) NOT NULL DEFAULT 0,
        `playtime` INT UNSIGNED NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`),
        KEY `idx_license` (`license`),
        CONSTRAINT `fk_characters_user` FOREIGN KEY (`license`) REFERENCES `joqer_users` (`license`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_vehicles` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `character_id` INT UNSIGNED NOT NULL,
        `plate` VARCHAR(8) NOT NULL,
        `model` VARCHAR(64) NOT NULL,
        `props` LONGTEXT NULL DEFAULT NULL,
        `stored` TINYINT(1) NOT NULL DEFAULT 1,
        `garage` VARCHAR(64) NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        UNIQUE KEY `uniq_plate` (`plate`),
        KEY `idx_character` (`character_id`),
        CONSTRAINT `fk_vehicles_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_kv` (
        `name` VARCHAR(96) NOT NULL,
        `value` LONGTEXT NOT NULL,
        PRIMARY KEY (`name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_migrations` (
        `name` VARCHAR(64) NOT NULL,
        `done_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    'ALTER TABLE `joqer_characters` ADD COLUMN IF NOT EXISTS `locked` TINYINT(1) NOT NULL DEFAULT 0, ADD COLUMN IF NOT EXISTS `playtime` INT UNSIGNED NOT NULL DEFAULT 0, ADD INDEX IF NOT EXISTS `idx_license` (`license`)',
    'ALTER TABLE `joqer_characters` DROP INDEX IF EXISTS `uniq_license`',
    'ALTER TABLE `joqer_users` ADD COLUMN IF NOT EXISTS `char_slots` TINYINT UNSIGNED NULL DEFAULT NULL, ADD COLUMN IF NOT EXISTS `discord` VARCHAR(40) NULL DEFAULT NULL, ADD COLUMN IF NOT EXISTS `fivem` VARCHAR(40) NULL DEFAULT NULL'
}

local ready = false
local waiting = {}

function Joqer.OnDatabaseReady(fn)
    if ready then
        CreateThread(fn)
    else
        waiting[#waiting + 1] = fn
    end
end

Joqer.KV = {}
local values = {}

function Joqer.KV.Get(key, default)
    if values[key] == nil then return default end
    return values[key]
end

function Joqer.KV.Set(key, value)
    values[key] = value
    if value == nil then return MySQL.update('DELETE FROM `joqer_kv` WHERE `name` = ?', { key }) end
    MySQL.update('INSERT INTO `joqer_kv` (`name`, `value`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `value` = VALUES(`value`)', { key, json.encode({ v = value }) })
end

function Joqer.Once(name, fn)
    if MySQL.scalar.await('SELECT 1 FROM `joqer_migrations` WHERE `name` = ?', { name }) then return end
    fn()
    MySQL.insert.await('INSERT IGNORE INTO `joqer_migrations` (`name`) VALUES (?)', { name })
end

function Joqer.IsDatabaseReady()
    return ready
end

MySQL.ready(function()
    for _, statement in ipairs(SCHEMA) do
        MySQL.query.await(statement)
    end
    for _, row in ipairs(MySQL.query.await('SELECT `name`, `value` FROM `joqer_kv`') or {}) do
        local ok, decoded = pcall(json.decode, row.value)
        if ok and type(decoded) == 'table' then values[row.name] = decoded.v end
    end
    ready = true
    for _, fn in ipairs(waiting) do
        CreateThread(fn)
    end
    waiting = {}
end)
