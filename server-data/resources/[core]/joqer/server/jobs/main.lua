Joqer.Jobs = Joqer.Jobs or {}

local Config = JoqerConfig.Jobs

local DutyMinutes = {}
local NameCache = {}

local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS `joqer_bills` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `from_character_id` INT UNSIGNED NULL DEFAULT NULL,
        `from_group_id` INT UNSIGNED NULL DEFAULT NULL,
        `to_character_id` INT UNSIGNED NOT NULL,
        `amount` INT NOT NULL,
        `reason` VARCHAR(64) NOT NULL DEFAULT '',
        `paid` TINYINT(1) NOT NULL DEFAULT 0,
        `refused` TINYINT(1) NOT NULL DEFAULT 0,
        `cancelled` TINYINT(1) NOT NULL DEFAULT 0,
        `created_epoch` INT NOT NULL,
        `paid_at` INT NULL DEFAULT NULL,
        PRIMARY KEY (`id`),
        KEY `to_character_id` (`to_character_id`),
        KEY `from_character_id` (`from_character_id`),
        KEY `from_group_id` (`from_group_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_ad_templates` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `group_id` INT UNSIGNED NOT NULL,
        `character_id` INT UNSIGNED NULL DEFAULT NULL,
        `name` VARCHAR(32) NOT NULL,
        `message` TEXT NOT NULL,
        `important` TINYINT(1) NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`),
        KEY `group_id` (`group_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    'ALTER TABLE `joqer_bills` ADD COLUMN IF NOT EXISTS `mandatory` TINYINT(1) NOT NULL DEFAULT 0, ADD COLUMN IF NOT EXISTS `hidden` TINYINT(1) NOT NULL DEFAULT 0'
}

function Joqer.Jobs.Flag(value)
    return value == true or value == 1
end

function Joqer.Jobs.Get(groupId)
    return Joqer.Groupes.Get(groupId)
end

function Joqer.Jobs.CharId(src)
    local character = Joqer.GetCharacter(src)
    return character and character.id
end

function Joqer.Jobs.SourceOf(charId)
    local player = charId and Joqer.GetPlayerByCharId(charId)
    return player and player.source
end

function Joqer.Jobs.CharacterName(charId)
    if not charId then return nil end
    local player = Joqer.GetPlayerByCharId(charId)
    if player and player.character then
        return ('%s %s'):format(player.character.firstname, player.character.lastname)
    end
    if not NameCache[charId] then
        local row = MySQL.single.await('SELECT `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { charId })
        NameCache[charId] = row and ('%s %s'):format(row.firstname, row.lastname) or ('perso #%d'):format(charId)
    end
    return NameCache[charId]
end

function Joqer.Jobs.HasPermission(groupId, charId, permission)
    local perms = Joqer.Groupes.Permissions(groupId, charId)
    return perms[permission] == true or perms[('group.%s.%s'):format(tostring(groupId), permission)] == true
end

function Joqer.Jobs.Can(src, permission, duty)
    local charId = Joqer.Jobs.CharId(src)
    if not charId then return nil end
    for id, g in pairs(Joqer.Groupes.All()) do
        local member = g.members[charId]
        if member and (not duty or member.duty) and Joqer.Jobs.HasPermission(id, charId, permission) then return id end
    end
    return nil
end

function Joqer.Jobs.JobsWith(charId, permission)
    local out = {}
    for id, g in pairs(Joqer.Groupes.All()) do
        if g.members[charId] and Joqer.Jobs.HasPermission(id, charId, permission) then
            out[id] = true
        end
    end
    return out
end

function Joqer.Jobs.Refresh(g)
    Joqer.Groupes.Refresh(g)
end

local function dutyState(g)
    local players = {}
    for charId, member in pairs(g.members) do
        if member.duty then players[#players + 1] = charId end
    end
    return { players = players }
end

local function notifyDuty(g, actor, who, onDuty)
    local text = onDuty and ('~g~%s est maintenant en service'):format(who) or ('~r~%s n\'est plus en service'):format(who)
    for charId in pairs(g.members) do
        local target = Joqer.Jobs.SourceOf(charId)
        if target and target ~= actor then
            Joqer.Notify(target, text, nil, 5000)
        end
    end
end

local function setDuty(src, g, charId, onDuty)
    local member = g.members[charId]
    if not member or member.duty == onDuty then return end
    member.duty = onDuty
    MySQL.update('UPDATE `joqer_group_members` SET `duty` = ? WHERE `group_id` = ? AND `character_id` = ?', { onDuty and 1 or 0, g.id, charId })
    local state = dutyState(g)
    for memberId in pairs(g.members) do
        local target = Joqer.Jobs.SourceOf(memberId)
        if target then TriggerClientEvent('joqer:jobs:syncDuty', target, g.id, state) end
    end
    notifyDuty(g, src, Joqer.Jobs.CharacterName(charId) or 'Un membre', onDuty)
    TriggerEvent('joqer:jobs:dutyChanged', src, g.id, onDuty, charId)
end

RegisterNetEvent('joqer:jobs:setDuty', function(groupId, onDuty)
    local src = source
    local charId = Joqer.Jobs.CharId(src)
    local g = Joqer.Jobs.Get(groupId)
    if not charId or not g or not g.members[charId] then return end
    if not Joqer.Jobs.HasPermission(g.id, charId, 'knowledge.duty') then
        return Joqer.Notify(src, ('~r~Votre grade ne permet pas de prendre le service (%s)'):format(g.name))
    end
    setDuty(src, g, charId, onDuty == true)
    Joqer.Log('jobs', '%d : %s service (groupe #%d)', src, onDuty == true and 'prend son' or 'quitte le', g.id)
end)

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    for _, g in pairs(Joqer.Groupes.All()) do
        if g.members[character.id] then
            TriggerClientEvent('joqer:jobs:syncDuty', src, g.id, dutyState(g))
        end
    end
end)

AddEventHandler('joqer:core:playerDropped', function(src, player)
    local charId = player and player.character and player.character.id
    if not charId then return end
    DutyMinutes[charId] = nil
    for _, g in pairs(Joqer.Groupes.All()) do
        if g.members[charId] and g.members[charId].duty then
            setDuty(src, g, charId, false)
        end
    end
end)

Joqer.OnDatabaseReady(function()
    for _, query in ipairs(SCHEMA) do
        MySQL.query.await(query)
    end
end)

CreateThread(function()
    while true do
        Wait(60000)
        if Config.Salary.Enabled then
            for src, player in pairs(Joqer.GetPlayers()) do
                local charId = player.character and player.character.id
                if charId then
                    local minutes = DutyMinutes[charId] or {}
                    DutyMinutes[charId] = minutes
                    for _, g in pairs(Joqer.Groupes.All()) do
                        local member = g.members[charId]
                        local rank = member and member.duty and member.rankId and g.ranks[member.rankId]
                        local amount = rank and tonumber(rank.payAmount)
                        if amount and amount > 0 and rank.payTime == 900 then
                            minutes[g.id] = (minutes[g.id] or 0) + 1
                            if minutes[g.id] >= Config.Salary.DutyMinutes then
                                minutes[g.id] = 0
                                Joqer.Banque.PayCharacter(charId, math.floor(amount), g.name, 'salaire')
                                Joqer.Notify(src, ('\'%s\' vous a versé %d$'):format(g.name, math.floor(amount)))
                            end
                        end
                    end
                end
            end
        end
    end
end)

RegisterCommand('joqer:joingroup', function(caller, args)
    if caller ~= 0 then return end
    local charId, groupId, level = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
    if not charId or not groupId then
        return print('^3usage:^0 joqer:joingroup <id perso> <groupId> [niveau de grade]')
    end
    local g = Joqer.Groupes.Get(groupId)
    if not g then
        return print(('^1groupe #%d introuvable^0'):format(groupId))
    end
    local row = MySQL.single.await('SELECT `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not row then
        return print(('^1personnage #%d introuvable^0'):format(charId))
    end
    local pick, pickLevel
    for rankId, rank in pairs(g.ranks) do
        if level then
            if rank.rank == level then pick, pickLevel = rankId, rank.rank end
        elseif not pickLevel or rank.rank > pickLevel then
            pick, pickLevel = rankId, rank.rank
        end
    end
    if not pick then
        return print(('^1aucun grade de niveau %s dans \'%s\'^0'):format(tostring(level), g.name))
    end
    Joqer.Groupes.AddMember(g, charId, pick, ('%s %s'):format(row.firstname, row.lastname))
    Joqer.Groupes.Refresh(g)
    print(('^2perso #%d ajouté à \'%s\' (grade %s, niveau %d)^0'):format(charId, g.name, g.ranks[pick].name, pickLevel))
    local src = Joqer.Jobs.SourceOf(charId)
    if src then Joqer.Notify(src, ('tu fais maintenant partie de %s'):format(g.name)) end
end, true)
