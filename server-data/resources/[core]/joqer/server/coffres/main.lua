Joqer.Coffres = {}

local Config = JoqerConfig.Coffres
local CHECK_MS = 1000

local stashes = {}
local loading = {}
local sessions = {}

local function toInt(value)
    value = tonumber(value)
    return value and math.tointeger(value)
end

local function findSlot(list, slot)
    for index, entry in ipairs(list) do
        if entry.slot == slot then return entry, index end
    end
end

local function weightOf(container)
    local total = 0
    for _, entry in ipairs(container.items) do
        if entry.slot <= container.slots then
            total = total + ((Joqer.Inventaire.Define(entry.name) or {}).weight or 0) * entry.count
        end
    end
    return total
end
Joqer.Coffres.Weight = weightOf

local function freeSlot(container)
    for slot = 1, container.slots do
        if not findSlot(container.items, slot) then return slot end
    end
end

local function cleanItems(raw, slots)
    local items, used = {}, {}
    for _, entry in pairs(type(raw) == 'table' and raw or {}) do
        local slot, count = type(entry) == 'table' and toInt(entry.slot), type(entry) == 'table' and toInt(entry.count)
        if slot and count and count > 0 and slot >= 1 and slot <= slots and not used[slot] and Joqer.Inventaire.Define(entry.name) then
            used[slot] = true
            items[#items + 1] = { slot = slot, name = entry.name, count = count, vars = type(entry.vars) == 'table' and entry.vars or nil }
        end
    end
    return items
end

local function save(stash)
    stash.dirty = false
    if not stash.persistent then return end
    MySQL.update('INSERT INTO `joqer_stashes` (`owner`, `kind`, `label`, `slots`, `max_weight`, `items`) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE `kind` = VALUES(`kind`), `label` = VALUES(`label`), `slots` = VALUES(`slots`), `max_weight` = VALUES(`max_weight`), `items` = VALUES(`items`)', {
        stash.key, stash.kind, stash.label, stash.slots, stash.poids, json.encode(stash.items)
    })
end

local function markDirty(stash)
    if stash.dirty then return end
    stash.dirty = true
    SetTimeout(Config.SauvegardeMs, function()
        if stash.dirty then save(stash) end
    end)
end

local touched = {}

local function saveBagSoon(src)
    if touched[src] then return end
    touched[src] = true
    SetTimeout(Config.SauvegardeMs, function()
        touched[src] = nil
        Joqer.SaveCharacter(src)
    end)
end
Joqer.Coffres.SaveBagSoon = saveBagSoon

function Joqer.Coffres.Load(key, options)
    while loading[key] do Citizen.Await(loading[key]) end
    local stash = stashes[key]
    if stash then
        stash.label = options.label or stash.label
        stash.poids = options.poids or stash.poids
        stash.slots = math.max(stash.slots, options.slots or 0)
        return stash
    end
    local pending = promise.new()
    loading[key] = pending
    local slots = options.slots or Config.Marqueur.slots
    local persistent = options.persistent ~= false
    local row = persistent and MySQL.single.await('SELECT `label`, `items` FROM `joqer_stashes` WHERE `owner` = ?', { key }) or nil
    stash = {
        key = key,
        kind = options.kind or 'coffre',
        label = options.label or row and row.label or 'Coffre',
        slots = slots,
        poids = options.poids or Config.Marqueur.poids,
        items = cleanItems(row and json.decode(row.items or '[]'), slots),
        persistent = persistent,
        dirty = false,
        viewers = {}
    }
    stashes[key] = stash
    loading[key] = nil
    pending:resolve(true)
    return stash
end

function Joqer.Coffres.Exists(key)
    return stashes[key] ~= nil or MySQL.scalar.await('SELECT 1 FROM `joqer_stashes` WHERE `owner` = ?', { key }) ~= nil
end

local function bagOf(target)
    local items = Joqer.Inventaire.Get(target)
    if not items then return nil end
    return { items = items, slots = JoqerConfig.Inventaire.Slots, poids = Joqer.Inventaire.WeightLimit(Joqer.GetCharacter(target)), label = 'Sac' }
end

local function containerOf(session)
    if session.target then return bagOf(session.target) end
    return session.stash
end

local function push(src, opening)
    local session = sessions[src]
    local container = session and containerOf(session)
    if not container then return end
    local items = {}
    for _, entry in ipairs(container.items) do
        if entry.slot <= container.slots then items[#items + 1] = entry end
    end
    TriggerClientEvent(opening and 'joqer:coffres:open' or 'joqer:coffres:update', src, {
        owner = session.key,
        title = session.label or container.label,
        slots = container.slots,
        maxWeight = container.poids,
        items = items,
        readOnly = session.readOnly
    })
end

local function pushViewers(session, except)
    for id, other in pairs(sessions) do
        if id ~= except and other.key == session.key then push(id) end
    end
end

function Joqer.Coffres.Close(src, silent)
    local session = sessions[src]
    if not session then return end
    sessions[src] = nil
    if session.stash then
        session.stash.viewers[src] = nil
        if session.stash.dirty and not next(session.stash.viewers) then save(session.stash) end
    end
    if session.onClose then session.onClose(src) end
    if not silent then TriggerClientEvent('joqer:coffres:close', src) end
end

local function start(src, session)
    Joqer.Coffres.Close(src, true)
    sessions[src] = session
    if session.stash then session.stash.viewers[src] = true end
    push(src, true)
end

function Joqer.Coffres.Open(src, key, options)
    if not Joqer.GetCharacter(src) or Joqer.Joueur.IsDead(src) then return false end
    local stash = Joqer.Coffres.Load(key, options)
    if not Joqer.GetCharacter(src) or not options.check(src) then return false end
    start(src, { key = key, stash = stash, label = options.label, check = options.check, filter = options.filter, readOnly = options.readOnly, onClose = options.onClose })
    Joqer.Log('coffres', '%s : ouvre %s', src, key)
    return true
end

function Joqer.Coffres.OpenBag(src, target, options)
    local character = Joqer.GetCharacter(target)
    if not character or not Joqer.GetCharacter(src) or src == target or not options.check(src) then return false end
    start(src, { key = 'sac-' .. character.id, target = target, charId = character.id, label = options.label or 'Fouille', check = options.check, readOnly = options.readOnly, onClose = options.onClose, filter = options.filter })
    Joqer.Log('coffres', '%s : ouvre le sac du personnage #%d', src, character.id)
    return true
end

local function transfer(from, fromSlot, to, toSlot, quantity)
    if fromSlot < 1 or fromSlot > from.slots then return false end
    local entry, index = findSlot(from.items, fromSlot)
    if not entry then return false end
    local amount = toInt(quantity)
    if not amount or amount < 1 or amount > entry.count then amount = entry.count end
    local weight = (Joqer.Inventaire.Define(entry.name) or {}).weight or 0
    local unique = Joqer.Inventaire.IsUnique(entry.name)
    if not toSlot then
        if not unique then
            for _, other in ipairs(to.items) do
                if other ~= entry and other.slot <= to.slots and other.name == entry.name and Joqer.Inventaire.SameVars(other.vars, entry.vars) then
                    toSlot = other.slot
                    break
                end
            end
        end
        toSlot = toSlot or freeSlot(to)
        if not toSlot then return false, 'Plus de place.' end
    end
    if toSlot < 1 or toSlot > to.slots or (from == to and fromSlot == toSlot) then return false end
    local other = findSlot(to.items, toSlot)
    local name = entry.name
    if not other or (other.name == entry.name and not unique and Joqer.Inventaire.SameVars(other.vars, entry.vars)) then
        if from ~= to and weightOf(to) + weight * amount > to.poids + 0.001 then return false, 'Trop lourd.' end
        if other then
            other.count = other.count + amount
        elseif amount == entry.count and from == to then
            entry.slot = toSlot
            return true, nil, name, amount
        else
            to.items[#to.items + 1] = { slot = toSlot, name = entry.name, count = amount, vars = Joqer.Inventaire.CopyVars(entry.vars) }
        end
        entry.count = entry.count - amount
        if entry.count <= 0 then table.remove(from.items, index) end
        return true, nil, name, amount
    end
    if amount ~= entry.count then return false end
    if from == to then
        entry.slot, other.slot = toSlot, fromSlot
        return true, nil, name, amount
    end
    local otherWeight = ((Joqer.Inventaire.Define(other.name) or {}).weight or 0) * other.count
    if weightOf(to) - otherWeight + weight * amount > to.poids + 0.001 or weightOf(from) - weight * amount + otherWeight > from.poids + 0.001 then
        return false, 'Trop lourd.'
    end
    local _, otherIndex = findSlot(to.items, toSlot)
    from.items[index], to.items[otherIndex] = other, entry
    entry.slot, other.slot = toSlot, fromSlot
    return true, nil, name, amount
end
Joqer.Coffres.Transfer = transfer

RegisterNetEvent('joqer:coffres:move', function(fromSide, fromSlot, toSide, toSlot, quantity)
    local src = source
    local session = sessions[src]
    local bag = bagOf(src)
    fromSlot, toSlot = toInt(fromSlot), toInt(toSlot)
    if not session or not bag or not fromSlot then return end
    if not session.check(src) or Joqer.Joueur.IsDead(src) then return Joqer.Coffres.Close(src) end
    local container = containerOf(session)
    if not container then return Joqer.Coffres.Close(src) end
    local from = fromSide == 'coffre' and container or fromSide == 'sac' and bag or nil
    local to = toSide == 'coffre' and container or toSide == 'sac' and bag or nil
    if not from or not to then return end
    if session.readOnly and (from == container or to == container) then
        Joqer.Notify(src, '~r~Vous pouvez seulement regarder.')
        return push(src)
    end
    if to == container and from ~= container and session.filter then
        local entry = findSlot(from.items, fromSlot)
        local def = entry and Joqer.Inventaire.Define(entry.name)
        if not def or not session.filter(entry.name, def) then
            Joqer.Notify(src, '~r~Cet objet ne va pas dans ce coffre.')
            return push(src)
        end
    end
    local ok, reason, name, amount = transfer(from, fromSlot, to, toSlot, quantity)
    if not ok then
        if reason then Joqer.Notify(src, '~r~' .. reason) end
    elseif from ~= to then
        local label = (Joqer.Inventaire.Define(name) or {}).label or name
        Joqer.Log('coffres', '%s : %s %dx %s (%s)', src, to == container and 'dépose' or 'prend', amount, label, session.key)
        Joqer.Inventaire.NotifyItem(src, name, to == bag and amount or -amount)
        if session.target then
            Joqer.Inventaire.NotifyItem(session.target, name, to == container and amount or -amount)
            saveBagSoon(session.target)
        end
        saveBagSoon(src)
    end
    if session.stash and (from == container or to == container) then markDirty(session.stash) end
    if session.target then Joqer.Inventaire.Sync(session.target) end
    if from == bag or to == bag then Joqer.Inventaire.Sync(src) end
    push(src)
    pushViewers(session, src)
end)

RegisterNetEvent('joqer:coffres:closed', function()
    Joqer.Coffres.Close(source, true)
end)

CreateThread(function()
    while true do
        Wait(CHECK_MS)
        for src, session in pairs(sessions) do
            if not session.check(src) then
                Joqer.Coffres.Close(src)
            elseif session.target then
                push(src)
            end
        end
    end
end)

AddEventHandler('joqer:core:playerDropped', function(src, player)
    Joqer.Coffres.Close(src, true)
    for id, session in pairs(sessions) do
        if session.target == src then Joqer.Coffres.Close(id) end
    end
end)

function Joqer.Coffres.AddItem(key, options, name, count, vars)
    local def = Joqer.Inventaire.Define(name)
    if not def or count < 1 then return false end
    local stash = Joqer.Coffres.Load(key, options)
    if weightOf(stash) + (def.weight or 0) * count > stash.poids + 0.001 then return false end
    local unique = Joqer.Inventaire.IsUnique(name)
    if not unique then
        for _, entry in ipairs(stash.items) do
            if entry.name == name and Joqer.Inventaire.SameVars(entry.vars, vars) then
                entry.count = entry.count + count
                markDirty(stash)
                pushViewers({ key = key })
                return true
            end
        end
    end
    for _ = 1, unique and count or 1 do
        local slot = freeSlot(stash)
        if not slot then return false end
        stash.items[#stash.items + 1] = { slot = slot, name = name, count = unique and 1 or count, vars = Joqer.Inventaire.Prepare(name, Joqer.Inventaire.CopyVars(vars)) }
    end
    markDirty(stash)
    pushViewers({ key = key })
    return true
end

function Joqer.Coffres.Delete(key)
    for id, session in pairs(sessions) do
        if session.key == key then Joqer.Coffres.Close(id) end
    end
    if stashes[key] then stashes[key].dirty = false end
    stashes[key] = nil
    MySQL.update('DELETE FROM `joqer_stashes` WHERE `owner` = ?', { key })
end

function Joqer.Coffres.Rename(key, newKey, persistent)
    local stash = stashes[key]
    if stashes[newKey] then return end
    if not stash then
        MySQL.update.await('UPDATE IGNORE `joqer_stashes` SET `owner` = ? WHERE `owner` = ?', { newKey, key })
        return
    end
    for id, session in pairs(sessions) do
        if session.key == key then Joqer.Coffres.Close(id) end
    end
    stashes[key] = nil
    stash.key, stash.persistent = newKey, persistent
    stashes[newKey] = stash
    markDirty(stash)
end

function Joqer.Coffres.Empty(key)
    local stash = stashes[key]
    if stash then
        stash.items = {}
        markDirty(stash)
        pushViewers({ key = key })
    else
        MySQL.update('UPDATE `joqer_stashes` SET `items` = \'[]\' WHERE `owner` = ?', { key })
    end
end

function Joqer.Coffres.Get(key)
    if stashes[key] then return stashes[key] end
    local row = MySQL.single.await('SELECT `kind`, `label`, `slots`, `max_weight` FROM `joqer_stashes` WHERE `owner` = ?', { key })
    if not row then return nil end
    return Joqer.Coffres.Load(key, { kind = row.kind, label = row.label, slots = row.slots, poids = tonumber(row.max_weight) })
end

function Joqer.Coffres.Touch(key)
    local stash = stashes[key]
    if not stash then return end
    markDirty(stash)
    pushViewers({ key = key })
end

function Joqer.Coffres.Loaded()
    return stashes
end

function Joqer.Coffres.SaveAll()
    for _, stash in pairs(stashes) do
        if stash.dirty then save(stash) end
    end
end

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then Joqer.Coffres.SaveAll() end
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_stashes` (
        `owner` VARCHAR(64) NOT NULL,
        `kind` VARCHAR(16) NOT NULL DEFAULT 'coffre',
        `label` VARCHAR(64) NOT NULL DEFAULT '',
        `slots` SMALLINT UNSIGNED NOT NULL DEFAULT 40,
        `max_weight` FLOAT NOT NULL DEFAULT 100,
        `items` LONGTEXT NOT NULL,
        `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (`owner`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end)
