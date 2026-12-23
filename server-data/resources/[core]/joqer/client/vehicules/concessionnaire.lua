local Config = JoqerConfig.Concessionnaire
local SHOP_VEHICLES = '1027c22ee72f080b553c4c9fb3a6a024e31468ea3ae340ba86faf60aec1b9bdf'
local SHOP_ALLOW_BUYING = '40bf7168df8508ffc36cc4c15a72bcd3be4e60cea821470e42e3645a65ee68d4'
local SHOP_ALLOW_TESTING = '9883c3f2243ea60973e5b78fd9e5b91671bceadbb5e4b843b3991c2915b8a59b'
local SHOP_DISPLAY_PRICES = 'fb10cbab84a7d06ee46ad8fef2023bc576032d2167222227efa3fb345ac8019f'
local SHOP_AUTO_ROTATE = '25b403318037d6c07dc82cb7a6bcf7d57bbd43435d581fae12cc6aed6ef60520'
local SHOP_SELECT_VEHICLE = '1bcc7c96e11b8f2973ef460c7fb1f8b096681395b18df3b4ba0000140f6f5cc0'
local SHOP_CLOSE = 'ee6b5abaf19e4a622776baa1618ffa8113375a4808424277452d5fa4e02e5236'
local SHOP_ROTATE = '80cc7c1b03110b0073ba17eef452c0a94e9ef9943564bc9cbb0fc6ce188506f3'
local SHOP_ZOOM = '5c189504f6924a71a0cb586e38d55fcbc2be5baee35eef21f186ce1a9e7e7848'
local SHOP_COLOR = 'd584d2d3bd8b5adc757e85710cd0d4bf775d923395c66a3b4f7390fa95382a68'
local SHOP_PREVIEW_MOD = '793b968d80f25eb5fc8dd338a520343463ce5bd8e884da5e5ad7ff45a4f4c31d'
local SHOP_TEST = '16f24bd2f989422086c485aa48ca2b932187a713324de74b54445ba6ca983d40'
local SHOP_BUY = '4911bb2244791e138eb6da4471f7f31a38f94a41c174c03fa53742b6f1e3aee8'

local KEY_PICKUP, KEY_VEH_EXIT, KEY_REPAIR = 38, 75, 87

local catalogue = {}
local shopOpen = false
local testing = false

local function shopVehicle(dealer, offer, buying)
    local hash = GetHashKey(offer.model)
    if not IsModelValid(hash) or not IsModelInCdimage(hash) then return nil end
    local bounds = Config.Margins[dealer] or {}
    local max = math.min(tonumber(offer.staffMax) or 100000000, tonumber(bounds.max) or 100000000)
    local min = math.max(tonumber(offer.staffMin) or 0, tonumber(bounds.min) or 0)
    local name = offer.name
    if not name then
        name = GetLabelText(GetDisplayNameFromVehicleModel(hash))
        if name == 'NULL' then name = offer.model:gsub('^%l', string.upper) end
    end
    return {
        price = offer.price,
        weight = offer.weight,
        marginMax = buying and max or min,
        marginMin = min,
        class = GetVehicleClassFromName(hash),
        model = offer.model,
        name = name,
        link = Config.ImageUrl:format(offer.model),
        seats = offer.seats or GetVehicleModelNumberOfSeats(hash),
        maxSpeed = GetVehicleModelEstimatedMaxSpeed(hash) * 1.25,
        acceleration = GetVehicleModelAcceleration(hash) * 200,
        braking = GetVehicleModelMaxBraking(hash) * 100,
        agility = GetVehicleModelMaxTraction(hash) * 25
    }
end

local function showShop()
    shopOpen = true
    Joqer.SendNUI(SHOP_VEHICLES, catalogue)
    Joqer.SetFocus('concessionnaire', true, true)
end

local function hideShop()
    shopOpen = false
    Joqer.SendNUI(SHOP_VEHICLES, nil)
    Joqer.SetFocus('concessionnaire', false)
end

local function closeShop()
    hideShop()
    catalogue = {}
end

RegisterNetEvent('joqer:concessionnaire:open', function(dealer, buying, testingAllowed, prices)
    catalogue = {}
    for _, offer in ipairs(Config.Vehicles[dealer] or {}) do
        local entry = shopVehicle(dealer, offer, buying)
        if entry then catalogue[#catalogue + 1] = entry end
    end
    showShop()
    Joqer.SendNUI(SHOP_ALLOW_BUYING, buying)
    Joqer.SendNUI(SHOP_ALLOW_TESTING, testingAllowed)
    Joqer.SendNUI(SHOP_DISPLAY_PRICES, prices)
end)

RegisterNetEvent('joqer:concessionnaire:close', closeShop)

RegisterNetEvent('joqer:concessionnaire:testEnded', function()
    testing = false
end)

RegisterNetEvent('joqer:concessionnaire:fixVehicle', function(netId)
    if not NetworkDoesEntityExistWithNetworkId(netId) then return end
    local vehicle = NetToVeh(netId)
    if vehicle ~= 0 then SetVehicleFixed(vehicle) end
end)

local function runTest(model)
    local hash = GetHashKey(model)
    local isBoat = IsThisModelABoat(hash) or IsThisModelAnAmphibiousCar(hash) or IsThisModelAnAmphibiousQuadbike(hash)
    testing = true
    hideShop()
    TriggerServerEvent('joqer:concessionnaire:test', true, model, isBoat)
    local nextExit, nextRepair = 0, 0
    while testing do
        Wait(0)
        Joqer.Hud.ShowHelp('Appuyez sur ~38~ pour sortir du test\nAppuyez sur ~87~ pour réparer')
        DisableControlAction(0, KEY_VEH_EXIT, true)
        if IsControlJustPressed(0, KEY_PICKUP) and GetGameTimer() >= nextExit then
            nextExit = GetGameTimer() + 2000
            TriggerServerEvent('joqer:concessionnaire:test', false)
            break
        end
        if IsDisabledControlJustPressed(0, KEY_REPAIR) and GetGameTimer() >= nextRepair then
            nextRepair = GetGameTimer() + 2000
            TriggerServerEvent('joqer:concessionnaire:repairTest')
        end
    end
    testing = false
    if #catalogue > 0 then showShop() end
end

local function dollars(price)
    return ('$%d'):format(math.floor(price))
end

local function sell(target, model, margin, color)
    Joqer.CloseMenu()
    TriggerServerEvent('joqer:concessionnaire:sell', target, model, margin, color)
end

local function openSellMenu(vehicle, color)
    local price = tonumber(vehicle.price) or 0
    local minMargin = tonumber(vehicle.marginMin) or 0
    local maxMargin = tonumber(vehicle.marginMax) or 1000000000
    local margin = minMargin
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Sélectionner un joueur', items = {} }

    local here = GetEntityCoords(PlayerPedId())
    local myId = GetPlayerServerId(PlayerId())
    local nearby, ids = {}, {}
    for _, player in ipairs(GetActivePlayers()) do
        local serverId = GetPlayerServerId(player)
        local ped = GetPlayerPed(player)
        local distance = #(GetEntityCoords(ped) - here)
        if serverId ~= myId and distance < Config.BuyerDistance and IsEntityVisible(ped) then
            nearby[#nearby + 1] = { serverId = serverId, distance = distance }
            ids[#ids + 1] = serverId
        end
    end
    local names = #ids > 0 and Joqer.TriggerCallback('joqer:concessionnaire:names', ids) or {}

    local function build()
        local items = {
            { type = 'button', name = 'Prix usine', rightLabel = dollars(price) },
            {
                type = 'button',
                name = 'Marge',
                description = ('Marge minimum : %d\nMarge maximum : %d'):format(minMargin, maxMargin),
                rightLabel = dollars(margin),
                onSelect = function()
                    CreateThread(function()
                        local value = tonumber(Joqer.Input('Marge', nil, tostring(margin)))
                        if not value or value < 0 then return end
                        value = math.floor(value)
                        if value < minMargin then
                            return Joqer.Notify(('~r~Impossible de faire une marge plus petite que %s (%d)'):format(dollars(minMargin), value))
                        end
                        if value > maxMargin then
                            return Joqer.Notify(('~r~Impossible de faire une marge plus grande que %s (%d)'):format(dollars(maxMargin), value))
                        end
                        margin = value
                        build()
                        Joqer.RefreshMenu()
                    end)
                end
            },
            { type = 'subtitle', name = ('Prix total : %s'):format(dollars(price + margin)) }
        }
        for _, entry in ipairs(nearby) do
            items[#items + 1] = {
                type = 'button',
                name = ('(%.1fm) %s'):format(entry.distance, names and names[tostring(entry.serverId)] or '?'),
                onSelect = function() sell(entry.serverId, vehicle.model, margin, color) end
            }
        end
        items[#items + 1] = {
            type = 'button',
            name = 'Moi-même',
            onSelect = function()
                CreateThread(function()
                    local index = Joqer.Prompt({
                        title = 'Soi-même ?',
                        description = 'Êtes vous sûr de vous sélectionner vous même ? Les abus seront sanctionnés !'
                    })
                    if index == 2 then sell(myId, vehicle.model, margin, color) end
                end)
            end
        }
        menu.items = items
    end

    build()
    Joqer.OpenMenu(menu)
end

Joqer.RegisterNUI(SHOP_CLOSE, closeShop)

Joqer.RegisterNUI(SHOP_TEST, function(data)
    if testing or type(data) ~= 'table' or type(data.model) ~= 'string' then return end
    CreateThread(function() runTest(data.model) end)
end)

Joqer.RegisterNUI(SHOP_BUY, function(data)
    if type(data) ~= 'table' or type(data.selectedVehicle) ~= 'table' then return end
    closeShop()
    CreateThread(function() openSellMenu(data.selectedVehicle, data.color) end)
end)

Joqer.RegisterNUI(SHOP_SELECT_VEHICLE, function() end)
Joqer.RegisterNUI(SHOP_AUTO_ROTATE, function() end)
Joqer.RegisterNUI(SHOP_ROTATE, function() end)
Joqer.RegisterNUI(SHOP_ZOOM, function() end)
Joqer.RegisterNUI(SHOP_COLOR, function() end)
Joqer.RegisterNUI(SHOP_PREVIEW_MOD, function() end)

Joqer.RegisterClientCallback('joqer:concessionnaire:askPayment', function(price, title)
    local index = Joqer.Prompt({
        title = title,
        column = true,
        buttons = {
            { text = 'Annuler', color = 'red', icon = 'cancel' },
            { text = ('En espèce ($%d)'):format(Joqer.PlayerData.money.cash or 0), color = 'black', icon = 'wallet' },
            { text = ('Compte N°%d'):format(Joqer.PlayerData.character and Joqer.PlayerData.character.id or 0), color = 'black', icon = 'card' }
        }
    })
    if index == 2 then return 'cash' end
    if index == 3 then return 'bank' end
    Joqer.Notify('~r~Paiement annulé')
    return nil
end)

local dealerBlips = {}

local function refreshDealerBlips()
    for _, blip in ipairs(dealerBlips) do RemoveBlip(blip) end
    dealerBlips = {}
    for _, marker in pairs(Joqer.Markers.All()) do
        local p = marker.position
        if marker.action == 'test_vehicles' and type(p) == 'table' and (tonumber(p.routing) or 0) == 0 then
            local blip = AddBlipForCoord(p.x + 0.0, p.y + 0.0, (tonumber(p.z) or 0.0) + 0.0)
            SetBlipSprite(blip, Config.Blip.sprite)
            SetBlipColour(blip, Config.Blip.color)
            SetBlipScale(blip, Config.Blip.scale)
            SetBlipAsShortRange(blip, true)
            Joqer.SetBlipName(blip, Config.Blip.label)
            dealerBlips[#dealerBlips + 1] = blip
        end
    end
end

AddEventHandler('joqer:markers:changed', refreshDealerBlips)
