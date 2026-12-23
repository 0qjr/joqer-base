Joqer.Elements = {}

local Config = JoqerConfig.Elements

local elements = {}
local handlers = {}
local lastUse = {}

local function publicView(element)
    local hidden = Config.Kinds[element.kind].prive
    if not hidden then return element end
    local data = {}
    for key, value in pairs(element.data) do
        if not hidden[key] then data[key] = value end
    end
    return { id = element.id, kind = element.kind, name = element.name, x = element.x, y = element.y, z = element.z, h = element.h, bucket = element.bucket, data = data, enabled = element.enabled }
end

local function cleanField(definition, value)
    local kind, minimum, maximum = definition[3], definition[5], definition[6]
    if kind == 'nombre' then
        value = tonumber(value)
        return value and value == value and math.max(minimum, math.min(maximum, value)) or nil
    elseif kind == 'bascule' then
        return value == true or value == 1 or value == '1'
    elseif kind == 'choix' then
        for _, option in ipairs(minimum) do
            if option == value then return value end
        end
        return nil
    elseif kind == 'couleur' then
        return type(value) == 'string' and value:match('^#%x%x%x%x%x%x$') or nil
    end
    if type(value) ~= 'string' then return nil end
    value = value:gsub('%c', ' '):sub(1, kind == 'texte' and minimum or 300)
    if definition[1] == 'url' and value ~= '' and not value:match('^https://[%w%-%.]+[%w%-%._~:/%?#%[%]@!%$&\'%(%)%*%+,;=%%]*$') then return nil end
    return value
end

local function defaults(kind, given)
    local data = {}
    for _, definition in ipairs(Config.Kinds[kind].champs) do
        local value = given and given[definition[1]]
        if value ~= nil then value = cleanField(definition, value) end
        if value == nil then value = definition[4] end
        data[definition[1]] = value
    end
    return data
end

local function save(element)
    MySQL.update('UPDATE `joqer_elements` SET `name` = ?, `x` = ?, `y` = ?, `z` = ?, `h` = ?, `bucket` = ?, `data` = ?, `enabled` = ? WHERE `id` = ?',
        { element.name, element.x, element.y, element.z, element.h, element.bucket, json.encode(element.data), element.enabled and 1 or 0, element.id })
    TriggerClientEvent('joqer:elements:set', -1, element.id, publicView(element))
end

function Joqer.Elements.Create(kind, name, position, given)
    if not Config.Kinds[kind] then return nil end
    local element = {
        kind = kind, name = name, x = position.x + 0.0, y = position.y + 0.0, z = position.z + 0.0, h = (position.h or 0.0) + 0.0,
        bucket = position.bucket or 0, data = defaults(kind, given), enabled = true
    }
    element.id = MySQL.insert.await('INSERT INTO `joqer_elements` (`kind`, `name`, `x`, `y`, `z`, `h`, `bucket`, `data`) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { kind, name, element.x, element.y, element.z, element.h, element.bucket, json.encode(element.data) })
    if not element.id then return nil end
    elements[element.id] = element
    TriggerClientEvent('joqer:elements:set', -1, element.id, publicView(element))
    return element
end

function Joqer.Elements.Get(id)
    return elements[id]
end

function Joqer.Elements.Of(kind)
    local list = {}
    for _, element in pairs(elements) do
        if element.kind == kind then list[#list + 1] = element end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

function Joqer.Elements.Set(id, key, value)
    local element = elements[id]
    if not element then return false end
    for _, definition in ipairs(Config.Kinds[element.kind].champs) do
        if definition[1] == key then
            local clean = cleanField(definition, value)
            if clean == nil then return false end
            element.data[key] = clean
            save(element)
            return true
        end
    end
    return false
end

function Joqer.Elements.Delete(id)
    if not elements[id] then return end
    elements[id] = nil
    MySQL.update('DELETE FROM `joqer_elements` WHERE `id` = ?', { id })
    TriggerClientEvent('joqer:elements:set', -1, id, nil)
end

function Joqer.Elements.OnUse(kind, fn, distance)
    handlers[kind] = { fn = fn, distance = distance or function() return Config.PorteeUsage end }
end

function Joqer.Elements.InGroups(src, list, duty)
    if type(list) ~= 'string' or list:match('^%s*$') then return true end
    local character = Joqer.GetCharacter(src)
    if not character then return false end
    for word in list:gmatch('[^,]+') do
        word = word:match('^%s*(.-)%s*$'):upper()
        for id, group in pairs(Joqer.Groupes.All()) do
            local member = group.members[character.id]
            if member and (not duty or member.duty) and (tostring(id) == word or (group.name or ''):upper() == word or (group.tag or ''):upper() == word) then return true end
        end
    end
    return false
end

function Joqer.Elements.IsNear(src, element, distance)
    return GetPlayerRoutingBucket(src) == element.bucket and #(GetEntityCoords(GetPlayerPed(src)) - vector3(element.x, element.y, element.z)) <= distance
end

RegisterNetEvent('joqer:elements:use', function(id)
    local src = source
    local element = elements[math.tointeger(tonumber(id)) or -1]
    local handler = element and handlers[element.kind]
    if not handler or not element.enabled or not Joqer.GetCharacter(src) or Joqer.Joueur.IsDead(src) or Player(src).state.menotte then return end
    local now = GetGameTimer()
    if lastUse[src] and now - lastUse[src] < 500 then return end
    lastUse[src] = now
    if Joqer.Elements.IsNear(src, element, handler.distance(element) + 1.5) then handler.fn(src, element) end
end)

AddEventHandler('joqer:core:playerDropped', function(src) lastUse[src] = nil end)

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

local function publicList()
    local list = {}
    for id, element in pairs(elements) do list[id] = publicView(element) end
    return list
end

AddEventHandler('joqer:core:characterLoaded', function(src)
    TriggerClientEvent('joqer:elements:all', src, publicList())
end)

Joqer.RegisterCallback('joqer:elements:staffList', function(src, kind)
    return isStaff(src) and type(kind) == 'string' and Config.Kinds[kind] and Joqer.Elements.Of(kind) or nil
end)

Joqer.RegisterCallback('joqer:elements:create', function(src, kind, name, position, given)
    if not isStaff(src) or type(kind) ~= 'string' or not Config.Kinds[kind] then return nil end
    name = Joqer.CleanText(name, 60)
    if not name then return nil end
    local ped = GetPlayerPed(src)
    local here = GetEntityCoords(ped)
    local at = { x = here.x, y = here.y, z = here.z, h = GetEntityHeading(ped), bucket = GetPlayerRoutingBucket(src) }
    if type(position) == 'table' and tonumber(position.x) and tonumber(position.y) and tonumber(position.z) and #(here - vector3(position.x + 0.0, position.y + 0.0, position.z + 0.0)) < 100.0 then
        at.x, at.y, at.z, at.h = position.x, position.y, position.z, tonumber(position.h) or at.h
    end
    local element = Joqer.Elements.Create(kind, name, at, type(given) == 'table' and given or nil)
    if element then Joqer.Log('elements', '%s : crée %s n°%d (%s)', src, kind, element.id, name) end
    return element
end)

local ACTIONS = {
    champ = function(_, element, key, value) return type(key) == 'string' and Joqer.Elements.Set(element.id, key, value) end,
    nom = function(_, element, name)
        name = Joqer.CleanText(name, 60)
        if not name then return false end
        element.name = name
        save(element)
        return true
    end,
    activer = function(_, element, enabled)
        element.enabled = enabled == true
        save(element)
        return true
    end,
    ici = function(src, element)
        local ped = GetPlayerPed(src)
        local here = GetEntityCoords(ped)
        element.x, element.y, element.z, element.h, element.bucket = here.x, here.y, here.z, GetEntityHeading(ped), GetPlayerRoutingBucket(src)
        save(element)
        return true
    end,
    aller = function(src, element)
        if GetPlayerRoutingBucket(src) ~= element.bucket then SetPlayerRoutingBucket(src, element.bucket) end
        Joqer.Admin.Teleport(src, element.x, element.y, element.z + 0.5)
        return true
    end,
    dupliquer = function(src, element)
        local ped = GetPlayerPed(src)
        local here = GetEntityCoords(ped)
        return Joqer.Elements.Create(element.kind, element.name .. ' (copie)', { x = here.x, y = here.y, z = here.z, h = GetEntityHeading(ped), bucket = GetPlayerRoutingBucket(src) }, element.data) ~= nil
    end,
    supprimer = function(_, element)
        Joqer.Elements.Delete(element.id)
        return true
    end
}

Joqer.RegisterCallback('joqer:elements:action', function(src, action, id, a, b)
    local fn = type(action) == 'string' and ACTIONS[action]
    local element = elements[math.tointeger(tonumber(id)) or -1]
    if not fn or not element or not isStaff(src) then return false end
    local done = fn(src, element, a, b)
    if done and action ~= 'aller' then Joqer.Log('elements', '%s : %s sur %s n°%d %s', src, action, element.kind, element.id, tostring(a or '')) end
    return done == true
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_elements` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `kind` VARCHAR(16) NOT NULL,
        `name` VARCHAR(96) NOT NULL,
        `x` DOUBLE NOT NULL,
        `y` DOUBLE NOT NULL,
        `z` DOUBLE NOT NULL,
        `h` FLOAT NOT NULL DEFAULT 0,
        `bucket` INT NOT NULL DEFAULT 0,
        `data` LONGTEXT NOT NULL,
        `enabled` TINYINT(1) NOT NULL DEFAULT 1,
        PRIMARY KEY (`id`),
        KEY `kind` (`kind`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_elements`') or {}) do
        if Config.Kinds[row.kind] then
            local ok, data = pcall(json.decode, row.data)
            elements[row.id] = { id = row.id, kind = row.kind, name = row.name, x = row.x + 0.0, y = row.y + 0.0, z = row.z + 0.0, h = row.h + 0.0, bucket = row.bucket, data = defaults(row.kind, ok and data or nil), enabled = Joqer.Jobs.Flag(row.enabled) }
        end
    end
    TriggerEvent('joqer:elements:ready')
    TriggerClientEvent('joqer:elements:all', -1, publicList())
end)

local function lockDoors(element, locked)
    local group = element.data.ensemble
    for _, other in ipairs(Joqer.Elements.Of('porte')) do
        if other.id == element.id or (group ~= '' and other.data.ensemble == group) then
            other.data.verrouillee = locked
            save(other)
        end
    end
end

Joqer.Elements.OnUse('porte', function(src, element)
    if not Joqer.Admin.HasBypass(src) and (element.data.groupes:match('^%s*$') or not Joqer.Elements.InGroups(src, element.data.groupes)) then return Joqer.Notify(src, '~r~Vous n\'avez pas la clé.') end
    lockDoors(element, not element.data.verrouillee)
    Joqer.Log('elements', '%s : %s la porte n°%d', src, element.data.verrouillee and 'verrouille' or 'ouvre', element.id)
end, function(element) return element.data.portee end)

AddEventHandler('joqer:portes:crochet', function(src)
    for _, element in ipairs(Joqer.Elements.Of('porte')) do
        if element.data.verrouillee and Joqer.Elements.IsNear(src, element, element.data.portee + 1.0) then
            if not element.data.crochetable then return Joqer.Notify(src, '~r~Cette serrure résiste.') end
            return Joqer.Action(src, 8000, { label = 'Crochetage...', canCancel = true, anim = { dict = 'veh@break_in@0h@p_m_one@', clip = 'low_force_entry_ds', flag = 17 } }, function(player)
                return element.data.verrouillee and Joqer.Inventaire.GetCount(player, 'crochet') > 0 and Joqer.Elements.IsNear(player, element, element.data.portee + 1.5)
            end, function(player)
                Joqer.Inventaire.RemoveItem(player, 'crochet', 1)
                if math.random(100) > 60 then return Joqer.Notify(player, '~r~Le crochet a cassé.') end
                lockDoors(element, false)
                Joqer.Notify(player, '~g~Porte ouverte.')
                Joqer.Log('elements', '%s : crochète la porte n°%d', player, element.id)
            end)
        end
    end
    Joqer.Notify(src, '~r~Rien à crocheter ici.')
end)

AddEventHandler('joqer:portes:explosion', function(position)
    for _, element in ipairs(Joqer.Elements.Of('porte')) do
        if element.data.verrouillee and element.data.crochetable and #(position - vector3(element.x, element.y, element.z)) <= 4.0 then
            lockDoors(element, false)
            Joqer.Log('elements', 'porte n°%d ouverte par une explosion', element.id)
        end
    end
end)

local lootReady = {}

local function parseLoot(text)
    local list = {}
    for name, count, chance in text:gmatch('([%w_]+):(%d+):(%d+)') do
        if JoqerConfig.Items[name] then list[#list + 1] = { name = name, count = tonumber(count), chance = tonumber(chance) } end
    end
    return list
end

Joqer.Elements.OnUse('loot', function(src, element)
    local ready = lootReady[element.id]
    if ready and ready > os.time() then return Joqer.Notify(src, '~o~Il n\'y a plus rien pour l\'instant.') end
    Joqer.Action(src, element.data.duree * 1000, { label = 'Vous fouillez...', canCancel = true, anim = { dict = 'amb@prop_human_bum_bin@base', clip = 'base', flag = 1 } }, function(player)
        return elements[element.id] ~= nil and (lootReady[element.id] or 0) <= os.time() and Joqer.Elements.IsNear(player, element, 4.0)
    end, function(player)
        lootReady[element.id] = os.time() + element.data.delai * 60
        local found = false
        for _, loot in ipairs(parseLoot(element.data.contenu)) do
            if math.random(100) <= loot.chance and Joqer.Inventaire.AddItem(player, loot.name, loot.count) then
                found = true
                Joqer.Log('elements', '%s : trouve %d x %s (loot n°%d)', player, loot.count, loot.name, element.id)
            end
        end
        if not found then Joqer.Notify(player, '~o~Vous n\'avez rien trouvé.') end
    end)
end)

Joqer.RegisterCallback('joqer:elements:cameras', function(src)
    local list = {}
    local police = Joqer.Jobs.Can(src, 'knowledge.police', true) ~= nil or isStaff(src)
    for _, element in ipairs(Joqer.Elements.Of('camera')) do
        local restricted = not element.data.groupes:match('^%s*$')
        if element.enabled and (police or (restricted and Joqer.Elements.InGroups(src, element.data.groupes, true))) then list[#list + 1] = element end
    end
    return list
end)

Joqer.Elements.OnUse('emote', function(src, element)
    TriggerClientEvent('joqer:elements:emote', src, element.id)
end)
