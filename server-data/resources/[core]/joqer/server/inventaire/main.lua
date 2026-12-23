Joqer.Inventaire = Joqer.Inventaire or {}

local Config = JoqerConfig.Inventaire
local SLOTS = Config.Slots
local CLOTHES = Config.Clothes
local OUTFIT_SLOT = SLOTS + 1
local lastUse = {}
local actions = {}
local dressing = {}

local function toInt(value)
    value = tonumber(value)
    return value and math.tointeger(value)
end

local function itemDef(name)
    return type(name) == 'string' and JoqerConfig.Items and JoqerConfig.Items[name] or nil
end

local function isClothes(name)
    local def = itemDef(name)
    return def ~= nil and def.clothes == true
end

local function copyVars(vars)
    if type(vars) ~= 'table' then return nil end
    return json.decode(json.encode(vars))
end

local function isUnique(name)
    local def = itemDef(name)
    return def ~= nil and (def.clothes == true or def.unique == true)
end

local function sameVars(a, b)
    if type(a) ~= 'table' then a = nil end
    if type(b) ~= 'table' then b = nil end
    if a == nil or b == nil then return next(a or b or {}) == nil end
    for key, value in pairs(a) do
        local other = b[key]
        if type(value) == 'table' or type(other) == 'table' then
            if type(value) ~= type(other) or not sameVars(value, other) then return false end
        elseif value ~= other then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

local function inBag(slot)
    return slot >= 1 and slot <= SLOTS
end

local function wornIndex(slot)
    local k = slot - SLOTS
    if k >= 1 and k <= #CLOTHES then return k end
end

local function clothesIndexFor(name)
    for k, entry in ipairs(CLOTHES) do
        if entry.item == name then return k end
    end
end

local function clothesIndexForCategory(category)
    for k, entry in ipairs(CLOTHES) do
        if entry.category == category then return k end
    end
end

local function getInventory(src)
    local character = Joqer.GetCharacter(src)
    return character and character.inventory
end

local function findSlot(inventory, slot)
    for _, entry in ipairs(inventory) do
        if entry.slot == slot then return entry end
    end
end

local function removeEntry(inventory, entry)
    for i, other in ipairs(inventory) do
        if other == entry then
            table.remove(inventory, i)
            return
        end
    end
end

local function totalWeight(inventory)
    local total = 0
    for _, entry in ipairs(inventory) do
        if inBag(entry.slot) then
            total = total + (itemDef(entry.name).weight or 0) * entry.count
        end
    end
    return total
end

local function freeSlot(inventory)
    for slot = 1, SLOTS do
        if not findSlot(inventory, slot) then return slot end
    end
end

local function takeFromSlot(inventory, entry, count)
    entry.count = entry.count - count
    if entry.count <= 0 then removeEntry(inventory, entry) end
end

local function addEntry(inventory, name, count, vars)
    if not isUnique(name) then
        for _, entry in ipairs(inventory) do
            if entry.name == name and inBag(entry.slot) and sameVars(entry.vars, vars) then
                entry.count = entry.count + count
                return true
            end
        end
        local slot = freeSlot(inventory)
        if not slot then return false end
        inventory[#inventory + 1] = { slot = slot, name = name, count = count, vars = copyVars(vars) }
        return true
    end
    local slots = {}
    for slot = 1, SLOTS do
        if #slots == count then break end
        if not findSlot(inventory, slot) then slots[#slots + 1] = slot end
    end
    if #slots < count then return false end
    for _, slot in ipairs(slots) do
        inventory[#inventory + 1] = { slot = slot, name = name, count = 1, vars = Joqer.Inventaire.Prepare(name, copyVars(vars)) }
    end
    return true
end

local function isMarked(entry)
    return entry.vars ~= nil and (entry.vars.police ~= nil or entry.vars.event ~= nil)
end

function Joqer.Inventaire.Prepare(name, vars)
    local def = itemDef(name)
    if not def or not def.weapon or (vars and vars.serie) then return vars end
    vars = vars or {}
    vars.serie = ('%06X-%04X'):format(math.random(0, 0xFFFFFF), os.time() % 0x10000)
    vars.munitions = vars.munitions or def.munitionsDepart or 0
    return vars
end

local function sync(src)
    TriggerClientEvent('joqer:inventaire:update', src, getInventory(src) or {})
end

local function notifyItem(src, name, quantity)
    if quantity ~= 0 then TriggerClientEvent('joqer:inventaire:itemNotification', src, name, quantity) end
end

function Joqer.Inventaire.GetCount(src, name, clean)
    local total = 0
    for _, entry in ipairs(getInventory(src) or {}) do
        if entry.name == name and inBag(entry.slot) and not (clean and isMarked(entry)) then total = total + entry.count end
    end
    return total
end

function Joqer.Inventaire.WeightLimit(character)
    return character and character.meta and character.meta.grandSac and Config.GrandInventaire or Config.MaxWeight
end

function Joqer.Inventaire.AddItem(src, name, count, vars)
    local def = itemDef(name)
    local inventory = getInventory(src)
    count = toInt(count)
    if not def or not inventory or not count or count < 1 then return false end
    if totalWeight(inventory) + (def.weight or 0) * count > Joqer.Inventaire.WeightLimit(Joqer.GetCharacter(src)) then return false end
    if not addEntry(inventory, name, count, vars) then return false end
    sync(src)
    notifyItem(src, name, count)
    return true
end

function Joqer.Inventaire.AddItemToCharacter(charId, name, count)
    local player = Joqer.GetPlayerByCharId(charId)
    if player and player.character then return Joqer.Inventaire.AddItem(player.source, name, count) end
    local def = itemDef(name)
    count = toInt(count)
    if not def or not count or count < 1 then return false end
    local inventory = json.decode(MySQL.scalar.await('SELECT `inventory` FROM `joqer_characters` WHERE `id` = ?', { charId }) or 'null')
    if type(inventory) ~= 'table' then return false end
    if totalWeight(inventory) + (def.weight or 0) * count > Config.MaxWeight then return false end
    if not addEntry(inventory, name, count) then return false end
    return MySQL.update.await('UPDATE `joqer_characters` SET `inventory` = ? WHERE `id` = ?', { json.encode(inventory), charId }) > 0
end

function Joqer.Inventaire.RemoveItem(src, name, count, clean)
    local inventory = getInventory(src)
    count = toInt(count)
    if not inventory or not count or count < 1 or Joqer.Inventaire.GetCount(src, name, clean) < count then return false end
    local removed = count
    for i = #inventory, 1, -1 do
        local entry = inventory[i]
        if count == 0 then break end
        if entry.name == name and inBag(entry.slot) and not (clean and isMarked(entry)) then
            local taken = math.min(entry.count, count)
            count = count - taken
            takeFromSlot(inventory, entry, taken)
        end
    end
    sync(src)
    notifyItem(src, name, -removed)
    return true
end

local function amountFor(entry, quantity)
    local amount = toInt(quantity)
    if not amount or amount < 1 or amount > entry.count then return entry.count end
    return amount
end

local function modelOf(character)
    local appearance = type(character.appearance) == 'table' and character.appearance or {}
    return appearance.model or JoqerConfig.Joueur.Models[character.sex] or JoqerConfig.Joueur.Models.m
end

local function skinOf(character)
    local appearance = type(character.appearance) == 'table' and character.appearance
    return appearance and type(appearance.skin) == 'table' and appearance.skin or nil
end

local function isNaked(model, category, id)
    if Config.ClothesProps[category] then return id < 0 end
    return id == ((Config.NakedComponents[model] or {})[category] or 0)
end

local function pieceOf(skin, category)
    if Config.ClothesProps[category] then
        local prop = type(skin.props) == 'table' and skin.props[category]
        local id = type(prop) == 'table' and toInt(prop.pid)
        if id and id >= 0 then return id, toInt(prop.tex) or 0 end
        return nil, 0
    end
    local drawable = type(skin.drawables) == 'table' and skin.drawables[category]
    local id = type(drawable) == 'table' and toInt(drawable.did)
    if id then return id, toInt(drawable.tex) or 0 end
    return nil, 0
end

local function setPiece(skin, category, id, tex)
    if Config.ClothesProps[category] then
        skin.props = type(skin.props) == 'table' and skin.props or {}
        skin.props[category] = { pid = id, tex = tex }
    else
        skin.drawables = type(skin.drawables) == 'table' and skin.drawables or {}
        skin.drawables[category] = { did = id, tex = tex }
    end
end

local function strip(skin, category, model)
    if Config.ClothesProps[category] then
        setPiece(skin, category, -1, -1)
    else
        setPiece(skin, category, (Config.NakedComponents[model] or {})[category] or 0, 0)
    end
end

local function seedClothes(character)
    local skin = skinOf(character)
    if not skin then return end
    for _, entry in ipairs(character.inventory) do
        if wornIndex(entry.slot) then return end
    end
    local model = modelOf(character)
    for k, slot in ipairs(CLOTHES) do
        if slot.category then
            local id, tex = pieceOf(skin, slot.category)
            if id and not isNaked(model, slot.category, id) then
                character.inventory[#character.inventory + 1] = {
                    slot = SLOTS + k,
                    name = slot.item,
                    count = 1,
                    vars = { pedModel = model, clothes = { [slot.category] = { id = id, tex = tex } } }
                }
            end
        end
    end
end

local function applyClothes(src)
    local character = Joqer.GetCharacter(src)
    local skin = character and skinOf(character)
    if not skin then return end
    local model = modelOf(character)
    for _, slot in ipairs(CLOTHES) do
        if slot.category then strip(skin, slot.category, model) end
    end
    strip(skin, 'decals', model)
    local order = {}
    for k in ipairs(CLOTHES) do order[#order + 1] = k end
    table.sort(order, function(a, b) return (CLOTHES[a].priority or 0) > (CLOTHES[b].priority or 0) end)
    for _, k in ipairs(order) do
        local entry = findSlot(character.inventory, SLOTS + k)
        local worn = entry and type(entry.vars) == 'table' and entry.vars.clothes
        if type(worn) == 'table' then
            for category, value in pairs(worn) do
                if type(value) == 'table' then setPiece(skin, category, toInt(value.id) or 0, toInt(value.tex) or 0) end
            end
        end
    end
    TriggerClientEvent('joqer:inventaire:skin', src, skin)
end

local function dressUp(src, k)
    local duration = CLOTHES[k] and CLOTHES[k].category and Config.DressPieceMs or Config.DressOutfitMs
    local stamp = (dressing[src] or 0) + 1
    dressing[src] = stamp
    TriggerClientEvent('joqer:inventaire:dress', src, duration)
    SetTimeout(duration, function()
        if dressing[src] ~= stamp or not Joqer.GetCharacter(src) then return end
        dressing[src] = nil
        applyClothes(src)
    end)
end

local function wornAsOutfit(inventory)
    local clothes, entries, model = {}, {}, nil
    local label, name, outfitId, mixed = nil, nil, nil, false
    for k, slot in ipairs(CLOTHES) do
        local entry = slot.category and findSlot(inventory, SLOTS + k)
        local vars = entry and type(entry.vars) == 'table' and entry.vars
        if vars and not vars.lockedCloth and type(vars.clothes) == 'table' then
            for category, value in pairs(vars.clothes) do clothes[category] = value end
            model = model or vars.pedModel
            if #entries == 0 then
                label, name, outfitId = vars.outfitLabel, vars.outfitName, vars.outfitId
            elseif vars.outfitLabel ~= label then
                mixed = true
            end
            entries[#entries + 1] = entry
        end
    end
    if #entries == 0 then return nil, entries end
    local vars = { pedModel = model, clothes = clothes, fromPieces = true }
    if label and not mixed then
        vars.formatname, vars.name, vars.clotheId = label, name, outfitId
    end
    return { slot = OUTFIT_SLOT, name = CLOTHES[1].item, count = 1, vars = vars }, entries
end

local function materializeOutfit(inventory)
    if findSlot(inventory, OUTFIT_SLOT) then return end
    local outfit, entries = wornAsOutfit(inventory)
    if not outfit then return end
    for _, entry in ipairs(entries) do removeEntry(inventory, entry) end
    inventory[#inventory + 1] = outfit
end

local function wearOutfit(inventory, outfit, previous, fallbackModel)
    local worn = type(outfit.vars) == 'table' and outfit.vars.clothes
    if type(worn) ~= 'table' then return end
    local model = outfit.vars.pedModel or fallbackModel
    local label, name, outfitId = outfit.vars.formatname, outfit.vars.name, outfit.vars.clotheId
    local removed = {}
    for k, slot in ipairs(CLOTHES) do
        local entry = slot.category and findSlot(inventory, SLOTS + k)
        if entry and not (type(entry.vars) == 'table' and entry.vars.lockedCloth) then
            if type(entry.vars) == 'table' and type(entry.vars.clothes) == 'table' then
                for category, value in pairs(entry.vars.clothes) do removed[category] = value end
            end
            removeEntry(inventory, entry)
        end
    end
    local spare, loose = {}, {}
    for category, value in pairs(worn) do
        if type(value) == 'table' then
            local k = clothesIndexForCategory(category)
            local id, tex = toInt(value.id) or 0, toInt(value.tex) or 0
            if not k then
                loose[category] = { id = id, tex = tex }
            elseif findSlot(inventory, SLOTS + k) then
                spare[category] = value
            elseif Config.ClothesProps[category] or not isNaked(model, category, id) then
                inventory[#inventory + 1] = {
                    slot = SLOTS + k,
                    name = CLOTHES[k].item,
                    count = 1,
                    vars = { pedModel = model, clothes = { [category] = { id = id, tex = tex } }, outfitLabel = label, outfitName = name, outfitId = outfitId }
                }
            end
        end
    end
    local jacket = findSlot(inventory, SLOTS + (clothesIndexForCategory('jackets') or 0))
    for category, value in pairs(loose) do
        if jacket and type(jacket.vars) == 'table' and type(jacket.vars.clothes) == 'table' and not jacket.vars.lockedCloth then
            jacket.vars.clothes[category] = value
        else
            spare[category] = value
        end
    end
    removeEntry(inventory, outfit)
    for category, value in pairs(spare) do
        if removed[category] == nil then removed[category] = value end
    end
    if not next(removed) then return end
    if previous and previous.name == CLOTHES[1].item and type(previous.vars) == 'table' then
        previous.vars.clothes = type(previous.vars.clothes) == 'table' and previous.vars.clothes or {}
        for category, value in pairs(removed) do previous.vars.clothes[category] = value end
        return
    end
    addEntry(inventory, CLOTHES[1].item, 1, { pedModel = model, clothes = removed })
end

local function respreadOutfit(src, inventory)
    local outfit = findSlot(inventory, OUTFIT_SLOT)
    if outfit and type(outfit.vars) == 'table' and outfit.vars.fromPieces then
        wearOutfit(inventory, outfit, nil, modelOf(Joqer.GetCharacter(src)))
    end
end

local function slotAccepts(slot, entry)
    local k = wornIndex(slot)
    if not k then return inBag(slot) end
    return entry.name == CLOTHES[k].item and type(entry.vars) == 'table' and type(entry.vars.clothes) == 'table'
end

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    local clean, used = {}, {}
    for _, entry in pairs(type(character.inventory) == 'table' and character.inventory or {}) do
        if type(entry) == 'table' then
            local slot, count = toInt(entry.slot), toInt(entry.count)
            if slot and count and count > 0 and not used[slot] and itemDef(entry.name)
                and (inBag(slot) or (wornIndex(slot) and slotAccepts(slot, entry))) then
                used[slot] = true
                clean[#clean + 1] = { slot = slot, name = entry.name, count = count, vars = type(entry.vars) == 'table' and entry.vars or nil }
            end
        end
    end
    character.inventory = clean
    seedClothes(character)
    sync(src)
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    lastUse[src] = nil
    dressing[src] = nil
end)

local function move(src, fromSlot, toSlot, quantity)
    local inventory = getInventory(src)
    if fromSlot == OUTFIT_SLOT then materializeOutfit(inventory) end
    local from = findSlot(inventory, fromSlot)
    if not from or not slotAccepts(toSlot, from) then return end
    local amount = amountFor(from, quantity)
    local to = findSlot(inventory, toSlot)
    if not to then
        if amount == from.count then
            from.slot = toSlot
        elseif inBag(toSlot) then
            from.count = from.count - amount
            inventory[#inventory + 1] = { slot = toSlot, name = from.name, count = amount, vars = copyVars(from.vars) }
        else
            return
        end
    elseif to.name == from.name and not isUnique(from.name) and inBag(toSlot) and sameVars(to.vars, from.vars) then
        to.count = to.count + amount
        takeFromSlot(inventory, from, amount)
    elseif amount == from.count and slotAccepts(fromSlot, to) then
        from.slot, to.slot = toSlot, fromSlot
    else
        return
    end
    if toSlot == OUTFIT_SLOT then
        wearOutfit(inventory, from, findSlot(inventory, fromSlot), modelOf(Joqer.GetCharacter(src)))
    end
    local k = wornIndex(toSlot) or wornIndex(fromSlot)
    if k then dressUp(src, k) end
end

RegisterNetEvent('joqer:inventaire:move', function(fromSlot, toSlot, quantity)
    local src = source
    local inventory = getInventory(src)
    fromSlot, toSlot = toInt(fromSlot), toInt(toSlot)
    if inventory and fromSlot and toSlot and fromSlot ~= toSlot and not Joqer.Joueur.IsDead(src) then
        move(src, fromSlot, toSlot, quantity)
        respreadOutfit(src, inventory)
    end
    sync(src)
end)

RegisterNetEvent('joqer:inventaire:equip', function(slot)
    local src = source
    local inventory = getInventory(src)
    slot = toInt(slot)
    if not inventory or not slot or Joqer.Joueur.IsDead(src) then return sync(src) end
    local k = wornIndex(slot)
    if k then
        if slot == OUTFIT_SLOT then materializeOutfit(inventory) end
        local entry, free = findSlot(inventory, slot), freeSlot(inventory)
        if entry and not free then
            Joqer.Notify(src, 'Sac plein.', 'error')
        elseif entry then
            entry.slot = free
            dressUp(src, k)
        end
        respreadOutfit(src, inventory)
        return sync(src)
    end
    local entry = inBag(slot) and findSlot(inventory, slot)
    k = entry and clothesIndexFor(entry.name)
    if k and slotAccepts(SLOTS + k, entry) then
        local previous = findSlot(inventory, SLOTS + k)
        entry.slot = SLOTS + k
        if previous then previous.slot = slot end
        if SLOTS + k == OUTFIT_SLOT then wearOutfit(inventory, entry, previous, modelOf(Joqer.GetCharacter(src))) end
        dressUp(src, k)
    end
    sync(src)
end)

RegisterNetEvent('joqer:inventaire:merge', function(slot)
    local src = source
    local inventory = getInventory(src)
    slot = toInt(slot)
    local entry = inventory and slot and inBag(slot) and findSlot(inventory, slot)
    if entry and not isUnique(entry.name) then
        for i = #inventory, 1, -1 do
            local other = inventory[i]
            if other ~= entry and other.name == entry.name and inBag(other.slot) and sameVars(other.vars, entry.vars) then
                entry.count = entry.count + other.count
                table.remove(inventory, i)
            end
        end
    end
    sync(src)
end)

RegisterNetEvent('joqer:inventaire:rename', function(slot, name)
    local src = source
    local inventory = getInventory(src)
    slot = toInt(slot)
    local entry = inventory and slot and findSlot(inventory, slot)
    if entry then
        local clean = tostring(name or ''):gsub('[%c~<>]', ''):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, Config.NameMaxLength)
        entry.vars = type(entry.vars) == 'table' and entry.vars or {}
        entry.vars.formatname = clean ~= '' and clean ~= itemDef(entry.name).label and clean or nil
        if next(entry.vars) == nil then entry.vars = nil end
    end
    sync(src)
end)

RegisterNetEvent('joqer:inventaire:lock', function(slot)
    local src = source
    local inventory = getInventory(src)
    slot = toInt(slot)
    local k = slot and wornIndex(slot)
    local entry = inventory and k and CLOTHES[k].canBeLocked and findSlot(inventory, slot)
    if entry then
        entry.vars = type(entry.vars) == 'table' and entry.vars or {}
        entry.vars.lockedCloth = not entry.vars.lockedCloth or nil
    end
    sync(src)
end)

function Joqer.Inventaire.RegisterAction(ref, fn)
    actions[ref] = fn
end

RegisterNetEvent('joqer:inventaire:use', function(slot)
    local src = source
    local inventory = getInventory(src)
    slot = toInt(slot)
    local entry = inventory and slot and inBag(slot) and findSlot(inventory, slot)
    local def = entry and itemDef(entry.name)
    local now = GetGameTimer()
    if def and def.action and actions[def.action] and not Joqer.Joueur.IsDead(src) then actions[def.action](src, entry) end
    if def and not def.action and not Joqer.Joueur.IsDead(src) then TriggerEvent('joqer:inventaire:used', src, entry.name) end
    if def and (def.hunger or def.thirst) and not Joqer.Joueur.IsDead(src) and now - (lastUse[src] or 0) >= Config.UseDurationMs // 2 then
        lastUse[src] = now
        takeFromSlot(inventory, entry, 1)
        Joqer.Joueur.AddNeed(src, 'hunger', def.hunger or 0)
        Joqer.Joueur.AddNeed(src, 'thirst', def.thirst or 0)
        notifyItem(src, entry.name, -1)
        TriggerEvent('joqer:inventaire:consumed', src, entry.name, def)
        Joqer.Notify(src, ('Vous avez consommé : %s.'):format(def.label), 'success')
    end
    sync(src)
end)

RegisterNetEvent('joqer:inventaire:drop', function(slot, quantity)
    local src = source
    local inventory = not Joqer.Joueur.IsDead(src) and getInventory(src)
    slot = toInt(slot)
    if inventory and slot == OUTFIT_SLOT then materializeOutfit(inventory) end
    local entry = inventory and slot and findSlot(inventory, slot)
    if entry then
        local amount = amountFor(entry, quantity)
        takeFromSlot(inventory, entry, amount)
        local k = wornIndex(slot)
        if k then dressUp(src, k) end
        Joqer.Notify(src, ('Vous avez jeté %dx %s.'):format(amount, entry.vars and entry.vars.formatname or itemDef(entry.name).label), 'info')
    end
    sync(src)
end)

RegisterNetEvent('joqer:inventaire:give', function(target, slot, quantity)
    local src = source
    local inventory = not Joqer.Joueur.IsDead(src) and getInventory(src)
    target, slot = toInt(target), toInt(slot)
    local targetInventory = target and target ~= src and getInventory(target)
    if not inventory or not slot or not targetInventory then
        Joqer.Notify(src, 'Cible invalide pour le don.', 'error')
        return sync(src)
    end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > Config.GiveDistance then
        Joqer.Notify(src, 'Cible trop loin pour le don.', 'error')
        return sync(src)
    end
    if slot == OUTFIT_SLOT then materializeOutfit(inventory) end
    local entry = findSlot(inventory, slot)
    if not entry then
        respreadOutfit(src, inventory)
        return sync(src)
    end
    local amount = amountFor(entry, quantity)
    if not Joqer.Inventaire.AddItem(target, entry.name, amount, entry.vars) then
        Joqer.Notify(src, 'Le sac de la cible est plein.', 'error')
        respreadOutfit(src, inventory)
        return sync(src)
    end
    takeFromSlot(inventory, entry, amount)
    notifyItem(src, entry.name, -amount)
    if wornIndex(slot) then applyClothes(src) end
    local label = entry.vars and entry.vars.formatname or itemDef(entry.name).label
    Joqer.Notify(target, ('Quelqu\'un vous donne %s x%d'):format(label, amount), 'success')
    sync(src)
end)

Joqer.Inventaire.Get = getInventory
Joqer.Inventaire.Sync = sync
Joqer.Inventaire.Define = itemDef
Joqer.Inventaire.IsUnique = isUnique
Joqer.Inventaire.SameVars = sameVars
Joqer.Inventaire.CopyVars = copyVars
Joqer.Inventaire.NotifyItem = notifyItem
Joqer.Inventaire.IsNaked = isNaked
Joqer.Inventaire.RefreshClothes = applyClothes

function Joqer.Inventaire.Worn(src)
    local character, pieces = Joqer.GetCharacter(src), {}
    for k in ipairs(CLOTHES) do
        local entry = character and findSlot(character.inventory, SLOTS + k)
        local worn = entry and type(entry.vars) == 'table' and entry.vars.clothes
        for category, value in pairs(type(worn) == 'table' and worn or {}) do
            if type(value) == 'table' then pieces[category] = { id = toInt(value.id) or 0, tex = toInt(value.tex) or 0 } end
        end
    end
    return pieces
end

function Joqer.Inventaire.WearPieces(src, pieces)
    local character = Joqer.GetCharacter(src)
    local inventory = character and character.inventory
    if not inventory then return false end
    local model = modelOf(character)
    for category, piece in pairs(pieces) do
        local k = clothesIndexForCategory(category)
        if k then
            local old = findSlot(inventory, SLOTS + k)
            if old then
                removeEntry(inventory, old)
                addEntry(inventory, old.name, old.count, old.vars)
            end
            if piece and not isNaked(model, category, piece.id) then
                inventory[#inventory + 1] = {
                    slot = SLOTS + k,
                    name = CLOTHES[k].item,
                    count = 1,
                    vars = { pedModel = model, clothes = { [category] = { id = piece.id, tex = piece.tex } } }
                }
                notifyItem(src, CLOTHES[k].item, 1)
            end
        end
    end
    if pieces.decals ~= nil then
        for _, category in ipairs({ 'jackets', 'undershirts', 'torsos' }) do
            local host = findSlot(inventory, SLOTS + (clothesIndexForCategory(category) or 0))
            if host then
                host.vars = type(host.vars) == 'table' and host.vars or {}
                host.vars.clothes = type(host.vars.clothes) == 'table' and host.vars.clothes or {}
                host.vars.clothes.decals = pieces.decals and { id = pieces.decals.id, tex = pieces.decals.tex } or nil
                break
            end
        end
    end
    applyClothes(src)
    sync(src)
    return true
end

function Joqer.Inventaire.TakeSlot(src, slot, quantity)
    local inventory = getInventory(src)
    slot = toInt(slot)
    local entry = inventory and slot and inBag(slot) and findSlot(inventory, slot)
    if not entry then return nil end
    local amount = amountFor(entry, quantity)
    takeFromSlot(inventory, entry, amount)
    sync(src)
    return entry.name, amount, copyVars(entry.vars)
end
