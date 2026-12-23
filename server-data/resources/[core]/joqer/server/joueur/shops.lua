local Config = JoqerConfig.Joueur.Shops
local MAX_OUTFIT_LENGTH = 32768
local STAFF_FREE_GROUP = 'owner'

local MODES = {
    buy_clothes = 'CLOTHES',
    buy_accessories = 'ACCESSORY_ALL',
    hairdresser = 'BARBER',
    tattoos = 'TATTOO'
}

local CLOTHES_CATEGORIES = {
    'torsos', 'pants', 'shoes', 'undershirts', 'decals', 'jackets', 'bags', 'vests',
    'masks', 'necks', 'hats', 'glasses', 'watches', 'bracelets', 'earrings'
}

local ACCESSORIES = {
    bags = true, vests = true, masks = true, necks = true, hats = true,
    glasses = true, watches = true, bracelets = true, earrings = true
}

local OUTFIT_DRAWABLES = { 'torsos', 'pants', 'shoes', 'undershirts', 'decals', 'jackets', 'bags', 'vests', 'masks', 'necks' }
local OUTFIT_PROPS = { 'hats', 'glasses', 'watches', 'bracelets', 'earrings' }

local BARBER_OVERLAYS = {
    facialHair = 'hairdresser', eyebrows = 'hairdresser', chestHair = 'hairdresser',
    makeup = 'makeup', blush = 'makeup', lipstick = 'makeup'
}

local shops = {}

local function clone(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = clone(v) end
    return out
end

local function same(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then
        if type(a) == 'number' and type(b) == 'number' then return math.abs(a - b) < 1e-6 end
        return a == b
    end
    for k, v in pairs(a) do
        if not same(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function modelOf(character)
    local appearance = type(character.appearance) == 'table' and character.appearance or {}
    return appearance.model or JoqerConfig.Joueur.Models[character.sex] or JoqerConfig.Joueur.Models.m
end

local function sexOf(character)
    return modelOf(character) == JoqerConfig.Joueur.Models.f and 'female' or 'male'
end

local function skinOf(character)
    local appearance = type(character.appearance) == 'table' and character.appearance
    return appearance and type(appearance.skin) == 'table' and appearance.skin or nil
end

local function isProp(category)
    return JoqerConfig.Inventaire.ClothesProps[category] ~= nil
end

local function pieceIn(skin, category)
    local bucket = isProp(category) and skin.props or skin.drawables
    local value = type(bucket) == 'table' and bucket[category] or nil
    if type(value) ~= 'table' then return nil end
    local id = tonumber(value.pid or value.did)
    if not id then return nil end
    return { id = math.floor(id), tex = math.floor(tonumber(value.tex) or 0) }
end

local function loadPrices(sex)
    local prices = {}
    for category, price in pairs(Config.ClothesPrices) do
        prices[('clothes.%s.%s.default'):format(sex, category)] = price
    end
    for service, price in pairs(Config.BarberPrices) do
        prices[service] = price
    end
    prices.tattoo = Config.PrixTatouage
    prices['tattoo.limit'] = Config.TatouagesMaximum
    prices['tattoo.viplimit'] = Config.TatouagesMaximum
    local rows = MySQL.query.await('SELECT `name`, `value` FROM `joqer_number_vars` WHERE `name` LIKE ? OR `name` = ? OR `name` = ?', { ('clothes.%s.%%'):format(sex), 'hairdresser', 'makeup' })
    for _, row in ipairs(rows or {}) do
        prices[row.name] = row.value
    end
    return prices
end

local function piecePrice(prices, sex, category, piece)
    local base = ('clothes.%s.%s.%d'):format(sex, category, piece.id)
    return prices[base .. '.' .. piece.tex] or prices[base .. '.0'] or prices[('clothes.%s.%s.default'):format(sex, category)]
end

local function resendSkin(src, character)
    TriggerClientEvent('joqer:inventaire:skin', src, skinOf(character))
end

function Joqer.Joueur.OpenShop(src, action)
    local character = Joqer.GetCharacter(src)
    local mode = MODES[action]
    if not character or not mode or character.isDead or shops[src] then return false end
    local skin = skinOf(character)
    if not skin then
        Joqer.Notify(src, 'Apparence introuvable, reconnectez-vous')
        return false
    end
    local prices = loadPrices(sexOf(character))
    shops[src] = { mode = mode, before = clone(skin), prices = prices }
    TriggerClientEvent('joqer:joueur:openShop', src, mode, skin, prices)
    Joqer.Log('joueur', '%s : boutique %s ouverte', src, mode)
    return true
end

local function finishClothes(src, character, shop, wanted)
    local sex, model = sexOf(character), modelOf(character)
    local staffFree = Joqer.HasGroup(src, STAFF_FREE_GROUP)
    local total, pieces, refused = 0, {}, 0
    for _, category in ipairs(CLOTHES_CATEGORIES) do
        if shop.mode ~= 'ACCESSORY_ALL' or ACCESSORIES[category] then
            local old, new = pieceIn(shop.before, category), pieceIn(wanted, category)
            if new and not same(old, new) then
                if Joqer.Inventaire.IsNaked(model, category, new.id) then
                    pieces[category] = false
                else
                    local price = staffFree and 0 or piecePrice(shop.prices, sex, category, new)
                    if price then
                        total = total + price
                        pieces[category] = new
                    else
                        refused = refused + 1
                    end
                end
            end
        end
    end
    if next(pieces) == nil then
        resendSkin(src, character)
        if refused > 0 then Joqer.Notify(src, 'Ces vêtements ne sont pas en vente') end
        return
    end
    total = math.floor(total + 0.5)
    if total > 0 and not Joqer.RemoveMoney(src, 'cash', total) then
        resendSkin(src, character)
        Joqer.Notify(src, ('Pas assez d\'argent liquide (%d $)'):format(total))
        return
    end
    Joqer.Inventaire.WearPieces(src, pieces)
    Joqer.SaveCharacter(src)
    if total > 0 then Joqer.Notify(src, ('Vous avez payé %d $'):format(total)) end
    if refused > 0 then Joqer.Notify(src, 'Certains vêtements ne sont pas en vente') end
    Joqer.Log('joueur', '%s : boutique %s, %d $ débités', src, shop.mode, total)
end

local function payingShop(src)
    local shop = shops[src]
    local character = Joqer.GetCharacter(src)
    if not shop or not character or (shop.mode ~= 'CLOTHES' and shop.mode ~= 'ACCESSORY_ALL') then return nil end
    return shop, character
end

local function buyOutfit(src, data)
    local shop, character = payingShop(src)
    if not shop then return false end
    shop.before = clone(skinOf(character))
    finishClothes(src, character, shop, data)
    shop.before = clone(skinOf(character))
    return true
end

local function priceOfPieces(src, character, prices, data, fallback)
    if Joqer.HasGroup(src, STAFF_FREE_GROUP) then return 0, 0 end
    local sex, model = sexOf(character), modelOf(character)
    local total, refused = 0, 0
    for _, category in ipairs(CLOTHES_CATEGORIES) do
        local piece = pieceIn(data, category)
        if piece and not Joqer.Inventaire.IsNaked(model, category, piece.id) then
            local price = piecePrice(prices, sex, category, piece) or fallback
            if price then total = total + price else refused = refused + 1 end
        end
    end
    return total, refused
end

local function cleanTattoos(list)
    local out, seen = {}, {}
    if type(list) ~= 'table' then return out end
    for _, tattoo in pairs(list) do
        local collection = type(tattoo) == 'table' and type(tattoo.collection) == 'string' and tattoo.collection:match('^[%w_]+$')
        local overlay = collection and type(tattoo.overlay) == 'string' and tattoo.overlay:match('^[%w_]+$')
        if overlay and #collection <= 64 and #overlay <= 64 and not seen[collection .. overlay] and #out < Config.TatouagesMaximum then
            seen[collection .. overlay] = true
            out[#out + 1] = { collection = collection, overlay = overlay }
        end
    end
    return out
end

local function finishTattoos(src, character, shop, wanted)
    local skin = skinOf(character)
    local before, after = {}, cleanTattoos(wanted.tattoos)
    for _, tattoo in ipairs(cleanTattoos(shop.before.tattoos)) do before[tattoo.collection .. tattoo.overlay] = true end
    local changes = 0
    for _, tattoo in ipairs(after) do
        local key = tattoo.collection .. tattoo.overlay
        if before[key] then before[key] = nil else changes = changes + 1 end
    end
    for _ in pairs(before) do changes = changes + 1 end
    local total = changes * (tonumber(shop.prices.tattoo) or Config.PrixTatouage)
    if changes > 0 and (total <= 0 or Joqer.RemoveMoney(src, 'cash', total)) then
        skin.tattoos = after
        Joqer.SaveCharacter(src)
        Joqer.Notify(src, ('~g~Tatoueur : %d modification(s), %d $'):format(changes, total))
        Joqer.Log('joueur', '%s : tatoueur, %d modification(s), %d $ débités', src, changes, total)
    elseif changes > 0 then
        Joqer.Notify(src, ('Pas assez d\'argent liquide (%d $)'):format(total))
    end
    resendSkin(src, character)
end

local function finishBarber(src, character, shop, wanted)
    local skin = skinOf(character)
    local charges = {}
    local wantedDrawables = type(wanted.drawables) == 'table' and wanted.drawables or {}
    skin.drawables = type(skin.drawables) == 'table' and skin.drawables or {}
    for _, key in ipairs({ 'hair', 'hairSecondary' }) do
        if type(wantedDrawables[key]) == 'table' and not same(skin.drawables[key], wantedDrawables[key]) then
            skin.drawables[key] = clone(wantedDrawables[key])
            charges.hairdresser = true
        end
    end
    local wantedOverlay = type(wanted.overlay) == 'table' and wanted.overlay or {}
    skin.overlay = type(skin.overlay) == 'table' and skin.overlay or {}
    for key, service in pairs(BARBER_OVERLAYS) do
        if type(wantedOverlay[key]) == 'table' and not same(skin.overlay[key], wantedOverlay[key]) then
            skin.overlay[key] = clone(wantedOverlay[key])
            charges[service] = true
        end
    end
    if next(charges) == nil then
        resendSkin(src, character)
        return
    end
    local total = 0
    for service in pairs(charges) do
        total = total + (tonumber(shop.prices[service]) or 0)
    end
    total = math.floor(total + 0.5)
    if total > 0 and not Joqer.RemoveMoney(src, 'cash', total) then
        character.appearance.skin = clone(shop.before)
        resendSkin(src, character)
        Joqer.Notify(src, ('Pas assez d\'argent liquide (%d $)'):format(total))
        return
    end
    Joqer.Inventaire.WearPieces(src, {})
    Joqer.SaveCharacter(src)
    if total > 0 then Joqer.Notify(src, ('Vous avez payé %d $'):format(total)) end
    Joqer.Log('joueur', '%s : coiffeur, %d $ débités', src, total)
end

Joqer.RegisterCallback('joqer:joueur:shopFinish', function(src, payload)
    local shop = shops[src]
    local character = Joqer.GetCharacter(src)
    if not shop then return false end
    shops[src] = nil
    if not character or not skinOf(character) or type(payload) ~= 'table' or type(payload.skin) ~= 'table' or #json.encode(payload.skin) > MAX_OUTFIT_LENGTH then
        if character then resendSkin(src, character) end
        return true
    end
    if shop.mode == 'BARBER' then
        finishBarber(src, character, shop, payload.skin)
    elseif shop.mode == 'TATTOO' then
        finishTattoos(src, character, shop, payload.skin)
    else
        finishClothes(src, character, shop, payload.skin)
    end
    return true
end)

RegisterNetEvent('joqer:joueur:shopCancel', function()
    local src = source
    if not shops[src] then return end
    shops[src] = nil
    local character = Joqer.GetCharacter(src)
    if character then resendSkin(src, character) end
end)

local function outfitsOf(character)
    character.meta.joueur = type(character.meta.joueur) == 'table' and character.meta.joueur or {}
    local list = character.meta.joueur.outfits
    if type(list) ~= 'table' then
        list = {}
        character.meta.joueur.outfits = list
    end
    return list
end

local function outfitById(character, clotheId)
    clotheId = tonumber(clotheId)
    for index, entry in ipairs(outfitsOf(character)) do
        if tonumber(entry.id) == clotheId then return entry, index end
    end
    return nil, nil
end

local function clothesOnly(data)
    data = type(data) == 'table' and data or {}
    local out = { drawables = {}, props = {} }
    local function copy(bucket, into, keys, idKey)
        bucket = type(bucket) == 'table' and bucket or {}
        for _, key in ipairs(keys) do
            local piece = bucket[key]
            local id = type(piece) == 'table' and tonumber(piece[idKey])
            if id then into[key] = { [idKey] = math.floor(id), tex = math.floor(tonumber(piece.tex) or 0) } end
        end
    end
    copy(data.drawables, out.drawables, OUTFIT_DRAWABLES, 'did')
    copy(data.props, out.props, OUTFIT_PROPS, 'pid')
    return out
end

local function outfitPieces(data)
    local out = {}
    for _, category in ipairs(CLOTHES_CATEGORIES) do
        local piece = pieceIn(data, category)
        if piece and (not isProp(category) or piece.id >= 0) then out[category] = piece end
    end
    return out
end

local function oversized(value)
    local ok, encoded = pcall(json.encode, value)
    return not ok or #encoded > MAX_OUTFIT_LENGTH
end

Joqer.RegisterCallback('joqer:joueur:outfits', function(src)
    local character = Joqer.GetCharacter(src)
    if not character then return { clothes = {} } end
    local list = outfitsOf(character)
    local model = modelOf(character)
    for _, entry in ipairs(list) do entry.model = entry.model or model end
    return { clothes = list, quota = { count = #list, limit = Config.OutfitQuota } }
end)

RegisterNetEvent('joqer:joueur:saveOutfit', function(name, data)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or not shops[src] or type(data) ~= 'table' or oversized(data) then return end
    data = clothesOnly(data)
    local list = outfitsOf(character)
    if #list >= Config.OutfitQuota then
        Joqer.Notify(src, 'quota de tenues atteint')
        return
    end
    local clean = tostring(name or ''):gsub('%c', ''):sub(1, Config.OutfitNameMaxLength)
    if clean == '' then clean = 'Tenue ' .. (#list + 1) end
    local id = 1
    for _, entry in ipairs(list) do
        local existing = tonumber(entry.id) or 0
        if existing >= id then id = existing + 1 end
    end
    local outfit = { id = id, clotheId = id, name = clean, model = modelOf(character), data = data }
    list[#list + 1] = outfit
    Joqer.SaveCharacter(src)
    TriggerClientEvent('joqer:joueur:outfitSaved', src, id, outfit)
    Joqer.Log('joueur', '%s : tenue \'%s\' enregistrée (#%d)', src, clean, id)
end)

RegisterNetEvent('joqer:joueur:reorderOutfits', function(clotheIds)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or type(clotheIds) ~= 'table' then return end
    local list = outfitsOf(character)
    local byId = {}
    for _, entry in ipairs(list) do byId[tonumber(entry.id) or -1] = entry end
    local ordered = {}
    for _, rawId in ipairs(clotheIds) do
        local id = tonumber(rawId)
        local entry = id and byId[id]
        if entry then
            ordered[#ordered + 1] = entry
            byId[id] = nil
        end
    end
    for _, entry in ipairs(list) do
        if byId[tonumber(entry.id) or -1] then ordered[#ordered + 1] = entry end
    end
    character.meta.joueur.outfits = ordered
    Joqer.SaveCharacter(src)
end)

RegisterNetEvent('joqer:joueur:deleteOutfit', function(clotheId)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character then return end
    local outfit, index = outfitById(character, clotheId)
    if not outfit then return end
    table.remove(outfitsOf(character), index)
    Joqer.SaveCharacter(src)
    TriggerClientEvent('joqer:joueur:outfitDeleted', src, outfit.id)
    Joqer.Log('joueur', '%s : supprime la tenue #%s', src, tostring(outfit.id))
end)

RegisterNetEvent('joqer:joueur:wearOutfit', function(clotheId)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character then return end
    local outfit = outfitById(character, clotheId)
    if not outfit or type(outfit.data) ~= 'table' then return end
    if buyOutfit(src, clothesOnly(outfit.data)) then
        Joqer.Log('joueur', '%s : achète et met la tenue #%s', src, tostring(outfit.id))
        return
    end
    Joqer.Notify(src, 'Vous devez être dans une boutique de vêtements pour changer de tenue.')
end)

RegisterNetEvent('joqer:joueur:buyPieces', function(payload)
    local src = source
    if type(payload) ~= 'table' then return end
    local data = { drawables = {}, props = {} }
    for category, piece in pairs(payload) do
        local id = type(category) == 'string' and type(piece) == 'table' and tonumber(piece.id)
        if id then
            local tex = math.floor(tonumber(piece.tex) or 0)
            if isProp(category) then
                data.props[category] = { pid = math.floor(id), tex = tex }
            else
                data.drawables[category] = { did = math.floor(id), tex = tex }
            end
        end
    end
    if not buyOutfit(src, data) then
        Joqer.Notify(src, '~r~Achat impossible ici.')
        return
    end
    Joqer.Log('joueur', '%s : achat unique en boutique', src)
end)

RegisterNetEvent('joqer:joueur:takeOutfit', function(clotheId)
    local src = source
    local shop, character = payingShop(src)
    if not shop then return end
    local outfit = outfitById(character, clotheId)
    if not outfit or type(outfit.data) ~= 'table' then return end
    local price, refused = priceOfPieces(src, character, shop.prices, outfit.data, nil)
    if refused > 0 then
        Joqer.Notify(src, '~r~Certains vêtements de cette tenue ne sont pas en vente.')
        return
    end
    price = math.floor(price + 0.5)
    if price > 0 and not Joqer.RemoveMoney(src, 'cash', price) then
        Joqer.Notify(src, ('~r~Pas assez d\'argent liquide (%d $).'):format(price))
        return
    end
    local vars = {
        name = outfit.name,
        formatname = ('%s (N°%s)'):format(tostring(outfit.name or 'Tenue'), tostring(outfit.id)),
        clotheId = tonumber(outfit.id),
        pedModel = modelOf(character),
        clothes = outfitPieces(outfit.data)
    }
    if not Joqer.Inventaire.AddItem(src, 'cloth', 1, vars) then
        if price > 0 then Joqer.AddMoney(src, 'cash', price) end
        Joqer.Notify(src, '~r~Inventaire plein.')
        return
    end
    if price > 0 then Joqer.Notify(src, ('~g~Tenue achetée : %d $.'):format(price)) end
    Joqer.Log('joueur', '%s : récupère la tenue #%s en objet, %d $ débités', src, tostring(outfit.id), price)
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    shops[src] = nil
end)

CreateThread(function()
    for action in pairs(MODES) do
        Joqer.Markers.RegisterAction(action, function(src)
            Joqer.Joueur.OpenShop(src, action)
        end)
    end
end)
