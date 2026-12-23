Joqer.Custom = {}

local Config = JoqerConfig.Custom
local CUSTOMS_ALL = 127

local MOD_KEYS = {
    [0] = 'modSpoilers', 'modFrontBumper', 'modRearBumper', 'modSideSkirt', 'modExhaust', 'modFrame',
    'modGrille', 'modHood', 'modFender', 'modRightFender', 'modRoof', 'modEngine', 'modBrakes',
    'modTransmission', 'modHorns', 'modSuspension', 'modArmor', false, 'modTurbo', false,
    'modSmokeEnabled', false, 'modXenon', 'modFrontWheels', 'modBackWheels', 'modPlateHolder',
    'modVanityPlate', 'modTrimA', 'modOrnaments', 'modDashboard', 'modDial', 'modDoorSpeaker',
    'modSeats', 'modSteeringWheel', 'modShifterLeavers', 'modAPlate', 'modSpeakers', 'modTrunk',
    'modHydrolic', 'modEngineBlock', 'modAirFilter', 'modStruts', 'modArchCover', 'modAerials',
    'modTrimB', 'modTank', 'modWindows', 'modWindowsR', 'modStickers', 'modLightbar'
}

local TOGGLE_MODS = { [18] = true, [20] = true, [22] = true }

local LEVEL_MODS = { [11] = true, [12] = true, [13] = true, [15] = true }

local ALLOWED = {
    color1 = true, color2 = true, rgbcolor1 = true, rgbcolor2 = true, pearlescentColor = true, wheelColor = true,
    interiorColor = true, dashboardColor = true, plateIndex = true, wheels = true, windowTint = true,
    neonEnabled = true, neonColor = true, tyreSmokeColor = true, xenonColor = true, rgbXenonColor = true,
    modLivery = true, modRoofLivery = true, modFrontWheelsCustom = true, modBackWheelsCustom = true, extras = true
}
for _, key in pairs(MOD_KEYS) do
    if key then ALLOWED[key] = true end
end

local sessions = {}

local modelPrices = {}
for model, price in pairs(Config.ModelPrices) do
    modelPrices[GetHashKey(model)] = price
end

local function vehicleOf(netId)
    netId = tonumber(netId)
    local vehicle = netId and NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return nil end
    return vehicle
end

local function isNear(src, vehicle)
    local ped = GetPlayerPed(src)
    return ped ~= 0 and #(GetEntityCoords(ped) - GetEntityCoords(vehicle)) <= Config.Distance
end

local function isPlain(value)
    local kind = type(value)
    return kind == 'number' or kind == 'boolean'
end

local function cosmetic(props)
    local out = {}
    if type(props) ~= 'table' then return out end
    for key, value in pairs(props) do
        if ALLOWED[key] then
            if isPlain(value) then
                out[key] = value
            elseif type(value) == 'table' then
                local copy = {}
                for k, v in pairs(value) do
                    if isPlain(v) then copy[k] = v end
                end
                out[key] = copy
            end
        end
    end
    return out
end

local function same(a, b)
    if type(a) == 'boolean' then a = a and 1 or 0 end
    if type(b) == 'boolean' then b = b and 1 or 0 end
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

local function anyTrue(list)
    if type(list) ~= 'table' then return false end
    for _, value in pairs(list) do
        if value then return true end
    end
    return false
end

local function modelPriceOf(vehicle)
    return modelPrices[GetEntityModel(vehicle)] or Config.DefaultModelPrice
end

local function customsPrice(new, old, modelPrice)
    local total = 0
    local function add(kind, diff)
        local price = (Config.Prices[tostring(kind)] or 0) * (modelPrice / 100)
        if diff and diff > 0 and LEVEL_MODS[tonumber(kind) or -1] then price = price * diff end
        total = total + math.floor(price)
    end
    if not same(new.plateIndex, old.plateIndex) then add('plateIndex') end
    if not same(new.color1, old.color1) or not same(new.rgbcolor1, old.rgbcolor1) then add('color1') end
    if not same(new.color2, old.color2) or not same(new.rgbcolor2, old.rgbcolor2) then add('color2') end
    if not same(new.xenonColor, old.xenonColor) or not same(new.rgbXenonColor, old.rgbXenonColor) then add('xenonColor') end
    if not same(new.pearlescentColor, old.pearlescentColor) then add('pearlescentColor') end
    if not same(new.wheelColor, old.wheelColor) then add('wheelColor') end
    if not same(new.windowTint, old.windowTint) then
        add('windowTint', (tonumber(new.windowTint) or 0) - (tonumber(old.windowTint) or 0))
    end
    if not same(new.interiorColor, old.interiorColor) then add('interiorColor') end
    if anyTrue(new.neonEnabled) and not anyTrue(old.neonEnabled) then add('neonEnabled') end
    if not same(new.neonColor, old.neonColor) then add('neonColor') end
    if not same(new.extras, old.extras) then add('extras') end
    if not same(new.tyreSmokeColor, old.tyreSmokeColor) then add('tyreSmokeColor') end
    if new.modFrontWheelsCustom and not old.modFrontWheelsCustom then add('modFrontWheelsCustom') end
    if new.modBackWheelsCustom and not old.modBackWheelsCustom then add('modBackWheelsCustom') end
    if not same(new.modLivery, old.modLivery) then add('modLivery') end
    if not same(new.modRoofLivery, old.modRoofLivery) then add('modRoofLivery') end
    if not same(new.wheels, old.wheels)
        and (not same(new.modFrontWheels, old.modFrontWheels) or not same(new.modBackWheels, old.modBackWheels)) then
        add('wheels')
    end
    for index = 0, #MOD_KEYS do
        local key = MOD_KEYS[index]
        if key and not same(new[key], old[key]) then
            local nv, ov = new[key], old[key]
            if type(nv) == 'boolean' then nv = nv and 1 or 0 end
            if type(ov) == 'boolean' then ov = ov and 1 or 0 end
            add(index, (tonumber(nv) or 0) - (tonumber(ov) or 0))
        end
    end
    return total
end

local function knownOriginal(vehicle, claimed)
    local known = Entity(vehicle).state.vehicleProperties
    known = type(known) == 'table' and known or nil
    if not known and not Joqer.Vehicules.IsPersistent(vehicle) then return claimed end
    local out = {}
    for k, v in pairs(claimed) do out[k] = v end
    for k, v in pairs(known or {}) do out[k] = v end
    for index = 0, #MOD_KEYS do
        local key = MOD_KEYS[index]
        if key and (not known or known[key] == nil) then
            out[key] = TOGGLE_MODS[index] and false or -1
        end
    end
    return out
end

local function sendProps(vehicle, props)
    local owner = NetworkGetEntityOwner(vehicle)
    if owner and owner > 0 then
        TriggerClientEvent('joqer:custom:apply', owner, NetworkGetNetworkIdFromEntity(vehicle), props)
    end
end

local function applyCustoms(vehicle, props)
    Entity(vehicle).state:set('vehicleProperties', props, true)
    sendProps(vehicle, props)
    if not Joqer.Vehicules.IsPersistent(vehicle) then return end
    local plate = GetVehicleNumberPlateText(vehicle):match('^%s*(.-)%s*$')
    local row = MySQL.single.await('SELECT `id`, `props` FROM `joqer_vehicles` WHERE `plate` = ?', { plate })
    if not row then return end
    local saved = json.decode(row.props or '{}') or {}
    saved.custom = props
    MySQL.update.await('UPDATE `joqer_vehicles` SET `props` = ? WHERE `id` = ?', { json.encode(saved), row.id })
end

function Joqer.Custom.Clean(props)
    local out = cosmetic(props)
    return next(out) and out or nil
end

Joqer.Custom.Apply = applyCustoms

function Joqer.Custom.Open(src, customType, free)
    if not Joqer.GetCharacter(src) then return false end
    local ped = GetPlayerPed(src)
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 or GetPedInVehicleSeat(vehicle, -1) ~= ped then
        Joqer.Notify(src, '~r~Vous devez être au volant d\'un véhicule.')
        return false
    end
    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    CreateThread(function()
        local props = Joqer.TriggerClientCallback(src, 'joqer:custom:getProperties', netId)
        local current = vehicleOf(netId)
        if type(props) ~= 'table' or not current or not Joqer.GetPlayer(src) then return end
        sessions[src] = { netId = netId, original = knownOriginal(current, cosmetic(props)), free = free == true }
        TriggerClientEvent('joqer:custom:open', src, customType or CUSTOMS_ALL, netId, props, free == true, modelPriceOf(current))
        Joqer.Log('custom', '%s : atelier de customisation ouvert sur le véhicule %d', src, netId)
    end)
    return true
end

RegisterNetEvent('joqer:custom:preview', function(props)
    local session = sessions[source]
    local vehicle = session and vehicleOf(session.netId)
    if not vehicle or type(props) ~= 'table' then return end
    sendProps(vehicle, cosmetic(props))
end)

RegisterNetEvent('joqer:custom:cancel', function()
    local src = source
    local session = sessions[src]
    if not session then return end
    sessions[src] = nil
    local vehicle = vehicleOf(session.netId)
    if vehicle then sendProps(vehicle, session.original) end
end)

RegisterNetEvent('joqer:custom:confirm', function(props)
    local src = source
    local session = sessions[src]
    if not session then return end
    sessions[src] = nil
    local vehicle = vehicleOf(session.netId)
    if not vehicle or type(props) ~= 'table' or not isNear(src, vehicle) then return end
    props = cosmetic(props)
    local price = session.free and 0 or customsPrice(props, session.original, modelPriceOf(vehicle))
    if price > 0 and not Joqer.RemoveMoney(src, 'cash', price) then
        sendProps(vehicle, session.original)
        TriggerClientEvent('joqer:custom:close', src)
        Joqer.Notify(src, ('~r~Pas assez d\'argent liquide (%d $).'):format(price))
        return
    end
    applyCustoms(vehicle, props)
    if price > 0 then Joqer.Notify(src, ('Customisation payée : %d $'):format(price)) end
    Joqer.Log('custom', '%s : customisation du véhicule %d pour %d $', src, session.netId, price)
end)

AddEventHandler('playerDropped', function()
    sessions[source] = nil
end)

Joqer.Admin.Command(Config.Command, function(src)
    Joqer.Custom.Open(src, nil, true)
end)

CreateThread(function()
    Joqer.Markers.RegisterAction('customize_vehicle', function(src)
        Joqer.Custom.Open(src)
    end)
end)
