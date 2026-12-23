Joqer.Custom = {}

local Config = JoqerConfig.Custom

local UI = {
    OPEN = '9d57e01624e1ad95ccd5f42f46d6d6812a1830f89110e819882961b36a41d9f7',
    CLOSE = '23c883a9e1d461905cf0d62dc47aa4abe7d8bfb767be06708710269dbff28946',
    MAX_VALUES = 'b98063040d231e3b4d34ef5fb6e3c32e3ca6a2d1bc5b95727fc7ba6c53f1b20a',
    STATS = '82e676452fcbd95ce1558e7ce6ce7a2bbf5ef2837d33a7072edd344ad816d05e',
    MOD_NAMES = '85d1413cf6ec36e99d7544266955d078e4b261efc87903c2ce2598abfb8c5312',
    PREVIEW = 'aecc3917601ef3ec9549a6313f339ce446fdfe041007908d0b39b5c49cbc331b',
    CAMERA_ROTATE = 'defa7edd2d3043dbb3ddb1da32f2babd3e3ca49f798f5ca8811c486106d522d2',
    HOVER = 'b2b5e246104d56b11f2dfd3d049b59bdbd212af4c5f858b57d9e5a7b57fed589',
    CAMERA_VIEW = 'ce5fb0f6e033f2acf7932d668d1e1842c7604e37a9a2ea7853c48da7532e88e8',
    CAMERA_ZOOM = 'f408ef4fdfb57dc165076f53d19ab679bb15ac2cd3fef85db73bf102ef45a268',
    DOORS = '340a0a1909bfc44206653baf51922874a777b9c330baa55b6b6cf07a251ccb70',
    SMOKE = '2fba520801aaf1cc55c92bf907da77615fc185433473373d8f74cd771da24268',
    HONK = '788843dbd46914f29d564a4d92273d17728bc92b21a54ec81aedec1e3ec39487'
}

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

local VIEW_HEADINGS = { front = 180.0, side = 90.0, rear = 0.0, top = 0.0 }

local currentNetId
local honking, smoking, hovered = false, false, false
local rotateDir = 0
local lastRelay = 0

local function isRgb(color)
    return type(color) == 'table' and tonumber(color[1]) ~= nil and tonumber(color[2]) ~= nil and tonumber(color[3]) ~= nil
end

function Joqer.Custom.GetProperties(vehicle)
    local props = {}
    local color1, color2 = GetVehicleColours(vehicle)
    local pearl, wheel = GetVehicleExtraColours(vehicle)
    props.color1, props.color2, props.pearlescentColor, props.wheelColor = color1, color2, pearl, wheel
    if GetIsVehiclePrimaryColourCustom(vehicle) then
        local r, g, b = GetVehicleCustomPrimaryColour(vehicle)
        props.rgbcolor1 = { r, g, b }
    end
    if GetIsVehicleSecondaryColourCustom(vehicle) then
        local r, g, b = GetVehicleCustomSecondaryColour(vehicle)
        props.rgbcolor2 = { r, g, b }
    end
    props.interiorColor = GetVehicleInteriorColor(vehicle)
    props.dashboardColor = GetVehicleDashboardColor(vehicle)
    props.plateIndex = GetVehicleNumberPlateTextIndex(vehicle)
    props.wheels = GetVehicleWheelType(vehicle)
    props.windowTint = GetVehicleWindowTint(vehicle)
    props.neonEnabled = {}
    for side = 0, 3 do
        props.neonEnabled[side + 1] = IsVehicleNeonLightEnabled(vehicle, side)
    end
    props.neonColor = table.pack(GetVehicleNeonLightsColour(vehicle))
    props.neonColor.n = nil
    props.tyreSmokeColor = table.pack(GetVehicleTyreSmokeColor(vehicle))
    props.tyreSmokeColor.n = nil
    props.xenonColor = GetVehicleXenonLightsColor(vehicle)
    local hasCustomXenon, xr, xg, xb = GetVehicleXenonLightsCustomColor(vehicle)
    if hasCustomXenon then
        props.rgbXenonColor = { xr, xg, xb }
    end
    props.modLivery = GetVehicleLivery(vehicle)
    props.modRoofLivery = GetVehicleRoofLivery(vehicle)
    props.modFrontWheelsCustom = GetVehicleModVariation(vehicle, 23)
    props.modBackWheelsCustom = GetVehicleModVariation(vehicle, 24)
    props.extras = {}
    for id = 0, 20 do
        if DoesExtraExist(vehicle, id) then
            props.extras[tostring(id)] = IsVehicleExtraTurnedOn(vehicle, id)
        end
    end
    for index = 0, #MOD_KEYS do
        local key = MOD_KEYS[index]
        if key then
            if TOGGLE_MODS[index] then
                props[key] = IsToggleModOn(vehicle, index)
            else
                props[key] = GetVehicleMod(vehicle, index)
            end
        end
    end
    return props
end

function Joqer.Custom.SetProperties(vehicle, props)
    SetVehicleModKit(vehicle, 0)
    if props.wheels then SetVehicleWheelType(vehicle, props.wheels) end
    for index = 0, #MOD_KEYS do
        local key = MOD_KEYS[index]
        if key and props[key] ~= nil then
            if TOGGLE_MODS[index] then
                ToggleVehicleMod(vehicle, index, props[key] == true)
            elseif index == 23 then
                SetVehicleMod(vehicle, index, props[key], props.modFrontWheelsCustom == true)
            elseif index == 24 then
                SetVehicleMod(vehicle, index, props[key], props.modBackWheelsCustom == true)
            else
                SetVehicleMod(vehicle, index, props[key], false)
            end
        end
    end
    local color1, color2 = GetVehicleColours(vehicle)
    SetVehicleColours(vehicle, props.color1 or color1, props.color2 or color2)
    local pearl, wheel = GetVehicleExtraColours(vehicle)
    SetVehicleExtraColours(vehicle, props.pearlescentColor or pearl, props.wheelColor or wheel)
    if isRgb(props.rgbcolor1) then
        SetVehicleCustomPrimaryColour(vehicle, props.rgbcolor1[1], props.rgbcolor1[2], props.rgbcolor1[3])
    else
        ClearVehicleCustomPrimaryColour(vehicle)
    end
    if isRgb(props.rgbcolor2) then
        SetVehicleCustomSecondaryColour(vehicle, props.rgbcolor2[1], props.rgbcolor2[2], props.rgbcolor2[3])
    else
        ClearVehicleCustomSecondaryColour(vehicle)
    end
    if props.interiorColor then SetVehicleInteriorColor(vehicle, props.interiorColor) end
    if props.dashboardColor then SetVehicleDashboardColor(vehicle, props.dashboardColor) end
    if props.plateIndex then SetVehicleNumberPlateTextIndex(vehicle, props.plateIndex) end
    if props.windowTint then SetVehicleWindowTint(vehicle, props.windowTint) end
    if type(props.neonEnabled) == 'table' then
        for side = 0, 3 do
            SetVehicleNeonLightEnabled(vehicle, side, props.neonEnabled[side + 1] == true)
        end
    end
    if isRgb(props.neonColor) then
        SetVehicleNeonLightsColour(vehicle, props.neonColor[1], props.neonColor[2], props.neonColor[3])
    end
    if isRgb(props.tyreSmokeColor) then
        SetVehicleTyreSmokeColor(vehicle, props.tyreSmokeColor[1], props.tyreSmokeColor[2], props.tyreSmokeColor[3])
    end
    SetVehicleXenonLightsColor(vehicle, props.xenonColor or 255)
    if isRgb(props.rgbXenonColor) then
        SetVehicleXenonLightsCustomColor(vehicle, props.rgbXenonColor[1], props.rgbXenonColor[2], props.rgbXenonColor[3])
    else
        ClearVehicleXenonLightsCustomColor(vehicle)
    end
    if props.modLivery then SetVehicleLivery(vehicle, props.modLivery) end
    if props.modRoofLivery then SetVehicleRoofLivery(vehicle, props.modRoofLivery) end
    if type(props.extras) == 'table' then
        for id, enabled in pairs(props.extras) do
            id = tonumber(id)
            if id and DoesExtraExist(vehicle, id) then
                SetVehicleExtra(vehicle, id, enabled ~= true)
            end
        end
    end
end

local function currentVehicle()
    if not currentNetId or not NetworkDoesEntityExistWithNetworkId(currentNetId) then return nil end
    local vehicle = NetworkGetEntityFromNetworkId(currentNetId)
    return DoesEntityExist(vehicle) and vehicle or nil
end

local function release()
    currentNetId = nil
    honking, smoking, hovered, rotateDir = false, false, false, 0
end

Joqer.RegisterClientCallback('joqer:custom:getProperties', function(netId)
    if not NetworkDoesEntityExistWithNetworkId(netId) then return nil end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    return DoesEntityExist(vehicle) and Joqer.Custom.GetProperties(vehicle) or nil
end)

Joqer.RegisterNUI(UI.MAX_VALUES, function()
    local vehicle = currentVehicle()
    if not vehicle then return {} end
    SetVehicleModKit(vehicle, 0)
    local values = {}
    for index = 0, 50 do
        values[tostring(index)] = GetNumVehicleMods(vehicle, index) - 1
    end
    values['48'] = math.max(GetNumVehicleMods(vehicle, 48), GetVehicleLiveryCount(vehicle)) - 1
    values['100'] = GetVehicleRoofLiveryCount(vehicle) - 1
    return values
end)

Joqer.RegisterNUI(UI.STATS, function()
    local vehicle = currentVehicle()
    if not vehicle then return {} end
    return {
        speed = GetVehicleEstimatedMaxSpeed(vehicle) * 1.25,
        acceleration = GetVehicleAcceleration(vehicle) * 200,
        braking = GetVehicleMaxBraking(vehicle) * 100,
        handling = GetVehicleMaxTraction(vehicle) * 25
    }
end)

Joqer.RegisterNUI(UI.MOD_NAMES, function()
    local vehicle = currentVehicle()
    if not vehicle then return { armed = false, names = {} } end
    SetVehicleModKit(vehicle, 0)
    local names = {}
    for index = 0, 49 do
        local labels = {}
        for value = 0, GetNumVehicleMods(vehicle, index) - 1 do
            local label = GetModTextLabel(vehicle, index, value)
            if label and label ~= '' and label ~= 'NULL' then
                local text = GetLabelText(label)
                labels[tostring(value)] = text ~= 'NULL' and text or label
            end
        end
        if next(labels) then names[tostring(index)] = labels end
    end
    return { armed = DoesVehicleHaveWeapons(vehicle), names = names }
end)

Joqer.RegisterNUI(UI.PREVIEW, function(props)
    local vehicle = currentVehicle()
    if not vehicle or type(props) ~= 'table' then return end
    if NetworkHasControlOfEntity(vehicle) then
        Joqer.Custom.SetProperties(vehicle, props)
    elseif GetGameTimer() - lastRelay >= 200 then
        lastRelay = GetGameTimer()
        TriggerServerEvent('joqer:custom:preview', props)
    end
end)

Joqer.RegisterNUI(UI.CLOSE, function(data)
    if not currentNetId then return end
    if type(data) == 'table' and data.confirm then
        TriggerServerEvent('joqer:custom:confirm', data.properties)
    else
        TriggerServerEvent('joqer:custom:cancel')
    end
    release()
end)

Joqer.RegisterNUI(UI.DOORS, function(data)
    local vehicle = currentVehicle()
    if not vehicle then return end
    for door = 0, 10 do
        if type(data) == 'table' and data.doors then
            SetVehicleDoorOpen(vehicle, door, false, false)
        else
            SetVehicleDoorShut(vehicle, door, false)
        end
    end
end)

Joqer.RegisterNUI(UI.HONK, function(data)
    honking = type(data) == 'table' and data.honking == true
    if not honking then return end
    CreateThread(function()
        while honking and currentNetId do
            SetControlNormal(0, 86, 1.0)
            Wait(0)
        end
    end)
end)

Joqer.RegisterNUI(UI.SMOKE, function(data)
    smoking = type(data) == 'table' and data.smoking == true
    if not smoking then return end
    CreateThread(function()
        local startedAt = GetGameTimer()
        while smoking and currentNetId do
            SetControlNormal(0, 72, 1.0)
            SetControlNormal(0, 71, 1.0)
            if GetGameTimer() - startedAt > 5000 then
                SetControlNormal(0, 72, 0.0)
                SetControlNormal(0, 71, 0.0)
                Wait(1000)
                startedAt = GetGameTimer()
            end
            Wait(0)
        end
    end)
end)

Joqer.RegisterNUI(UI.HOVER, function(data)
    hovered = type(data) == 'table' and data.hovered == true
end)

Joqer.RegisterNUI(UI.CAMERA_ROTATE, function(data)
    rotateDir = type(data) == 'table' and tonumber(data.dir) or 0
end)

Joqer.RegisterNUI(UI.CAMERA_VIEW, function(data)
    local view = type(data) == 'table' and data.view
    if view == 'inside' then
        SetFollowVehicleCamViewMode(4)
        return
    end
    local heading = VIEW_HEADINGS[view]
    if not heading then return end
    if GetFollowVehicleCamViewMode() == 4 then SetFollowVehicleCamViewMode(1) end
    SetGameplayCamRelativeHeading(heading)
    SetGameplayCamRelativePitch(view == 'top' and -60.0 or 0.0, 1.0)
end)

Joqer.RegisterNUI(UI.CAMERA_ZOOM, function(data)
    local delta = type(data) == 'table' and tonumber(data.delta) or 0
    local mode = GetFollowVehicleCamViewMode()
    if mode == 4 then mode = 1 end
    SetFollowVehicleCamViewMode(math.max(0, math.min(2, mode - delta)))
end)

local DISABLED_CONTROLS = {
    12, 13, 14, 15, 16, 17, 21, 22, 23, 24, 25, 30, 31, 32, 33, 34, 35, 36, 37, 38, 44, 45, 47, 50, 55, 59, 60,
    61, 62, 63, 64, 65, 69, 70, 75, 76, 81, 82, 91, 92, 99, 106, 114, 115, 121, 122, 135, 140, 199, 200, 245, 246, 257
}

RegisterNetEvent('joqer:custom:open', function(customType, netId, props, free, modelPrice)
    if not NetworkDoesEntityExistWithNetworkId(netId) then return end
    currentNetId = netId
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    local prices = {}
    for kind, value in pairs(Config.Prices) do
        prices['vehiclecustoms.' .. kind .. '.default'] = free and 0 or value
    end
    Joqer.SetFocus('vehiclecustoms', true, true, true)
    Joqer.SendNUI(UI.OPEN, {
        properties = props,
        vehicleModel = GetEntityArchetypeName(vehicle):lower(),
        prices = prices,
        modelPrice = not free and modelPrice or nil,
        customType = customType
    })
    CreateThread(function()
        local dragging = false
        local width, height = GetActiveScreenResolution()
        while currentNetId do
            local cursorX, cursorY = GetNuiCursorPosition()
            local x, y = cursorX / width, cursorY / height
            if x >= 0.31 and not hovered and IsDisabledControlJustPressed(0, 24) then dragging = true end
            if IsDisabledControlJustReleased(0, 24) then dragging = false end
            if not dragging and x > 0.02 and x < 0.98 and y > 0.02 and y < 0.98 then
                DisableControlAction(0, 1, true)
                DisableControlAction(0, 2, true)
            end
            for _, control in ipairs(DISABLED_CONTROLS) do
                DisableControlAction(0, control, true)
            end
            if not smoking then
                DisableControlAction(0, 71, true)
                DisableControlAction(0, 72, true)
            end
            if rotateDir ~= 0 then
                SetGameplayCamRelativeHeading(GetGameplayCamRelativeHeading() + rotateDir * 1.5)
            end
            Wait(0)
        end
        Joqer.SetFocus('vehiclecustoms', false)
    end)
end)

RegisterNetEvent('joqer:custom:close', function()
    release()
    Joqer.SendNUI(UI.CLOSE, {})
end)

RegisterNetEvent('joqer:custom:apply', function(netId, props)
    if type(props) ~= 'table' or not NetworkDoesEntityExistWithNetworkId(netId) then return end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if DoesEntityExist(vehicle) then Joqer.Custom.SetProperties(vehicle, props) end
end)

local applied = {}

AddStateBagChangeHandler('vehicleProperties', nil, function(bagName, _, value)
    if type(value) ~= 'table' then return end
    CreateThread(function()
        local deadline = GetGameTimer() + 5000
        local vehicle = GetEntityFromStateBagName(bagName)
        while vehicle == 0 and GetGameTimer() < deadline do
            Wait(100)
            vehicle = GetEntityFromStateBagName(bagName)
        end
        if vehicle == 0 then return end
        applied[vehicle] = nil
        if NetworkHasControlOfEntity(vehicle) then
            Joqer.Custom.SetProperties(vehicle, value)
            applied[vehicle] = true
        end
    end)
end)

CreateThread(function()
    while true do
        Wait(1000)
        local seen = {}
        for _, vehicle in ipairs(GetGamePool('CVehicle')) do
            seen[vehicle] = true
            if not applied[vehicle] and NetworkGetEntityIsNetworked(vehicle) and NetworkHasControlOfEntity(vehicle) then
                local props = Entity(vehicle).state.vehicleProperties
                if type(props) == 'table' then Joqer.Custom.SetProperties(vehicle, props) end
                applied[vehicle] = true
            end
        end
        for vehicle in pairs(applied) do
            if not seen[vehicle] then applied[vehicle] = nil end
        end
    end
end)
