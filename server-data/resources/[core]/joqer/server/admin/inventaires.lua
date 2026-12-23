local InventoryConfig = JoqerConfig.Inventaire
local LIST_LIMIT = 50
local CHARACTER_TYPE = 'character'

local function staff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

local function charIdOf(owner)
    return type(owner) == 'string' and math.tointeger(tonumber(owner:match('^character%-(%d+)$'))) or nil
end

local function itemName(name)
    if type(name) ~= 'string' then return nil end
    name = name:lower():gsub('[^%w_]', '')
    return name ~= '' and name or nil
end

local function contains(inventory, name)
    for _, entry in ipairs(inventory or {}) do
        if entry.name == name then return true end
    end
    return false
end

local function entryOf(charId)
    return { owner = ('character-%d'):format(charId), inventoryType = CHARACTER_TYPE, slots = InventoryConfig.Slots, maxWeight = InventoryConfig.MaxWeight }
end

local function onlineOwner(src, owner)
    local player = Joqer.GetPlayerByCharId(charIdOf(owner) or -1)
    if not player or not player.character or player.source == src then return nil end
    return player.source
end

local function purge(src, name)
    local removed = 0
    local online = {}
    for id, player in pairs(Joqer.GetPlayers()) do
        if player.character then
            online[player.character.id] = true
            local count = Joqer.Inventaire.GetCount(id, name)
            if count > 0 and Joqer.Inventaire.RemoveItem(id, name, count) then removed = removed + count end
        end
    end
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `inventory` FROM `joqer_characters` WHERE `inventory` LIKE ?', { ('%%"name":"%s"%%'):format(name) }) or {}) do
        local inventory = not online[row.id] and json.decode(row.inventory or 'null')
        if type(inventory) == 'table' then
            local kept = {}
            for _, entry in ipairs(inventory) do
                if entry.name == name then removed = removed + (tonumber(entry.count) or 0) else kept[#kept + 1] = entry end
            end
            MySQL.update.await('UPDATE `joqer_characters` SET `inventory` = ? WHERE `id` = ?', { json.encode(kept), row.id })
        end
    end
    Joqer.Notify(src, ('%d %s retiré(s) de tous les inventaires.'):format(removed, name))
    Joqer.Log('admin', '%s : \'%s\' purgé de tous les inventaires (%d)', src, name, removed)
end

local function stashEntry(row)
    return { owner = row.owner, inventoryType = 'coffre', slots = row.slots, maxWeight = tonumber(row.max_weight), label = row.label }
end

local function stashKey(text)
    return type(text) == 'string' and #text <= 64 and text:match('^[%w_%-]+$') or nil
end

local function addStashes(list, like, name)
    Joqer.Coffres.SaveAll()
    local rows = MySQL.query.await(('SELECT `owner`, `label`, `slots`, `max_weight` FROM `joqer_stashes` WHERE `%s` LIKE ? ORDER BY `owner` LIMIT %d'):format(like and 'items' or 'owner', LIST_LIMIT), { like or ('%' .. (name or '') .. '%') })
    for _, row in ipairs(rows or {}) do
        if #list < LIST_LIMIT then list[#list + 1] = stashEntry(row) end
    end
end

Joqer.RegisterCallback('joqer:admin:inventaires:list', function(src, filter)
    if not staff(src) then return nil end
    local serial = type(filter) == 'table' and type(filter.serial) == 'string' and filter.serial:upper():match('^[%w%-]+$')
    if serial then
        Joqer.SaveAll()
        local like, found = ('%%"serie":"%s%%'):format(serial), {}
        for _, row in ipairs(MySQL.query.await('SELECT `id` FROM `joqer_characters` WHERE `inventory` LIKE ? ORDER BY `id` LIMIT ' .. LIST_LIMIT, { like }) or {}) do found[#found + 1] = entryOf(row.id) end
        addStashes(found, like)
        return found
    end
    if type(filter) == 'table' and stashKey(filter.stash) then
        local found = {}
        addStashes(found, nil, filter.stash)
        return found
    end
    local charId = charIdOf(filter)
    local item = type(filter) == 'table' and itemName(filter.item)
    if filter ~= nil and not charId and not item then return {} end
    local list, seen = {}, {}
    for _, player in pairs(Joqer.GetPlayers()) do
        local character = player.character
        if character and #list < LIST_LIMIT and (not charId or character.id == charId) and (not item or contains(character.inventory, item)) then
            seen[character.id] = true
            list[#list + 1] = entryOf(character.id)
        end
    end
    local rows
    if charId then
        rows = MySQL.query.await('SELECT `id` FROM `joqer_characters` WHERE `id` = ?', { charId })
    elseif item then
        rows = MySQL.query.await('SELECT `id` FROM `joqer_characters` WHERE `inventory` LIKE ? ORDER BY `id` LIMIT ' .. LIST_LIMIT, { ('%%"name":"%s"%%'):format(item) })
    else
        rows = MySQL.query.await('SELECT `id` FROM `joqer_characters` ORDER BY `id` LIMIT ' .. LIST_LIMIT)
    end
    for _, row in ipairs(rows or {}) do
        if #list >= LIST_LIMIT then break end
        if not seen[row.id] and not Joqer.GetPlayerByCharId(row.id) then list[#list + 1] = entryOf(row.id) end
    end
    if item then addStashes(list, ('%%"name":"%s"%%'):format(item)) end
    table.sort(list, function(a, b) return a.owner < b.owner end)
    return list
end)

Joqer.RegisterCallback('joqer:admin:inventaires:get', function(src, owner)
    if not staff(src) then return nil end
    local charId = charIdOf(owner)
    if not charId then return nil end
    local player = Joqer.GetPlayerByCharId(charId)
    local inventory
    if player and player.character then
        inventory = Joqer.Inventaire.Get(player.source)
    else
        inventory = json.decode(MySQL.scalar.await('SELECT `inventory` FROM `joqer_characters` WHERE `id` = ?', { charId }) or 'null')
        if type(inventory) ~= 'table' then return nil end
    end
    local items = {}
    for _, entry in ipairs(inventory or {}) do
        local slot = math.tointeger(tonumber(entry.slot))
        if slot and slot >= 1 and slot <= InventoryConfig.Slots then
            items[#items + 1] = { slot = slot, name = entry.name, count = entry.count, vars = entry.vars }
        end
    end
    local result = entryOf(charId)
    result.items = items
    result.readOnly = not (player and player.character)
    result.self = player ~= nil and player.source == src
    return result
end)

local ACTIONS = {}

local MARKS = {
    police = function(name)
        local def = Joqer.Inventaire.Define(name)
        return { police = true, serie = def and def.weapon and ('POL-%06X'):format(math.random(0, 0xFFFFFF)) or nil, munitions = def and def.weapon and (def.munitionsDepart or 0) or nil }
    end,
    event = function() return { event = true } end
}

function ACTIONS.give(src, name, quantity, mark)
    name = itemName(name)
    quantity = math.max(1, math.min(JoqerConfig.Admin.MaxGiveItem, math.tointeger(tonumber(quantity)) or 1))
    local vars = name and MARKS[mark] and MARKS[mark](name) or nil
    if not name or not Joqer.Inventaire.AddItem(src, name, quantity, vars) then
        return Joqer.Notify(src, ('~r~Échec : objet \'%s\' inconnu ou sac plein.'):format(tostring(name)))
    end
    Joqer.Log('admin', '%s : give %dx %s (menu inventaires%s)', src, quantity, name, vars and ', objet ' .. mark or '')
end

function ACTIONS.trash(src)
    local key = ('poubelle-staff-%d'):format(src)
    Joqer.Coffres.Open(src, key, { label = 'Poubelle (vidée à la fermeture)', slots = JoqerConfig.Coffres.Poubelle.slots, poids = JoqerConfig.Coffres.Poubelle.poids, persistent = false, check = staff, onClose = function()
        local stash = Joqer.Coffres.Loaded()[key]
        for _, entry in ipairs(stash and stash.items or {}) do Joqer.Log('admin', '%s : %dx %s jeté(s) à la poubelle', src, entry.count, entry.name) end
        Joqer.Coffres.Empty(key)
    end })
end

function ACTIONS.openStash(src, key)
    key = stashKey(key)
    local stash = key and Joqer.Coffres.Get(key)
    if not stash then return Joqer.Notify(src, '~r~Coffre introuvable.') end
    Joqer.Coffres.Open(src, key, { kind = stash.kind, label = stash.label, slots = stash.slots, poids = stash.poids, check = staff })
end

function ACTIONS.take(src, owner, slot, quantity)
    local target = onlineOwner(src, owner)
    if not target then return end
    local name, amount, vars = Joqer.Inventaire.TakeSlot(target, slot, quantity)
    if not name then return end
    if not Joqer.Inventaire.AddItem(src, name, amount, vars) then
        Joqer.Inventaire.AddItem(target, name, amount, vars)
        return Joqer.Notify(src, 'Sac plein.', 'error')
    end
    Joqer.Log('admin', '%s : retire %dx %s de %s', src, amount, name, owner)
end

function ACTIONS.put(src, owner, slot, quantity)
    local target = onlineOwner(src, owner)
    if not target then return end
    local name, amount, vars = Joqer.Inventaire.TakeSlot(src, slot, quantity)
    if not name then return end
    if not Joqer.Inventaire.AddItem(target, name, amount, vars) then
        Joqer.Inventaire.AddItem(src, name, amount, vars)
        return Joqer.Notify(src, 'Le sac de la cible est plein.', 'error')
    end
    Joqer.Log('admin', '%s : dépose %dx %s dans %s', src, amount, name, owner)
end

function ACTIONS.remove(src, owner, slot, quantity)
    local target = onlineOwner(src, owner)
    if not target then return end
    local name, amount = Joqer.Inventaire.TakeSlot(target, slot, quantity)
    if name then Joqer.Log('admin', '%s : supprime %dx %s de %s', src, amount, name, owner) end
end

function ACTIONS.teleport(src, owner)
    local player = Joqer.GetPlayerByCharId(charIdOf(owner) or -1)
    if not player or not player.character then
        return Joqer.Notify(src, '~r~Position de cet inventaire inconnue.')
    end
    local coords = GetEntityCoords(GetPlayerPed(player.source))
    Joqer.Admin.Teleport(src, coords.x, coords.y, coords.z)
end

function ACTIONS.requestPurge(src, name)
    name = itemName(name)
    if not name then return end
    if Joqer.HasGroup(src, 'owner') then return purge(src, name) end
    local player = Joqer.GetPlayer(src)
    local asked = 0
    for id in pairs(Joqer.GetPlayers()) do
        if id ~= src and Joqer.HasGroup(id, 'owner') then
            TriggerClientEvent('joqer:admin:requestItemPurgeApproval', id, player and player.name or tostring(src), name)
            asked = asked + 1
        end
    end
    if asked == 0 then return purge(src, name) end
    Joqer.Notify(src, ('~o~Suppression de %s soumise à %d owner(s).'):format(name, asked))
    Joqer.Log('admin', '%s : purge de \'%s\' soumise à validation', src, name)
end

Joqer.RegisterCallback('joqer:admin:inventaires:action', function(src, action, ...)
    local run = type(action) == 'string' and ACTIONS[action]
    if not run or not staff(src) then return false end
    run(src, ...)
    return true
end)

Joqer.RegisterCallback('joqer:admin:inventaires:item', function(src, name)
    name = staff(src) and itemName(name)
    if not name or not Joqer.Inventaire.Define(name) then return nil end
    Joqer.SaveAll()
    Joqer.Coffres.SaveAll()
    local like, bags, stashes, total = ('%%"name":"%s"%%'):format(name), 0, 0, 0
    local function count(text)
        local ok, items = pcall(json.decode, text)
        local found = false
        for _, entry in ipairs(ok and type(items) == 'table' and items or {}) do
            if entry.name == name then found, total = true, total + (tonumber(entry.count) or 0) end
        end
        return found
    end
    for _, row in ipairs(MySQL.query.await('SELECT `inventory` FROM `joqer_characters` WHERE `inventory` LIKE ?', { like }) or {}) do if count(row.inventory) then bags = bags + 1 end end
    for _, row in ipairs(MySQL.query.await('SELECT `items` FROM `joqer_stashes` WHERE `items` LIKE ?', { like }) or {}) do if count(row.items) then stashes = stashes + 1 end end
    return { bags = bags, stashes = stashes, total = total }
end)

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    local removed = 0
    for index = #(character.inventory or {}), 1, -1 do
        local entry = character.inventory[index]
        if type(entry.vars) == 'table' and entry.vars.event then
            table.remove(character.inventory, index)
            removed = removed + 1
        end
    end
    if removed > 0 then
        Joqer.Inventaire.Sync(src)
        Joqer.Log('inventaire', '%s : %d objet(s) d\'évènement retiré(s)', src, removed)
    end
end)

RegisterNetEvent('joqer:admin:inventaires:purge', function(name)
    local src = source
    name = itemName(name)
    if not name or not Joqer.HasGroup(src, 'owner') then return end
    purge(src, name)
end)
