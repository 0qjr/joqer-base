Joqer.Vehicules = Joqer.Vehicules or {}

local STATE_IDLE, STATE_JOINED, STATE_RACING, STATE_RECORDING = 0, 1, 2, 3
local CHECKPOINT_RADIUS = 25.0
local CHECKPOINT_TYPE, CHECKPOINT_FINISH_TYPE = 45, 4
local MAX_CHECKPOINTS = 100
local WAYPOINT_SPRITE = 8
local INPUT_CONTEXT = 38
local KVP_KEY = 'joqer:races'
local START_OPTIONS = { { label = '30s', duration = 30000 }, { label = '5s', duration = 5000 } }

local races = {}
local current = { state = STATE_IDLE, index = 0, checkpoint = 0 }
local blips = {}
local recorded = {}
local startIndex = 1
local savedIndexes = {}

local function round(value)
    return math.floor(value * 10 + 0.5) / 10
end

local function drawText2D(text, x, y, scale)
    SetTextFont(4)
    SetTextScale(scale, scale)
    SetTextColour(255, 255, 255, 255)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

local function drawText3D(coords, text)
    SetDrawOrigin(coords.x, coords.y, coords.z, 0)
    drawText2D(text, 0.0, 0.0, 0.35)
    ClearDrawOrigin()
end

local function groundZ(x, y)
    local found, z = GetGroundZFor_3dCoord(x, y, 9999.9, false)
    if found then return z end
    return GetEntityCoords(PlayerPedId()).z
end

local function createBlip(index, point)
    local blip = AddBlipForCoord(point.x, point.y, point.z)
    ShowHeightOnBlip(blip, false)
    SetBlipColour(blip, 5)
    SetBlipAsShortRange(blip, true)
    ShowNumberOnBlip(blip, index)
    blips[index] = blip
end

local function routeTo(index)
    if not blips[index] then return end
    SetBlipRoute(blips[index], true)
    SetBlipRouteColour(blips[index], 5)
end

local function readWaypoint()
    if not IsWaypointActive() then return nil end
    local coords = GetBlipInfoIdCoord(GetFirstBlipInfoId(WAYPOINT_SPRITE))
    return { x = coords.x, y = coords.y, z = groundZ(coords.x, coords.y) }
end

local function vehicleOrNil()
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    return vehicle ~= 0 and vehicle or nil
end

local function cleanupRecording()
    for index in pairs(recorded) do
        if blips[index] then RemoveBlip(blips[index]) end
        blips[index] = nil
    end
    recorded = {}
end

local function cleanupRace()
    if current.index == 0 or not races[current.index] then return end
    local checkpoints = races[current.index].checkpoints
    for index, point in pairs(checkpoints) do
        if blips[index] then
            RemoveBlip(blips[index])
            blips[index] = nil
        end
        if point.handle then
            DeleteCheckpoint(point.handle)
            point.handle = nil
        end
    end
    if current.state == STATE_RACING then
        local last = checkpoints[#checkpoints]
        SetNewWaypoint(last.x, last.y)
    end
    local vehicle = vehicleOrNil()
    if vehicle then FreezeEntityPosition(vehicle, false) end
end

local function clearRace()
    if current.state == STATE_JOINED or current.state == STATE_RACING then
        cleanupRace()
        TriggerServerEvent('joqer:vehicules:leaveRace', current.index)
    end
    current.index = 0
    current.checkpoint = 0
    current.state = STATE_IDLE
end

local function addCheckpoint(point)
    local index = #recorded + 1
    local rounded = { x = round(point.x), y = round(point.y), z = round(point.z) }
    createBlip(index, rounded)
    recorded[index] = rounded
end

local function removeCheckpoint(position, radius)
    for index, point in ipairs(recorded) do
        if #(vector2(position.x, position.y) - vector2(point.x, point.y)) < radius then
            RemoveBlip(blips[index])
            table.remove(blips, index)
            table.remove(recorded, index)
            for i = index, #recorded do
                ShowNumberOnBlip(blips[i], i)
            end
            return true
        end
    end
    return false
end

local function loadRace(checkpoints)
    cleanupRecording()
    current.state = STATE_RECORDING
    for index, point in ipairs(checkpoints) do
        recorded[index] = { x = point.x, y = point.y, z = point.z }
        createBlip(index, recorded[index])
    end
    SetWaypointOff()
    routeTo(1)
end

local function startRecording()
    SetWaypointOff()
    clearRace()
    cleanupRecording()
    current.state = STATE_RECORDING
end

local function startRace(duration)
    local nearby = {}
    for _, player in ipairs(GetActivePlayers()) do
        nearby[#nearby + 1] = GetPlayerServerId(player)
    end
    local checkpoints = recorded
    if #checkpoints == 0 then
        local waypoint = readWaypoint()
        if waypoint then
            checkpoints = { { x = round(waypoint.x), y = round(waypoint.y), z = round(waypoint.z) } }
        end
    end
    if #checkpoints > 0 then
        local coords = GetEntityCoords(PlayerPedId())
        TriggerServerEvent('joqer:vehicules:createRace', duration, { x = coords.x, y = coords.y, z = coords.z }, checkpoints, nearby)
    else
        Joqer.Notify('~r~Course invalide')
    end
    current.state = STATE_IDLE
end

local function readSaved()
    return json.decode(GetResourceKvpString(KVP_KEY) or '') or {}
end

local function writeSaved(saved)
    SetResourceKvp(KVP_KEY, json.encode(saved))
end

local raceMenu

local function rebuild()
    local items = { { type = 'subtitle', name = 'Gestion course' } }
    if current.state == STATE_RECORDING then
        local labels = {}
        for index, option in ipairs(START_OPTIONS) do labels[index] = option.label end
        items[#items + 1] = { type = 'list', name = 'Démarrer la course', options = labels, index = startIndex,
            onChange = function(_, index) startIndex = index end,
            onSelect = function(item)
                startRace(START_OPTIONS[item.index or 1].duration)
                rebuild()
            end }
        items[#items + 1] = { type = 'button', name = 'Sauvegarder la course', rightLabel = '💾', onSelect = function()
            CreateThread(function()
                local name = Joqer.Input('Nom de la course')
                if not name then return end
                local saved = readSaved()
                saved[name:lower()] = recorded
                writeSaved(saved)
                Joqer.Notify('~g~Course sauvegardée !')
                rebuild()
                Joqer.RefreshMenu()
            end)
        end }
        items[#items + 1] = { type = 'button', name = 'Ajouter checkpoint', rightLabel = '➕', onSelect = function()
            addCheckpoint(GetEntityCoords(PlayerPedId()))
        end }
        items[#items + 1] = { type = 'button', name = 'Supprimer le checkpoint proche', rightLabel = '🗑️', onSelect = function()
            if removeCheckpoint(GetEntityCoords(PlayerPedId()), 10.0) then
                Joqer.Notify('~g~Checkpoint supprimé !')
            else
                Joqer.Notify('~r~Aucun checkpoint proche !')
            end
        end }
        items[#items + 1] = { type = 'button', name = 'Nettoyer les checkpoints', rightLabel = '❌', onSelect = function()
            clearRace()
            rebuild()
        end }
    elseif current.state == STATE_JOINED or current.state == STATE_RACING then
        items[#items + 1] = { type = 'button', name = 'Quitter la course', rightLabel = '❌', onSelect = function()
            clearRace()
            rebuild()
        end }
        items[#items + 1] = { type = 'button', name = 'Stopper la course', rightLabel = '❌', onSelect = function()
            TriggerServerEvent('joqer:vehicules:cancelRace')
        end }
    else
        items[#items + 1] = { type = 'button', name = 'Mode création de course', rightLabel = '🔧', onSelect = function()
            startRecording()
            Joqer.Notify('~g~Ouvrez votre carte et posez des points pour créer votre course')
            rebuild()
        end }
    end

    items[#items + 1] = { type = 'subtitle', name = 'Vos courses' }
    local saved = readSaved()
    local names = {}
    for name in pairs(saved) do names[#names + 1] = name end
    table.sort(names)
    if #names == 0 then
        items[#items + 1] = { type = 'button', name = 'Aucun(e)...', locked = true }
    end
    for _, name in ipairs(names) do
        items[#items + 1] = { type = 'list', name = name, options = { 'Utiliser', '~r~Supprimer' }, index = savedIndexes[name] or 1,
            onChange = function(_, index) savedIndexes[name] = index end,
            onSelect = function(item)
                if (item.index or 1) == 1 then
                    loadRace(saved[name])
                else
                    saved[name] = nil
                    writeSaved(saved)
                end
                rebuild()
            end }
    end
    raceMenu.items = items
end

function Joqer.Vehicules.RaceMenu()
    raceMenu = { title = JoqerConfig.ServerName, subtitle = 'Courses', items = {} }
    rebuild()
    return raceMenu
end

RegisterNetEvent('joqer:vehicules:raceAdded', function(index, delay, startCoords, checkpoints)
    races[index] = { startTime = GetGameTimer() + delay, startCoords = startCoords, checkpoints = checkpoints }
end)

RegisterNetEvent('joqer:vehicules:raceJoined', function(index)
    local race = races[index]
    if not race then return end
    current.index = index
    current.state = STATE_JOINED
    if #race.checkpoints == 0 then
        Joqer.Notify('~r~Course invalide (aucun checkpoint)')
        return
    end
    for i, point in ipairs(race.checkpoints) do
        createBlip(i, point)
    end
    SetWaypointOff()
    routeTo(1)
end)

RegisterNetEvent('joqer:vehicules:raceRemoved', function(index)
    if not races[index] then return end
    if index == current.index then
        cleanupRace()
        current.index = 0
        current.checkpoint = 0
        current.state = STATE_IDLE
    end
    races[index] = nil
end)

local function showCheckpoint(race)
    local point = race.checkpoints[current.checkpoint]
    local kind = current.checkpoint < #race.checkpoints and CHECKPOINT_TYPE or CHECKPOINT_FINISH_TYPE
    point.handle = CreateCheckpoint(kind, point.x, point.y, point.z, 0.0, 0.0, 0.0, CHECKPOINT_RADIUS, 255, 255, 0, 127, current.checkpoint)
    SetCheckpointCylinderHeight(point.handle, 2.0, 2.0, CHECKPOINT_RADIUS)
    routeTo(current.checkpoint)
end

local function tickRacing(race, coords)
    if current.checkpoint == 0 then
        current.checkpoint = 1
        showCheckpoint(race)
    else
        local point = race.checkpoints[current.checkpoint]
        if #(coords.xy - vector2(point.x, point.y)) < CHECKPOINT_RADIUS then
            RemoveBlip(blips[current.checkpoint])
            blips[current.checkpoint] = nil
            DeleteCheckpoint(point.handle)
            point.handle = nil
            if current.checkpoint == #race.checkpoints then
                PlaySoundFrontend(-1, 'ScreenFlash', 'WastedSounds', true)
                TriggerServerEvent('joqer:vehicules:finishRace', current.index)
                current.index = 0
                current.state = STATE_IDLE
                return
            end
            PlaySoundFrontend(-1, 'RACE_PLACED', 'HUD_AWARDS', true)
            current.checkpoint = current.checkpoint + 1
            showCheckpoint(race)
        end
    end

    local elapsed = (GetGameTimer() - race.startTime) / 1000.0
    local minutes = math.floor(elapsed / 60.0)
    drawText2D(('~y~%02d:%06.3f'):format(minutes, elapsed - 60.0 * minutes), 0.05, 0.725, 0.7)
    local target = race.checkpoints[current.checkpoint]
    local distance = math.floor(#(coords - vector3(target.x, target.y, 0.0)))
    drawText2D(('~y~CHECKPOINT %d/%d (%dm)'):format(current.checkpoint, #race.checkpoints, distance), 0.05, 0.765, 0.5)
end

local function tickJoined(race)
    local remaining = race.startTime - GetGameTimer()
    local vehicle = vehicleOrNil()
    local start = race.startCoords
    if remaining <= 0 then
        current.state = STATE_RACING
        current.checkpoint = 0
        if vehicle then FreezeEntityPosition(vehicle, false) end
        TriggerEvent('joqer:vehicules:stopwatchStart', vector3(start.x, start.y, groundZ(start.x, start.y)))
    elseif remaining <= 5000 then
        drawText2D(('~y~%d'):format(math.ceil(remaining / 1000.0)), 0.5, 0.4, 2.0)
        if vehicle then FreezeEntityPosition(vehicle, true) end
    else
        local z = groundZ(start.x, start.y)
        drawText3D(vector3(start.x, start.y, z + 1.0), ('Course~w~... Démarre dans ~y~%d~w~s'):format(math.ceil(remaining / 1000.0)))
        drawText3D(vector3(start.x, start.y, z + 0.8), 'En attente...')
    end
end

local function tickNearbyRaces(coords)
    local now = GetGameTimer()
    for index, race in pairs(races) do
        local start = race.startCoords
        if now < race.startTime and #(coords - vector3(start.x, start.y, start.z)) < 25.0 then
            local z = groundZ(start.x, start.y)
            drawText3D(vector3(start.x, start.y, z + 1.0), ('Course~w~... Démarre dans ~y~%d~w~s'):format(math.ceil((race.startTime - now) / 1000.0)))
            drawText3D(vector3(start.x, start.y, z + 0.8), 'Appuyez sur [~g~E~w~] pour rejoindre')
            if IsControlJustReleased(1, INPUT_CONTEXT) then
                TriggerServerEvent('joqer:vehicules:joinRace', index)
                break
            end
        end
    end
end

CreateThread(function()
    while true do
        local coords = GetEntityCoords(PlayerPedId())
        local race = races[current.index]
        if current.state == STATE_RACING and race then
            tickRacing(race, coords)
        elseif current.state == STATE_JOINED and race then
            tickJoined(race)
        elseif current.state ~= STATE_RACING and current.state ~= STATE_JOINED and next(races) then
            tickNearbyRaces(coords)
        end
        Wait((current.state == STATE_IDLE and not next(races)) and 250 or 0)
    end
end)

CreateThread(function()
    while true do
        Wait(100)
        if current.state == STATE_RECORDING then
            local waypoint = readWaypoint()
            if waypoint then
                SetWaypointOff()
                if not removeCheckpoint(waypoint, 1.0) then
                    if #recorded + 1 < MAX_CHECKPOINTS then
                        addCheckpoint(waypoint)
                    else
                        Joqer.Notify('~r~Maximum de 100 checkpoints atteint')
                    end
                end
            end
        elseif next(recorded) then
            cleanupRecording()
        end
    end
end)
