Joqer.Vehicules = Joqer.Vehicules or {}

local KEY_REACH = 10.0
local SHARE_DISTANCE = 4.0
local LOCKPICK_MS = 9000
local LOCKPICK_REACH = 4.0
local LOCKPICK_SUCCESS, LOCKPICK_BREAK = 60, 35

local keys = {}
local temporary = {}

local function entryOf(plate)
    keys[plate] = keys[plate] or { characters = {}, groups = {} }
    return keys[plate]
end

local function ownerOf(plate)
    return MySQL.scalar.await('SELECT `character_id` FROM `joqer_vehicles` WHERE `plate` = ?', { plate })
end

function Joqer.Vehicules.HasKey(charId, plate)
    if temporary[plate] and temporary[plate][charId] then return true end
    local entry = keys[plate]
    if entry then
        if entry.characters[charId] then return true end
        for groupId in pairs(entry.groups) do
            local group = Joqer.Groupes.Get(groupId)
            if group and group.members[charId] then return true end
        end
    end
    return ownerOf(plate) == charId
end

function Joqer.Vehicules.GiveTemporaryKey(plate, charId)
    temporary[plate] = temporary[plate] or {}
    temporary[plate][charId] = true
end

function Joqer.Vehicules.GiveKey(plate, charId, groupId)
    local entry = entryOf(plate)
    local list, id = charId and entry.characters or entry.groups, charId or groupId
    if not id or list[id] then return false end
    list[id] = true
    MySQL.insert('INSERT INTO `joqer_vehicle_keys` (`plate`, `character_id`, `group_id`) VALUES (?, ?, ?)', { plate, charId, groupId })
    return true
end

function Joqer.Vehicules.ResetKeys(plate)
    keys[plate], temporary[plate] = nil, nil
    MySQL.update('DELETE FROM `joqer_vehicle_keys` WHERE `plate` = ?', { plate })
end

function Joqer.Vehicules.KeysOf(plate)
    local out = { characters = {}, groups = {} }
    for id in pairs(keys[plate] and keys[plate].characters or {}) do out.characters[#out.characters + 1] = id end
    for id in pairs(keys[plate] and keys[plate].groups or {}) do out.groups[#out.groups + 1] = id end
    return out
end

AddEventHandler('joqer:vehicules:deleted', function(plate) Joqer.Vehicules.ResetKeys(plate) end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_vehicle_keys` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `plate` VARCHAR(16) NOT NULL,
        `character_id` INT UNSIGNED NULL DEFAULT NULL,
        `group_id` INT UNSIGNED NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `plate` (`plate`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT `plate`, `character_id`, `group_id` FROM `joqer_vehicle_keys`') or {}) do
        local entry = entryOf(row.plate)
        if row.character_id then entry.characters[row.character_id] = true end
        if row.group_id then entry.groups[row.group_id] = true end
    end
end)

Joqer.RegisterCallback('joqer:cles:list', function(src)
    local character = Joqer.GetCharacter(src)
    if not character then return nil end
    local list = {}
    for _, row in ipairs(MySQL.query.await('SELECT `plate`, `model`, `label` FROM `joqer_vehicles` WHERE `character_id` = ? ORDER BY `id`', { character.id }) or {}) do
        local shared = Joqer.Vehicules.KeysOf(row.plate)
        local names = {}
        for _, id in ipairs(shared.characters) do names[#names + 1] = Joqer.Jobs.CharacterName(id) end
        for _, id in ipairs(shared.groups) do names[#names + 1] = (Joqer.Groupes.Get(id) or {}).name end
        list[#list + 1] = { plate = row.plate, model = row.model, label = row.label, owned = true, shared = names }
    end
    for plate, entry in pairs(keys) do
        if entry.characters[character.id] then list[#list + 1] = { plate = plate, owned = false } end
    end
    return list
end)

RegisterNetEvent('joqer:cles:share', function(plate)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or type(plate) ~= 'string' or ownerOf(plate) ~= character.id then return end
    local target = Joqer.NearestPlayer(src, SHARE_DISTANCE)
    if not target then return Joqer.Notify(src, '~r~Aucune personne proche.') end
    local other = Joqer.GetCharacter(target)
    if not Joqer.Vehicules.GiveKey(plate, other.id) then return Joqer.Notify(src, '~o~Cette personne a déjà un double.') end
    Joqer.Notify(src, ('~g~Double des clés donné (%s).'):format(plate))
    Joqer.Notify(target, ('~g~Vous recevez les clés du véhicule %s.'):format(plate))
    Joqer.Log('vehicules', '%s : double des clés de %s donné au personnage #%d', src, plate, other.id)
end)

RegisterNetEvent('joqer:cles:reset', function(plate)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or type(plate) ~= 'string' or ownerOf(plate) ~= character.id then return end
    Joqer.Vehicules.ResetKeys(plate)
    Joqer.Notify(src, '~g~Serrures changées : les anciens doubles ne marchent plus.')
    Joqer.Log('vehicules', '%s : serrures de %s changées', src, plate)
end)

RegisterNetEvent('joqer:cles:mechanicReset', function(netId)
    local src = source
    if not Joqer.Jobs.Can(src, 'knowledge.resetvehiclekeys', true) then return end
    local vehicle = Joqer.NearEntity(src, netId, 2, KEY_REACH)
    if not vehicle then return end
    local plate = Joqer.PlateOf(vehicle)
    Joqer.Vehicules.ResetKeys(plate)
    Joqer.Notify(src, ('~g~Clés du véhicule %s réinitialisées.'):format(plate))
    Joqer.Log('vehicules', '%s : clés de %s réinitialisées (métier)', src, plate)
end)

local STAFF = {
    get = function(src, plate)
        Joqer.Vehicules.GiveTemporaryKey(plate, Joqer.GetCharacter(src).id)
        return ('~g~Vous avez les clés de %s jusqu\'au redémarrage.'):format(plate)
    end,
    key = function(src, plate)
        Joqer.Vehicules.GiveKey(plate, Joqer.GetCharacter(src).id)
        return ('~g~Double permanent des clés de %s obtenu.'):format(plate)
    end,
    reset = function(_, plate)
        Joqer.Vehicules.ResetKeys(plate)
        return ('~g~Serrures de %s changées.'):format(plate)
    end,
    group = function(_, plate, value)
        local group
        for id, g in pairs(Joqer.Groupes.All()) do
            if tostring(id) == value or tostring(g.name):lower() == value:lower() or tostring(g.tag or ''):lower() == value:lower() then group = g end
        end
        if not group then return '~r~Groupe introuvable (id, nom ou tag).' end
        if not Joqer.Vehicules.GiveKey(plate, nil, group.id) then return '~o~Ce groupe a déjà les clés.' end
        return ('~g~%s a maintenant les clés de %s.'):format(group.name, plate)
    end,
    owner = function(src, plate, value)
        local charId, _, name = Joqer.Admin.CharacterTarget(src, value)
        if not charId then return '~r~Personnage introuvable.' end
        local changed = MySQL.update.await('UPDATE `joqer_vehicles` SET `character_id` = ? WHERE `plate` = ?', { charId, plate })
        if (changed or 0) == 0 then return '~r~Ce véhicule n\'est pas enregistré : rendez-le persistant d\'abord.' end
        return ('~g~%s appartient maintenant à %s (#%d).'):format(plate, name, charId)
    end
}

Joqer.Admin.Command('vehiclekeys', function(src, args)
    local action = STAFF[args[2] or '']
    if not action or not Joqer.GetCharacter(src) then return end
    local plate = args[1] or ''
    if plate:match('^net:%d+$') then
        local vehicle = NetworkGetEntityFromNetworkId(math.tointeger(tonumber(plate:sub(5))) or 0)
        if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return Joqer.Admin.Say(src, '~r~Véhicule introuvable.') end
        plate = Joqer.PlateOf(vehicle)
    end
    if plate == '' then return end
    local message = action(src, plate, tostring(args[3] or ''))
    if message then Joqer.Admin.Say(src, message) end
    Joqer.Log('vehicules', '%s : clés de %s (%s %s)', src, plate, args[2], tostring(args[3] or ''))
end, { hidden = true })

CreateThread(function()
    Joqer.Inventaire.RegisterAction('crochet', function(src)
        local function lockedVehicle(player)
            local vehicle = Joqer.NearestVehicle(player, LOCKPICK_REACH)
            return vehicle and GetVehicleDoorLockStatus(vehicle) == 2 and vehicle or nil
        end
        local vehicle = lockedVehicle(src)
        if not vehicle then
            TriggerEvent('joqer:portes:crochet', src)
            return
        end
        Joqer.Action(src, LOCKPICK_MS, { label = 'Crochetage de la serrure...', canCancel = true, anim = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer', flag = 49 } }, function(player)
            return lockedVehicle(player) == vehicle and Joqer.Inventaire.GetCount(player, 'crochet') > 0
        end, function(player)
            local plate = Joqer.PlateOf(vehicle)
            if math.random(100) <= LOCKPICK_BREAK then
                Joqer.Inventaire.RemoveItem(player, 'crochet', 1)
                Joqer.Notify(player, '~o~Le crochet s\'est cassé.')
            end
            if math.random(100) > LOCKPICK_SUCCESS then return Joqer.Notify(player, '~r~La serrure résiste.') end
            SetVehicleDoorsLocked(vehicle, 1)
            Joqer.Notify(player, '~g~Portière ouverte.')
            Joqer.Log('vehicules', '%s : véhicule %s crocheté', player, plate)
            TriggerEvent('joqer:vehicules:lockpicked', player, vehicle, plate)
        end)
    end)
end)
