local Config = JoqerConfig.Concessionnaire
local DEFAULT_DEALER = '1'

local desks = {}
local tests = {}

local function offerOf(dealer, model)
    for _, offer in ipairs(Config.Vehicles[dealer] or {}) do
        if offer.model == model then return offer end
    end
    return nil
end

local function marginBounds(offer, dealer)
    local bounds = Config.Margins[dealer] or {}
    local max = math.min(tonumber(offer.staffMax) or 100000000, tonumber(bounds.max) or 100000000)
    local min = math.max(tonumber(offer.staffMin) or 0, tonumber(bounds.min) or 0)
    return min, max
end

local function isNear(src, coords)
    return #(GetEntityCoords(GetPlayerPed(src)) - coords) <= Config.InteractDistance + 2.0
end

local function open(src, desk, buying)
    desks[src] = desk
    TriggerClientEvent('joqer:concessionnaire:open', src, desk.dealer, buying, true, true)
end

local function openFromMarker(src, marker, sale)
    local details = type(marker.actionDetails) == 'table' and marker.actionDetails or {}
    local dealer = math.tointeger(tonumber(details.dealer))
    local position = marker.position
    open(src, {
        dealer = dealer and tostring(dealer) or DEFAULT_DEALER,
        coords = vector3(position.x, position.y, position.z),
        sale = sale,
        allowedGroups = type(marker.allowedGroups) == 'table' and marker.allowedGroups or nil
    }, sale)
end

local function say(src, text)
    Joqer.Notify(src, text)
end

local function teleport(src, x, y, z, heading)
    local ped = GetPlayerPed(src)
    SetEntityCoords(ped, x + 0.0, y + 0.0, z + 0.0, false, false, false, false)
    SetEntityHeading(ped, heading + 0.0)
end

local function endTest(src)
    local test = tests[src]
    if not test then return end
    tests[src] = nil
    if DoesEntityExist(test.vehicle) then DeleteEntity(test.vehicle) end
    if not GetPlayerName(src) then return end
    SetPlayerRoutingBucket(src, test.bucket)
    teleport(src, test.origin.x, test.origin.y, test.origin.z, test.heading)
    TriggerClientEvent('joqer:concessionnaire:testEnded', src)
end

local function spawn(model, kind, spot)
    local vehicle = CreateVehicleServerSetter(joaat(model), kind, spot.x, spot.y, spot.z, spot.w)
    for _ = 1, 50 do
        if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then return vehicle end
        Wait(50)
    end
    return nil
end

local function refuseTest(src, text)
    say(src, text)
    TriggerClientEvent('joqer:concessionnaire:testEnded', src)
end

RegisterNetEvent('joqer:concessionnaire:test', function(start, model, isBoat)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character then return end
    if not start then
        endTest(src)
        return
    end
    endTest(src)
    local desk = desks[src]
    if not desk or not isNear(src, desk.coords) then
        return refuseTest(src, '~r~Vous devez être à la concession pour essayer un véhicule.')
    end
    if character.isDead then
        return refuseTest(src, '~r~Essai impossible pour le moment.')
    end
    model = type(model) == 'string' and model:lower() or ''
    if not model:match('^[%w_]+$') or not offerOf(desk.dealer, model) then
        return refuseTest(src, "~r~Ce véhicule n'est pas au catalogue.")
    end

    local ped = GetPlayerPed(src)
    local test = { origin = GetEntityCoords(ped), heading = GetEntityHeading(ped), bucket = GetPlayerRoutingBucket(src) }
    local spot = isBoat and Config.Test.Water or Config.Test.Track
    local bucket = Config.Test.BucketBase + src
    SetPlayerRoutingBucket(src, bucket)

    local vehicle = spawn(model, isBoat and 'boat' or 'automobile', spot)
    if vehicle and not isBoat and GetVehicleType(vehicle) ~= 'automobile' then
        local kind = GetVehicleType(vehicle)
        DeleteEntity(vehicle)
        vehicle = spawn(model, kind, spot)
    end
    if not vehicle then
        SetPlayerRoutingBucket(src, test.bucket)
        return refuseTest(src, '~r~Essai impossible pour ce modèle.')
    end

    SetEntityRoutingBucket(vehicle, bucket)
    test.vehicle = vehicle
    tests[src] = test
    teleport(src, spot.x, spot.y, spot.z + 1.0, spot.w)
    SetTimeout(1500, function()
        if tests[src] == test and DoesEntityExist(vehicle) then SetPedIntoVehicle(GetPlayerPed(src), vehicle, -1) end
    end)

    local seconds = math.max(30, math.floor(tonumber(Config.Test.DurationSeconds) or 300))
    say(src, ('~b~Essai de %d min : vous serez ramené à la concession à la fin.'):format(math.ceil(seconds / 60)))
    SetTimeout(seconds * 1000, function()
        if tests[src] ~= test then return end
        say(src, "~o~Fin de l'essai : retour à la concession.")
        endTest(src)
    end)
    Joqer.Log('concessionnaire', '%s : essai du véhicule %s (%d s)', src, model, seconds)
end)

RegisterNetEvent('joqer:concessionnaire:repairTest', function()
    local src = source
    local test = tests[src]
    if not test or not DoesEntityExist(test.vehicle) then return end
    local owner = NetworkGetEntityOwner(test.vehicle)
    TriggerClientEvent('joqer:concessionnaire:fixVehicle', owner > 0 and owner or src, NetworkGetNetworkIdFromEntity(test.vehicle))
end)

Joqer.RegisterCallback('joqer:concessionnaire:names', function(src, ids)
    local names = {}
    if type(ids) ~= 'table' then return names end
    local here = GetEntityCoords(GetPlayerPed(src))
    for _, id in ipairs(ids) do
        id = tonumber(id)
        local character = id and Joqer.GetCharacter(id)
        if character and #(GetEntityCoords(GetPlayerPed(id)) - here) <= Config.BuyerDistance then
            names[tostring(id)] = ('%s %s'):format(character.firstname, character.lastname)
        end
    end
    return names
end)

local function charge(src, price, title)
    local account = Joqer.TriggerClientCallback(src, 'joqer:concessionnaire:askPayment', price, title)
    if account ~= 'cash' and account ~= 'bank' then return nil end
    if not Joqer.RemoveMoney(src, account, price) then
        say(src, account == 'cash' and "~r~Vous n'avez pas assez d'argent sur vous" or "~r~Il n'y a pas assez d'argent dans le compte")
        return nil
    end
    return account
end

local function companyOf(desk, charId)
    if not desk.allowedGroups or #desk.allowedGroups == 0 then return nil end
    local keys = {}
    for _, key in ipairs(desk.allowedGroups) do keys[tostring(key):upper()] = true end
    for groupId, group in pairs(Joqer.Groupes.All()) do
        if group.members and group.members[charId] and (keys[tostring(group.name or ''):upper()] or keys[tostring(group.tag or ''):upper()]) then
            return group, groupId
        end
    end
    return nil
end

local function payMargin(src, desk, charId, margin, reference)
    local company, groupId = companyOf(desk, charId)
    local account = company and Joqer.Banque.EnsureGroup(groupId)[1]
    local balance = account and Joqer.Banque.Credit(account.id, margin)
    if balance then
        Joqer.Banque.AddTransaction(account.id, 'deposit', margin, balance, company.name, reference)
        return company.name
    end
    Joqer.AddMoney(src, 'cash', margin)
    return nil
end

local function colorProps(color)
    local props = {}
    local r, g, b = tostring(color or ''):match('^#(%x%x)(%x%x)(%x%x)$')
    if r then
        local rgb = { tonumber(r, 16), tonumber(g, 16), tonumber(b, 16) }
        props.rgbcolor1 = rgb
        props.rgbcolor2 = rgb
    elseif tonumber(color) then
        props.color1 = tonumber(color)
        props.color2 = tonumber(color)
    end
    return props
end

RegisterNetEvent('joqer:concessionnaire:sell', function(target, model, margin, color)
    local src = source
    local seller = Joqer.GetCharacter(src)
    local desk = desks[src]
    if not seller or not desk or not desk.sale then return end
    if not isNear(src, desk.coords) then
        return say(src, '~r~Vous devez être au comptoir du concessionnaire.')
    end

    target = tonumber(target)
    local buyer = target and Joqer.GetCharacter(target)
    if not buyer then
        return say(src, '~r~Acheteur introuvable.')
    end
    if target ~= src and #(GetEntityCoords(GetPlayerPed(target)) - GetEntityCoords(GetPlayerPed(src))) > Config.BuyerDistance then
        return say(src, "~r~L'acheteur doit être à côté de vous.")
    end

    model = type(model) == 'string' and model:lower() or ''
    local offer = offerOf(desk.dealer, model)
    local price = offer and math.floor(tonumber(offer.price) or 0)
    if not price or price <= 0 then
        return say(src, "~r~Ce véhicule n'est pas vendu ici.")
    end

    local min, max = marginBounds(offer, desk.dealer)
    margin = math.floor(math.max(min, math.min(max, tonumber(margin) or min)))
    local total = price + margin
    local label = model

    local account = charge(target, total, ('Achat de véhicule : %s'):format(label))
    if not account then
        if target ~= src then say(src, "~r~Vente non conclue : l'acheteur a refusé ou n'a pas pu payer.") end
        return
    end

    local plate = Joqer.Vehicules.GeneratePlate()
    local id = MySQL.insert.await(
        'INSERT INTO `joqer_vehicles` (`character_id`, `plate`, `model`, `props`, `stored`, `garage`) VALUES (?, ?, ?, ?, 1, ?)',
        { buyer.id, plate, model, json.encode(colorProps(color)), JoqerConfig.Vehicules.Garages[1].name }
    )
    if not id then
        Joqer.AddMoney(target, account, total)
        return say(target, "~r~Achat annulé, erreur d'enregistrement.")
    end

    Joqer.IdCard.GiveRegistration(target, { id = id, plate = plate, model = model })
    local company = target ~= src and margin > 0 and payMargin(src, desk, seller.id, margin, ('vente de véhicule : %s'):format(label))
    say(target, ('%s acheté %d $, plaque %s, livré au garage.'):format(label, total, plate))
    if target ~= src then
        say(src, company and ('Vente conclue : %s, marge %d $ versée sur le compte de %s.'):format(label, margin, company)
            or ('Vente conclue : %s, marge %d $.'):format(label, margin))
    end
    Joqer.Log('concessionnaire', '%s : vente de %s (#%d, %s) à %s pour %d $ (marge %d, %s)', src, model, id, plate, target, total, margin,
        account == 'bank' and 'banque' or 'liquide')
end)

CreateThread(function()
    Joqer.Markers.RegisterAction('test_vehicles', function(src, marker) openFromMarker(src, marker, false) end)
    Joqer.Markers.RegisterAction('buy_vehicles', function(src, marker) openFromMarker(src, marker, true) end)
    while true do
        Wait(1000)
        for src, desk in pairs(desks) do
            if desk.sale and not tests[src] and (not GetPlayerName(src) or not isNear(src, desk.coords)) then
                desks[src] = nil
                TriggerClientEvent('joqer:concessionnaire:close', src)
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local test = tests[src]
    tests[src] = nil
    desks[src] = nil
    if test and DoesEntityExist(test.vehicle) then DeleteEntity(test.vehicle) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, test in pairs(tests) do
        if DoesEntityExist(test.vehicle) then DeleteEntity(test.vehicle) end
    end
end)
