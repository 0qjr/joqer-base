local FLUSH_MINUTES = 5
local KEEP_DAYS = 90

local pending = {}

local function keyOf(groupId, charId)
    return ('%d:%d'):format(groupId, charId)
end

local function flush()
    local day = os.date('%Y-%m-%d')
    for key, minutes in pairs(pending) do
        local groupId, charId = key:match('^(%d+):(%d+)$')
        MySQL.insert('INSERT INTO `joqer_group_presence` (`group_id`, `character_id`, `day`, `minutes`) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE `minutes` = `minutes` + VALUES(`minutes`)',
            { tonumber(groupId), tonumber(charId), day, minutes })
    end
    pending = {}
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_group_presence` (
        `group_id` INT UNSIGNED NOT NULL,
        `character_id` INT UNSIGNED NOT NULL,
        `day` DATE NOT NULL,
        `minutes` INT UNSIGNED NOT NULL DEFAULT 0,
        PRIMARY KEY (`group_id`, `character_id`, `day`),
        CONSTRAINT `fk_group_presence_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE,
        CONSTRAINT `fk_group_presence_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.update.await('DELETE FROM `joqer_group_presence` WHERE `day` < DATE_SUB(CURDATE(), INTERVAL ? DAY)', { KEEP_DAYS })
end)

CreateThread(function()
    local count = 0
    while true do
        Wait(60000)
        for groupId, group in pairs(Joqer.Groupes.All()) do
            for charId, member in pairs(group.members) do
                if member.duty then
                    local key = keyOf(groupId, charId)
                    pending[key] = (pending[key] or 0) + 1
                end
            end
        end
        count = count + 1
        if count % FLUSH_MINUTES == 0 then flush() end
    end
end)

AddEventHandler('joqer:core:beforeSave', flush)

function Joqer.Groupes.Presence(groupId, charId)
    local rows
    if charId then
        rows = MySQL.query.await('SELECT DATE_FORMAT(`day`, \'%d/%m/%Y\') AS `jour`, `minutes` FROM `joqer_group_presence` WHERE `group_id` = ? AND `character_id` = ? ORDER BY `day` DESC LIMIT 30', { groupId, charId })
    else
        rows = MySQL.query.await('SELECT DATE_FORMAT(`day`, \'%d/%m/%Y\') AS `jour`, CAST(SUM(`minutes`) AS UNSIGNED) AS `minutes` FROM `joqer_group_presence` WHERE `group_id` = ? GROUP BY `day` ORDER BY `day` DESC LIMIT 14', { groupId })
    end
    return rows or {}
end
