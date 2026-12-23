Joqer.Vehicules = Joqer.Vehicules or {}

local Config = JoqerConfig.Vehicules
local GARAGE_VISIBLE = 'd5b6c99991ee76b890d1521417ecdd2098f5359a218c8fba63027bec6eb0fdbb'
local GARAGE_VEHICLES = '41d2a393391400d650d78882f53275d085c15b7fe06808d64be6126c04c2014a'
local GARAGE_PREVIEW = '8fe9666e30c2f040f86a6760ca2dac8dd352d67ffe25ec47024d32deb06669b7'
local GARAGE_AUTO_ROTATE = 'eb49287fe624620a99e02b01d1972358c6f60b890968a67c3acd0076c940c039'
local GARAGE_CLOSE = '7fe877236ae5baeda4b37e642744e35e381e488e642567263c78ee884bb4efc4'
local GARAGE_ROTATE = '5f38b672c85110dec6c84106db2cab5bd54ed28f22bc7c911e7068adab8897f7'
local GARAGE_ZOOM = '2ec5ae1be964b5164b62fd5c2d9b001ce19bdc1cb8b9f7911a4e79210c67058d'
local GARAGE_RENAME = '2929974c9985ee596f22ced9c3caa00a9897a370ecf16fcac6e045fd9584befa'
local GARAGE_TAKE_OUT = '76689bee228271c7044d0e16e1620cea8386e9023f7c1d9cb39c0e534fb564c1'
local INTERACT_CONTROL = 51
local GARAGE_BLIP, IMPOUND_BLIP, IMPOUND_BLIP_COLOUR = 357, 67, 8
local DURATION_UNITS = { { 2592000, 'mois' }, { 86400, 'j' }, { 3600, 'h' }, { 60, 'min' }, { 1, 'sec' } }

local garageOpen = false
local impoundVehicles = {}
local impoundSearch

local function applyProps(vehicle, props)
    if props.primary then
        SetVehicleColours(vehicle, props.primary, props.secondary)
    end
    if props.pearl then
        SetVehicleExtraColours(vehicle, props.pearl, props.wheel)
    end
    if type(props.rgbcolor1) == 'table' then
        SetVehicleCustomPrimaryColour(vehicle, props.rgbcolor1[1], props.rgbcolor1[2], props.rgbcolor1[3])
    end
    if type(props.rgbcolor2) == 'table' then
        SetVehicleCustomSecondaryColour(vehicle, props.rgbcolor2[1], props.rgbcolor2[2], props.rgbcolor2[3])
    end
    if props.bodyHealth then
        SetVehicleBodyHealth(vehicle, props.bodyHealth + 0.0)
    end
    if props.engineHealth then
        SetVehicleEngineHealth(vehicle, props.engineHealth + 0.0)
    end
    if props.dirtLevel then
        SetVehicleDirtLevel(vehicle, props.dirtLevel + 0.0)
    end
end

local function modelClass(hash)
    if IsThisModelAHeli(hash) or IsThisModelAPlane(hash) then return 'air' end
    return GetVehicleClassFromName(hash) == 14 and 'boat' or 'ground'
end

local function garageVehicle(entry, hash)
    local make = GetMakeNameFromVehicleModel(hash)
    local display = GetDisplayNameFromVehicleModel(hash)
    local label = entry.label
    if not label and display ~= 'CARNOTFOUND' then
        label = GetLabelText(display)
        if label == 'NULL' then
            label = display
        end
    end
    return {
        vehicleId = entry.id,
        modelName = entry.model,
        plate = entry.plate,
        hasKey = true,
        vehicleBrand = make == 'CARNOTFOUND' and 'Inconnu' or GetLabelText(make),
        vehicleName = label or 'Inconnu',
        vehicleMaxSpeed = GetVehicleModelEstimatedMaxSpeed(hash) * 1.25,
        vehicleAcceleration = GetVehicleModelAcceleration(hash) * 200,
        vehicleBraking = GetVehicleModelMaxBraking(hash) * 100,
        vehicleTraction = GetVehicleModelMaxTraction(hash) * 25,
        link = Config.ImageUrl:format(entry.model:lower())
    }
end

local function closeGarage()
    garageOpen = false
    Joqer.SendNUI(GARAGE_VISIBLE, false)
    Joqer.SetFocus('garage', false)
end

RegisterNetEvent('joqer:vehicules:openGarage', function(entries, vehicleClass)
    local vehicles = {}
    for _, entry in ipairs(entries or {}) do
        local hash = GetHashKey(entry.model)
        if not vehicleClass or modelClass(hash) == vehicleClass then
            vehicles[#vehicles + 1] = garageVehicle(entry, hash)
        end
    end
    Joqer.SendNUI(GARAGE_VEHICLES, vehicles)
    Joqer.SendNUI(GARAGE_VISIBLE, true)
    garageOpen = true
    Joqer.SetFocus('garage', true, true)
end)

RegisterNetEvent('joqer:vehicules:vehicleOut', function(netId, props)
    if garageOpen then
        closeGarage()
    end
    local deadline = GetGameTimer() + 5000
    while not NetworkDoesEntityExistWithNetworkId(netId) and GetGameTimer() < deadline do
        Wait(50)
    end
    local vehicle = NetToVeh(netId)
    if vehicle == 0 then
        return
    end
    while not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < deadline do
        NetworkRequestControlOfEntity(vehicle)
        Wait(50)
    end
    applyProps(vehicle, props or {})
end)

Joqer.RegisterNUI(GARAGE_CLOSE, closeGarage)

Joqer.RegisterNUI(GARAGE_TAKE_OUT, function(data)
    TriggerServerEvent('joqer:vehicules:takeOut', tonumber(data.vehicleId))
end)

Joqer.RegisterNUI(GARAGE_RENAME, function(data)
    TriggerServerEvent('joqer:vehicules:rename', tonumber(data.vehicleId), data.newName)
end)

Joqer.RegisterNUI(GARAGE_PREVIEW, function() end)
Joqer.RegisterNUI(GARAGE_AUTO_ROTATE, function() end)
Joqer.RegisterNUI(GARAGE_ROTATE, function() end)
Joqer.RegisterNUI(GARAGE_ZOOM, function() end)

local function formatDuration(seconds)
    if seconds <= 0 then return ' 0s' end
    local text = ''
    for _, unit in ipairs(DURATION_UNITS) do
        if seconds >= unit[1] then
            local count = math.floor(seconds / unit[1])
            seconds = seconds - count * unit[1]
            text = text .. ' ' .. count .. unit[2]
        end
    end
    return text
end

local function matchesSearch(entry)
    return not impoundSearch or tostring(entry.vehicleId):find(impoundSearch, 1, true) ~= nil
        or entry.plate:lower():find(impoundSearch, 1, true) ~= nil or entry.modelName:lower():find(impoundSearch, 1, true) ~= nil
end

local function fillImpound(menu)
    if #impoundVehicles == 0 then
        menu.items = { { type = 'button', name = '~r~Aucun véhicule...', locked = true } }
        return
    end
    local items = {
        { type = 'button', name = impoundSearch and 'Supprimer la recherche en cours' or '~b~Rechercher', rightLabel = impoundSearch or '🔎', onSelect = function()
            if impoundSearch then
                impoundSearch = nil
                fillImpound(menu)
                return Joqer.RefreshMenu()
            end
            CreateThread(function()
                local term = Joqer.Input('Entrez un nom')
                if not term then return end
                impoundSearch = term:lower()
                fillImpound(menu)
                Joqer.RefreshMenu()
            end)
        end }
    }
    for _, entry in ipairs(impoundVehicles) do
        if matchesSearch(entry) then
            items[#items + 1] = {
                type = 'button',
                name = ('%d | %s | %s'):format(entry.vehicleId, entry.modelName, entry.plate),
                description = ('N°%d\nPlaque: %s\nModèle: %s\nTemps restant : %s'):format(entry.vehicleId, entry.plate, entry.modelName, formatDuration(entry.remaining)),
                rightLabel = ' ~g~$0~s~',
                locked = entry.remaining > 0,
                onSelect = function()
                    TriggerServerEvent('joqer:vehicules:retrieveImpound', entry.vehicleId)
                    Joqer.CloseMenu()
                end
            }
        end
    end
    menu.items = items
end

RegisterNetEvent('joqer:vehicules:openImpound', function(list)
    impoundVehicles = type(list) == 'table' and list or {}
    impoundSearch = nil
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Fourrière', items = {} }
    fillImpound(menu)
    Joqer.OpenMenu(menu)
end)

Joqer.RegisterClientCallback('joqer:vehicules:isModelValid', function(model)
    if type(model) ~= 'string' then
        return false
    end
    local hash = GetHashKey(model)
    return IsModelInCdimage(hash) ~= false and IsModelAVehicle(hash) ~= false
end)

Joqer.RegisterClientCallback('joqer:vehicules:modelType', function(model)
    local hash = GetHashKey(tostring(model))
    if IsThisModelAHeli(hash) then return 'heli' end
    if IsThisModelAPlane(hash) then return 'plane' end
    if IsThisModelABoat(hash) or IsThisModelAJetski(hash) then return 'boat' end
    if GetVehicleClassFromName(hash) == 14 then return 'submarine' end
    if IsThisModelABike(hash) or IsThisModelABicycle(hash) then return 'bike' end
    return 'automobile'
end)

local function addBlip(coords, sprite, colour, label)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, sprite)
    if colour then SetBlipColour(blip, colour) end
    SetBlipScale(blip, 0.7)
    SetBlipAsShortRange(blip, true)
    Joqer.SetBlipName(blip, label)
end

local function handlePoints(position, points, marker, prompt, event)
    local near = false
    for index, point in ipairs(points) do
        local distance = #(position - point.coords)
        if distance < Config.MarkerDistance then
            near = true
            marker(point.coords)
            if distance <= Config.InteractDistance then
                Joqer.Hud.ShowHelp(('Appuyez sur ~%d~ pour %s'):format(INTERACT_CONTROL, prompt))
                if IsControlJustPressed(0, INTERACT_CONTROL) then
                    TriggerServerEvent(event, index)
                end
            end
        end
    end
    return near
end

local function drawGarageMarker(coords)
    DrawMarker(1, coords.x, coords.y, coords.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 3.0, 3.0, 0.5, 255, 255, 255, 120, false, false, 2, false, nil, nil, false)
end

local function drawImpoundMarker(coords)
    DrawMarker(36, coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 0.8, 246, 68, 165, 180, false, false, 2, false, nil, nil, false)
end

CreateThread(function()
    for _, garage in ipairs(Config.Garages) do
        addBlip(garage.coords, GARAGE_BLIP, nil, garage.label)
    end
    for _, impound in ipairs(Config.Fourrieres) do
        addBlip(impound.coords, IMPOUND_BLIP, IMPOUND_BLIP_COLOUR, impound.label)
    end
    while true do
        local sleep = 500
        if Joqer.IsLoaded() and not garageOpen and not Joqer.IsMenuOpen() and not Joqer.HasFocus() then
            local position = GetEntityCoords(PlayerPedId())
            local nearGarage = handlePoints(position, Config.Garages, drawGarageMarker, 'ouvrir le garage', 'joqer:vehicules:useGarage')
            local nearImpound = handlePoints(position, Config.Fourrieres, drawImpoundMarker, 'accéder à votre fourrière', 'joqer:vehicules:useImpound')
            if nearGarage or nearImpound then
                sleep = 0
            end
        end
        Wait(sleep)
    end
end)
