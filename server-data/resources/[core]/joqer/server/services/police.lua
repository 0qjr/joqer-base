Joqer.Police = {}

local Config = JoqerConfig.Police
local RECORD_LIMIT = 60

local function onDuty(src)
    return Joqer.Jobs.Can(src, 'knowledge.police', true)
end

function Joqer.Police.AddRecord(charId, kind, label, data)
    local author = data.author and Joqer.GetCharacter(data.author)
    return MySQL.insert.await('INSERT INTO `joqer_police_records` (`character_id`, `kind`, `label`, `amount`, `minutes`, `author_character_id`, `created_epoch`) VALUES (?, ?, ?, ?, ?, ?, ?)', {
        charId, kind, label:sub(1, 200), data.amount or 0, data.minutes or 0, author and author.id or nil, os.time()
    })
end

local function recordView(row)
    return {
        id = row.id, kind = row.kind, label = row.label, amount = row.amount, minutes = row.minutes, active = Joqer.Jobs.Flag(row.active),
        date = os.date('%d/%m/%Y', row.created_epoch), author = Joqer.Jobs.CharacterName(row.author_character_id)
    }
end

Joqer.RegisterCallback('joqer:police:search', function(src, term)
    term = onDuty(src) and Joqer.CleanText(term, 48)
    if not term or #term < 2 then return {} end
    local like = '%' .. term:gsub('[%%_\\]', '') .. '%'
    local list = {}
    for _, row in ipairs(MySQL.query.await('SELECT c.`id`, c.`firstname`, c.`lastname`, c.`birthdate`, (SELECT COUNT(*) FROM `joqer_police_records` r WHERE r.`character_id` = c.`id`) AS `total`, (SELECT COUNT(*) FROM `joqer_police_records` r WHERE r.`character_id` = c.`id` AND r.`kind` = \'avis\' AND r.`active` = 1) AS `avis` FROM `joqer_characters` c WHERE CONCAT(c.`firstname`, \' \', c.`lastname`) LIKE ? OR CONCAT(c.`lastname`, \' \', c.`firstname`) LIKE ? ORDER BY c.`lastname` LIMIT 25', { like, like }) or {}) do
        list[#list + 1] = { charId = row.id, name = ('%s %s'):format(row.firstname, row.lastname), birthdate = row.birthdate, records = row.total, wanted = (tonumber(row.avis) or 0) > 0 }
    end
    return list
end)

Joqer.RegisterCallback('joqer:police:file', function(src, charId, serverId)
    if not onDuty(src) then return nil end
    serverId = math.tointeger(tonumber(serverId))
    if serverId then
        local near = Joqer.IsNear(src, serverId, 6.0) and Joqer.GetCharacter(serverId)
        charId = near and near.id
    end
    charId = math.tointeger(tonumber(charId))
    local character = charId and MySQL.single.await('SELECT `id`, `firstname`, `lastname`, `birthdate`, `sex` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not character then return nil end
    local records = {}
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_police_records` WHERE `character_id` = ? ORDER BY `id` DESC LIMIT ?', { charId, RECORD_LIMIT }) or {}) do
        records[#records + 1] = recordView(row)
    end
    local vehicles = MySQL.query.await('SELECT `plate`, `model`, `impounded` FROM `joqer_vehicles` WHERE `character_id` = ? ORDER BY `id`', { charId }) or {}
    return { charId = charId, name = ('%s %s'):format(character.firstname, character.lastname), birthdate = character.birthdate, sex = character.sex, records = records, vehicles = vehicles }
end)

Joqer.RegisterCallback('joqer:police:plate', function(src, plate)
    plate = onDuty(src) and Joqer.CleanText(plate, 12)
    if not plate then return nil end
    local row = MySQL.single.await('SELECT v.`plate`, v.`model`, v.`impounded`, c.`id`, c.`firstname`, c.`lastname` FROM `joqer_vehicles` v JOIN `joqer_characters` c ON c.`id` = v.`character_id` WHERE v.`plate` = ?', { plate:upper() })
    if not row then return false end
    local wanted = MySQL.scalar.await('SELECT 1 FROM `joqer_police_records` WHERE `character_id` = ? AND `kind` = \'avis\' AND `active` = 1 LIMIT 1', { row.id }) ~= nil
    return { plate = row.plate, model = row.model, owner = ('%s %s'):format(row.firstname, row.lastname), charId = row.id, impounded = Joqer.Jobs.Flag(row.impounded), wanted = wanted }
end)

Joqer.RegisterCallback('joqer:police:wanted', function(src)
    if not onDuty(src) then return {} end
    local list = {}
    for _, row in ipairs(MySQL.query.await('SELECT r.*, c.`firstname`, c.`lastname` FROM `joqer_police_records` r JOIN `joqer_characters` c ON c.`id` = r.`character_id` WHERE r.`kind` = \'avis\' AND r.`active` = 1 ORDER BY r.`id` DESC LIMIT 50') or {}) do
        local view = recordView(row)
        view.charId, view.name = row.character_id, ('%s %s'):format(row.firstname, row.lastname)
        list[#list + 1] = view
    end
    return list
end)

local function existing(src, charId)
    charId = math.tointeger(tonumber(charId))
    if not onDuty(src) or not charId then return nil end
    return MySQL.scalar.await('SELECT `id` FROM `joqer_characters` WHERE `id` = ?', { charId })
end

Joqer.RegisterCallback('joqer:police:addNote', function(src, charId, kind, text)
    charId = existing(src, charId)
    text = Joqer.CleanText(text, 200)
    if not charId or not text or (kind ~= 'note' and kind ~= 'avis') then return false end
    Joqer.Police.AddRecord(charId, kind, text, { author = src })
    Joqer.Log('police', '%s : %s sur le personnage #%d : %s', src, kind == 'avis' and 'avis de recherche' or 'note', charId, text)
    return true
end)

Joqer.RegisterCallback('joqer:police:closeRecord', function(src, recordId)
    recordId = math.tointeger(tonumber(recordId))
    if not onDuty(src) or not recordId then return false end
    local changed = MySQL.update.await('UPDATE `joqer_police_records` SET `active` = 0 WHERE `id` = ? AND `kind` = \'avis\' AND `active` = 1', { recordId })
    if (changed or 0) > 0 then Joqer.Log('police', '%s : lève l\'avis de recherche n°%d', src, recordId) end
    return (changed or 0) > 0
end)

RegisterNetEvent('joqer:police:fine', function(target, amount, reason)
    local src = source
    local groupId = onDuty(src)
    local id = Joqer.Contraintes.TargetOf(src, target, 5.0)
    amount = math.floor(tonumber(amount) or 0)
    reason = Joqer.CleanText(reason, 60)
    if not groupId or not id or amount < 1 or not reason then return end
    if amount > Config.MontantMax then return Joqer.Notify(src, ('~r~Montant maximum : %d $.'):format(Config.MontantMax)) end
    if not Joqer.Dispatch.Cooldown(src, 'amende', 2) then return end
    local character = Joqer.GetCharacter(id)
    local billId = Joqer.Jobs.InsertBill(Joqer.GetCharacter(src).id, groupId, character.id, amount, reason, true)
    if not billId then return Joqer.Notify(src, '~r~Amende impossible.') end
    Joqer.Police.AddRecord(character.id, 'amende', reason, { amount = amount, author = src })
    Joqer.Notify(src, ('~g~Amende de %d $ donnée.'):format(amount))
    Joqer.Log('police', '%s : amende de %d $ à %s (%s)', src, amount, Joqer.Admin.Who(id), reason)
end)

RegisterNetEvent('joqer:police:jail', function(target, minutes, reason)
    local src = source
    local id = Joqer.Contraintes.TargetOf(src, target, 5.0)
    minutes = math.floor(tonumber(minutes) or 0)
    reason = Joqer.CleanText(reason, 100)
    if not onDuty(src) or not id or not reason or minutes < 1 then return end
    if not Joqer.Contraintes.Cuffed(id) then return Joqer.Notify(src, '~r~La personne doit être menottée.') end
    minutes = math.min(minutes, JoqerConfig.Prison.MinutesMax)
    local character = Joqer.GetCharacter(id)
    if Joqer.Prison.Send(id, minutes, reason, src) then
        Joqer.Police.AddRecord(character.id, 'prison', reason, { minutes = minutes, author = src })
        Joqer.Notify(src, ('~g~%s : %d min de prison.'):format(Joqer.Jobs.CharacterName(character.id), minutes))
    end
end)

local function evidence(groupId)
    return 'saisies-' .. groupId, { kind = 'saisies', label = 'Scellés', slots = 200, poids = 2000.0 }
end

RegisterNetEvent('joqer:police:seize', function(target)
    local src = source
    local groupId = onDuty(src)
    local id = Joqer.Contraintes.TargetOf(src, target)
    if not groupId or not id then return end
    if not Joqer.Contraintes.IsHelpless(id) then return Joqer.Notify(src, '~r~La personne doit être menottée ou mains en l\'air.') end
    local key, options = evidence(groupId)
    local taken = {}
    local slots = {}
    for _, entry in ipairs(Joqer.Inventaire.Get(id) or {}) do
        local def = entry.slot <= JoqerConfig.Inventaire.Slots and Joqer.Inventaire.Define(entry.name)
        if def and (def.illegal or def.weapon or def.lancer) then slots[#slots + 1] = entry.slot end
    end
    for _, slot in ipairs(slots) do
        local name, amount, vars = Joqer.Inventaire.TakeSlot(id, slot, 100000)
        if name then
            if Joqer.Coffres.AddItem(key, options, name, amount, vars) then
                taken[#taken + 1] = ('%dx %s'):format(amount, Joqer.Inventaire.Define(name).label)
            else
                Joqer.Inventaire.AddItem(id, name, amount, vars)
                Joqer.Notify(src, '~r~Les scellés sont pleins.')
                break
            end
        end
    end
    if #taken == 0 then return Joqer.Notify(src, 'Rien d\'illégal sur cette personne.') end
    local list = table.concat(taken, ', ')
    Joqer.Police.AddRecord(Joqer.GetCharacter(id).id, 'saisie', list, { author = src })
    Joqer.Notify(src, '~g~Saisi : ' .. list, nil, 9000)
    Joqer.Notify(id, '~r~La police a saisi : ' .. list, nil, 9000)
    Joqer.SaveCharacter(id)
    Joqer.Log('police', '%s : saisie sur %s : %s', src, Joqer.Admin.Who(id), list)
end)

RegisterNetEvent('joqer:police:impound', function(netId, minutes, reason)
    local src = source
    if not Joqer.Jobs.Can(src, 'knowledge.impound', true) then return Joqer.Notify(src, '~r~Prenez votre service.') end
    local vehicle = Joqer.NearEntity(src, netId, 2, 8.0)
    if not vehicle then return end
    minutes = math.max(0, math.min(math.floor(tonumber(minutes) or 0), Config.FourriereMinutesMax))
    reason = Joqer.CleanText(reason, 60) or 'Stationnement gênant'
    local function possible(player)
        if Joqer.NearEntity(player, netId, 2, 8.0) ~= vehicle then return false end
        for seat = -1, 6 do
            if GetPedInVehicleSeat(vehicle, seat) ~= 0 then return false end
        end
        return true
    end
    if not possible(src) then return Joqer.Notify(src, '~r~Le véhicule doit être vide.') end
    Joqer.Action(src, Config.FourriereMs, { label = 'Mise en fourrière...', canCancel = true, scenario = 'WORLD_HUMAN_CLIPBOARD' }, possible, function(player)
        local plate = Joqer.PlateOf(vehicle)
        if Joqer.Vehicules.IsPersistent(vehicle) then
            MySQL.update.await('UPDATE `joqer_vehicles` SET `impounded` = 1, `impound_reason` = ?, `impound_until` = ?, `stored` = 1, `position` = NULL WHERE `plate` = ?', { reason, os.time() + minutes * 60, plate })
            Joqer.Vehicules.Untrack(plate)
        end
        DeleteEntity(vehicle)
        Joqer.Notify(player, ('~g~Véhicule %s mis en fourrière.'):format(plate))
        Joqer.Log('police', '%s : fourrière %s (%d min, %s)', player, plate, minutes, reason)
    end)
end)

local equipped = {}

local function armoury(permission, list)
    return function(src)
        if not Joqer.Jobs.Can(src, permission, true) then return Joqer.Notify(src, '~r~Prenez d\'abord votre service.') end
        local key = Joqer.GetCharacter(src).id .. permission
        if equipped[key] then return Joqer.Notify(src, '~o~Vous avez déjà pris votre équipement pour ce service.') end
        equipped[key] = true
        local missing = {}
        for _, entry in ipairs(list) do
            local lacking = entry.nombre - Joqer.Inventaire.GetCount(src, entry.item)
            if lacking > 0 and not Joqer.Inventaire.AddItem(src, entry.item, lacking) then missing[#missing + 1] = (Joqer.Inventaire.Define(entry.item) or {}).label or entry.item end
        end
        Joqer.Notify(src, #missing == 0 and '~g~Équipement pris.' or '~o~Plus de place pour : ' .. table.concat(missing, ', '))
        Joqer.Log('services', '%s : prend son équipement (%s)', src, permission)
    end
end

AddEventHandler('joqer:jobs:dutyChanged', function(_, _, onService, charId)
    if onService then return end
    equipped[charId .. 'knowledge.police'], equipped[charId .. 'knowledge.medic'] = nil, nil
end)

CreateThread(function()
    Joqer.Markers.RegisterAction('police_armory', armoury('knowledge.police', Config.Armurerie))
    Joqer.Markers.RegisterAction('medic_pharmacy', armoury('knowledge.medic', JoqerConfig.Medecins.Pharmacie))
    Joqer.Markers.RegisterAction('police_evidence', function(src, marker)
        local groupId = onDuty(src)
        if not groupId then return Joqer.Notify(src, '~r~Réservé aux agents en service.') end
        local key, options = evidence(groupId)
        options.check = function(player) return Joqer.Markers.IsNear(player, marker) and onDuty(player) == groupId end
        Joqer.Coffres.Open(src, key, options)
    end)
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_police_records` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `character_id` INT UNSIGNED NOT NULL,
        `kind` VARCHAR(16) NOT NULL,
        `label` VARCHAR(255) NOT NULL DEFAULT '',
        `amount` INT NOT NULL DEFAULT 0,
        `minutes` INT NOT NULL DEFAULT 0,
        `author_character_id` INT UNSIGNED NULL DEFAULT NULL,
        `active` TINYINT(1) NOT NULL DEFAULT 1,
        `created_epoch` INT NOT NULL,
        PRIMARY KEY (`id`),
        KEY `character_id` (`character_id`),
        CONSTRAINT `fk_police_records_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end)
