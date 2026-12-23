Joqer.Interactions = {}

local Config = JoqerConfig.Interactions

local notes = {}
local nextNote = 0
local inTrunk = {}
local offers = {}

local function noteView(note)
    return { id = note.id, text = note.text, x = note.coords.x, y = note.coords.y, z = note.coords.z, bucket = note.bucket }
end

local function removeNote(id)
    notes[id] = nil
    TriggerClientEvent('joqer:interactions:noteRemoved', -1, id)
end

RegisterNetEvent('joqer:interactions:placeNote', function(text, coords)
    local src = source
    local character = Joqer.GetCharacter(src)
    text = Joqer.CleanText(text, Config.Message.longueur)
    if not character or not text or type(coords) ~= 'vector3' or Joqer.Joueur.IsDead(src) then return end
    if Joqer.Monde.Actif('textes_staff') and not Joqer.Admin.HasBypass(src) then return Joqer.Notify(src, '~r~Les messages au sol sont réservés au staff.') end
    if #(GetEntityCoords(GetPlayerPed(src)) - coords) > Config.Message.portee then return Joqer.Notify(src, '~r~Trop loin...') end
    local count = 0
    for _, note in pairs(notes) do
        if note.charId == character.id then count = count + 1 end
    end
    if count >= Config.Message.parJoueur then return Joqer.Notify(src, ('~r~%d messages maximum : effacez-en un.'):format(Config.Message.parJoueur)) end
    if Joqer.Social.Refuse(src, text) then return end
    nextNote = nextNote + 1
    notes[nextNote] = { id = nextNote, charId = character.id, text = text, coords = coords, bucket = GetPlayerRoutingBucket(src), ends = os.time() + Config.Message.minutes * 60 }
    TriggerClientEvent('joqer:interactions:note', -1, noteView(notes[nextNote]))
    Joqer.Log('social', '%s : message au sol : %s', src, text)
end)

RegisterNetEvent('joqer:interactions:removeNote', function(id)
    local src = source
    local character = Joqer.GetCharacter(src)
    local note = notes[id]
    if not character or not note or (note.charId ~= character.id and not Joqer.Admin.HasBypass(src)) then return end
    removeNote(id)
end)

Joqer.RegisterCallback('joqer:interactions:notes', function()
    local list = {}
    for _, note in pairs(notes) do list[#list + 1] = noteView(note) end
    return list
end)

local function near(src, target, distance)
    return Joqer.Contraintes.TargetOf(src, target, distance or Config.Distance)
end

RegisterNetEvent('joqer:interactions:voiceHint', function(target, mode)
    local src = source
    local id = near(src, target, 20.0)
    mode = JoqerConfig.Voix.Modes[tonumber(mode) or -1]
    if not id or not mode or not Joqer.Dispatch.Cooldown(src, 'voix', 5) then return end
    Joqer.Notify(id, ('Quelqu\'un vous suggère de régler votre voix sur « %s ».'):format(mode[2]), nil, 7000)
    Joqer.Notify(src, '~g~Suggestion envoyée.')
end)

RegisterNetEvent('joqer:interactions:copyWalk', function(target)
    local src = source
    local id = near(src, target, 15.0)
    if not id then return end
    local other = Joqer.GetCharacter(id).meta.animations
    local mine = Joqer.GetCharacter(src).meta
    mine.animations = type(mine.animations) == 'table' and mine.animations or {}
    local walks = {}
    for definition, clipset in pairs(type(other) == 'table' and type(other.walks) == 'table' and other.walks or {}) do walks[definition] = clipset end
    mine.animations.walks = walks
    TriggerClientEvent('joqer:animations:syncOptions', src, mine.animations)
    Joqer.Notify(src, next(walks) and '~g~Démarche imitée.' or '~o~Cette personne a la démarche normale.')
end)

RegisterNetEvent('joqer:interactions:strip', function(target)
    local src = source
    local id = near(src, target)
    if not id or not Joqer.Jobs.Can(src, 'knowledge.nude', true) then return end
    if not Joqer.Contraintes.IsHelpless(id) then return Joqer.Notify(src, '~r~La personne doit être attachée ou mains en l\'air.') end
    Joqer.Interactions.Undress(id)
    Joqer.Log('interactions', '%s : retire les vêtements de %s', src, Joqer.Admin.Who(id))
end)

function Joqer.Interactions.Undress(target)
    Joqer.Inventaire.WearPieces(target, { jackets = false, undershirts = false, pants = false, shoes = false, vests = false, bags = false, masks = false, hats = false })
end

Joqer.RegisterCallback('joqer:interactions:irs', function(src, target)
    local id = near(src, target, 5.0)
    if not id or not Joqer.Jobs.Can(src, 'knowledge.irs', true) then return nil end
    local character = Joqer.GetCharacter(id)
    local accounts = {}
    for _, account in ipairs(Joqer.Banque.ListOf(character.id)) do
        accounts[#accounts + 1] = { label = account.label or account.iban, balance = account.balance, moves = Joqer.Banque.Transactions(account.id, 10, 0) }
    end
    Joqer.Log('interactions', '%s : analyse des comptes de %s', src, Joqer.Admin.Who(id))
    return { name = Joqer.Jobs.CharacterName(character.id), cash = character.cash, accounts = accounts }
end)

local function trunkTaken(vehicle)
    for _, other in pairs(inTrunk) do
        if other == vehicle then return true end
    end
    return false
end

RegisterNetEvent('joqer:interactions:enterTrunk', function(netId)
    local src = source
    local vehicle = Joqer.NearEntity(src, netId, 2, 6.0)
    if not vehicle or inTrunk[src] or Joqer.Joueur.IsDead(src) or Player(src).state.menotte or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return end
    if GetVehicleDoorLockStatus(vehicle) == 2 then return Joqer.Notify(src, '~r~Le véhicule est verrouillé.') end
    if trunkTaken(vehicle) then return Joqer.Notify(src, '~r~Il y a déjà quelqu\'un dans le coffre.') end
    inTrunk[src] = vehicle
    Player(src).state:set('dansCoffre', netId, true)
end)

RegisterNetEvent('joqer:interactions:leaveTrunk', function()
    local src = source
    if not inTrunk[src] then return end
    inTrunk[src] = nil
    Player(src).state:set('dansCoffre', nil, true)
end)

CreateThread(function()
    while true do
        Wait(1500)
        for src, vehicle in pairs(inTrunk) do
            if not DoesEntityExist(vehicle) or not Joqer.GetCharacter(src) then
                inTrunk[src] = nil
                if GetPlayerName(tostring(src)) then Player(src).state:set('dansCoffre', nil, true) end
            end
        end
        local now = os.time()
        for id, note in pairs(notes) do
            if note.ends <= now then removeNote(id) end
        end
    end
end)

RegisterNetEvent('joqer:interactions:music', function(netId, station)
    local src = source
    local vehicle = Joqer.NearEntity(src, netId, 2, 8.0)
    if not vehicle or not Joqer.GetCharacter(src) then return end
    local entry = station ~= false and Config.Musique[tonumber(station) or -1] or nil
    if station ~= false and not entry then return end
    if entry and not Joqer.Admin.HasBypass(src) and GetVehicleDoorLockStatus(vehicle) == 2 and GetVehiclePedIsIn(GetPlayerPed(src), false) ~= vehicle then return end
    Entity(vehicle).state:set('musique', entry and entry[2] or nil, true)
end)

Joqer.RegisterCallback('joqer:interactions:myVehicles', function(src)
    local character = Joqer.GetCharacter(src)
    return character and MySQL.query.await('SELECT `plate`, `model`, `label` FROM `joqer_vehicles` WHERE `character_id` = ? AND `impounded` = 0 AND `locked_sale` = 0 ORDER BY `id`', { character.id }) or {}
end)

RegisterNetEvent('joqer:interactions:offerVehicle', function(target, plate, price)
    local src = source
    local id = near(src, target, 5.0)
    price = math.floor(tonumber(price) or -1)
    if not id or type(plate) ~= 'string' or price < 0 or price > Config.VenteOccasionMax or not Joqer.Dispatch.Cooldown(src, 'occasion', 5) then return end
    local row = MySQL.single.await('SELECT `model`, `locked_sale` FROM `joqer_vehicles` WHERE `plate` = ? AND `character_id` = ?', { plate, Joqer.GetCharacter(src).id })
    if not row then return end
    if Joqer.Jobs.Flag(row.locked_sale) then return Joqer.Notify(src, '~r~La revente de ce véhicule est bloquée.') end
    offers[id] = { from = src, plate = plate, price = price, at = os.time() }
    Joqer.Notify(src, 'Proposition envoyée.')
    TriggerClientEvent('joqer:interactions:vehicleOffer', id, Joqer.Jobs.CharacterName(Joqer.GetCharacter(src).id), row.model, plate, price)
end)

RegisterNetEvent('joqer:interactions:answerOffer', function(account)
    local src = source
    local offer = offers[src]
    offers[src] = nil
    if not offer or os.time() - offer.at > 60 or not Joqer.GetCharacter(offer.from) then return end
    if account ~= 'cash' and account ~= 'bank' then return Joqer.Notify(offer.from, '~r~La personne a refusé.') end
    if not Joqer.IsNear(src, offer.from, 8.0) then return Joqer.Notify(src, '~r~Trop loin...') end
    local buyer, seller = Joqer.GetCharacter(src), Joqer.GetCharacter(offer.from)
    if not Joqer.RemoveMoney(src, account, offer.price) then
        Joqer.Notify(offer.from, '~r~La personne n\'a pas assez d\'argent.')
        return Joqer.Notify(src, '~r~Vous n\'avez pas assez d\'argent.')
    end
    local changed = MySQL.update.await('UPDATE `joqer_vehicles` SET `character_id` = ? WHERE `plate` = ? AND `character_id` = ? AND `locked_sale` = 0', { buyer.id, offer.plate, seller.id })
    if (changed or 0) == 0 then
        Joqer.AddMoney(src, account, offer.price)
        return Joqer.Notify(src, '~r~Vente annulée.')
    end
    Joqer.AddMoney(offer.from, account, offer.price)
    Joqer.Vehicules.ResetKeys(offer.plate)
    Joqer.IdCard.GiveRegistration(src, MySQL.single.await('SELECT `id`, `plate`, `model` FROM `joqer_vehicles` WHERE `plate` = ?', { offer.plate }))
    Joqer.Notify(src, ('~g~Le véhicule %s est à vous.'):format(offer.plate))
    Joqer.Notify(offer.from, ('~g~Véhicule %s vendu %d $.'):format(offer.plate, offer.price))
    Joqer.SaveCharacter(src)
    Joqer.SaveCharacter(offer.from)
    Joqer.Log('interactions', '%s : vend le véhicule %s à %s pour %d $', offer.from, offer.plate, Joqer.Admin.Who(src), offer.price)
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    inTrunk[src], offers[src] = nil, nil
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await('ALTER TABLE `joqer_vehicles` ADD COLUMN IF NOT EXISTS `locked_sale` TINYINT(1) NOT NULL DEFAULT 0')
end)

CreateThread(function()
    local register = Joqer.Inventaire.RegisterAction
    register('justificatif', function(src, entry)
        local text = type(entry.vars) == 'table' and entry.vars.texte
        if type(text) == 'string' then Joqer.Notify(src, text, nil, 15000, 'Justificatif') end
    end)
    register('radio', function(src) TriggerClientEvent('joqer:interactions:radio', src) end)

    local function onVehicle(item, reach, build, done)
        return function(src)
            local vehicle = Joqer.NearestVehicle(src, reach)
            if not vehicle or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return Joqer.Notify(src, '~r~Aucun véhicule proche.') end
            local duration, options = build(src)
            Joqer.Action(src, duration, options, function(player)
                return DoesEntityExist(vehicle) and Joqer.Inventaire.GetCount(player, item) > 0 and #(GetEntityCoords(GetPlayerPed(player)) - GetEntityCoords(vehicle)) <= reach + 2.0
            end, function(player)
                if item == 'eponge' or Joqer.Inventaire.RemoveItem(player, item, 1) then done(player, vehicle) end
            end)
        end
    end

    register('reparation', onVehicle('kit_reparation', 5.0, function(src)
        return Joqer.Jobs.Can(src, 'knowledge.mechanic', true) and Config.Reparation.dureeMetier or Config.Reparation.duree,
            { label = 'Réparation du véhicule...', canCancel = true, anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flag = 1 } }
    end, function(src, vehicle)
        local owner = NetworkGetEntityOwner(vehicle)
        TriggerClientEvent('joqer:admin:repairVehicle', owner and owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(vehicle))
        Joqer.Notify(src, '~g~Véhicule réparé.')
        Joqer.Log('interactions', '%s : répare %s', src, Joqer.PlateOf(vehicle))
    end))
    register('nettoyage', onVehicle('eponge', 5.0, function()
        return Config.NettoyageMs, { label = 'Nettoyage...', canCancel = true, scenario = 'WORLD_HUMAN_MAID_CLEAN' }
    end, function(src, vehicle)
        local owner = NetworkGetEntityOwner(vehicle)
        TriggerClientEvent('joqer:interactions:clean', owner and owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(vehicle))
    end))

    register('drogue', function(src, entry)
        local effect = Config.Drogues[entry.name]
        if effect and Joqer.Inventaire.RemoveItem(src, entry.name, 1) then TriggerClientEvent('joqer:interactions:drug', src, entry.name) end
    end)
    register('cigarette', function(src)
        if Joqer.Inventaire.GetCount(src, 'briquet') < 1 then return Joqer.Notify(src, '~r~Il vous faut un briquet.') end
        if Joqer.Inventaire.RemoveItem(src, 'cigarette', 1) then TriggerClientEvent('joqer:interactions:smoke', src) end
    end)
end)

AddEventHandler('joqer:inventaire:consumed', function(src, _, def)
    if def.alcool then TriggerClientEvent('joqer:interactions:drink', src, def.alcool) end
end)

function Joqer.Interactions.SetPersonText(target, text)
    local character = Joqer.GetCharacter(target)
    if not character then return end
    Player(target).state:set('texteTete', Joqer.CleanText(text, Config.Message.longueur), true)
end

RegisterNetEvent('joqer:interactions:personText', function(text)
    local src = source
    if not Joqer.GetCharacter(src) or type(text) ~= 'string' or not Joqer.Dispatch.Cooldown(src, 'texteTete', 2) then return end
    if Joqer.Social.Refuse(src, text) then return end
    Joqer.Interactions.SetPersonText(src, text)
    Joqer.Log('social', '%s : texte au-dessus de la tête : %s', src, Joqer.CleanText(text, 90) or 'effacé')
end)

RegisterNetEvent('joqer:interactions:bleed', function(target)
    local src = source
    target = math.tointeger(tonumber(target))
    if not target or not Joqer.GetCharacter(target) then return end
    if target ~= src and not (Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)) then return end
    TriggerClientEvent('joqer:interactions:bleed', target)
end)

RegisterNetEvent('joqer:interactions:registration', function(target, plate)
    local src = source
    local id = near(src, target, 5.0)
    if not id or type(plate) ~= 'string' or not Joqer.Jobs.Can(src, 'knowledge.cardealer', true) then return end
    local row = MySQL.single.await('SELECT `id`, `plate`, `model` FROM `joqer_vehicles` WHERE `plate` = ? AND `character_id` = ?', { plate, Joqer.GetCharacter(id).id })
    if not row then return Joqer.Notify(src, '~r~Cette personne ne possède pas ce véhicule.') end
    if Joqer.IdCard.GiveRegistration(id, row) then Joqer.Notify(src, '~g~Carte grise remise.') end
end)
