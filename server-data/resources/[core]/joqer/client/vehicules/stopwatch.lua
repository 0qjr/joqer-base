Joqer.Vehicules = Joqer.Vehicules or {}

local TIMER_BARS = '9cdd2b5155967b9e845a79c71878f2fd378a3e8ed262cef7609512c20ba6fd18'
local STATE_NONE, STATE_SET, STATE_START, STATE_STOP = 0, 1, 2, 3
local BARS_REFRESH_MS = 100

local zone = { state = STATE_NONE, radius = 5.0, checkpoint = nil, showCheckpoint = false, withRace = false }
local laps = { count = 0, best = nil, last = nil, current = nil, list = {} }
local lapStart = 0
local wasInside = false
local menuVisible = false
local barsShown = false
local nextBars = 0
local stopwatchMenu

local function now()
    return GetGameTimer() / 1000
end

local function resetLaps()
    laps = { count = 0, best = nil, last = nil, current = nil, list = {} }
end

local function formatTime(seconds)
    local fraction = seconds % 1
    local remaining = math.floor(seconds + 0.5)
    local text = ''
    if remaining <= 0 then text = ' ' .. remaining .. 's' end
    if remaining >= 3600 then
        local hours = math.floor(remaining / 3600)
        remaining = remaining - hours * 3600
        text = text .. ' ' .. hours .. 'h'
    end
    if remaining >= 60 then
        local minutes = math.floor(remaining / 60)
        remaining = remaining - minutes * 60
        text = text .. ' ' .. minutes .. 'min'
    end
    if remaining > 0 then text = text .. ' ' .. remaining .. 'sec' end
    if fraction > 0 then text = text .. ' ' .. math.floor(fraction * 1000) .. 'ms' end
    return text:sub(2)
end

local function timeOrNone(value)
    return value and formatTime(value) or 'Aucun(e)'
end

local function average()
    if laps.count == 0 then return nil end
    local total = 0
    for _, lap in ipairs(laps.list) do total = total + lap end
    return total / laps.count
end

local function drawZone(center, radius)
    DrawMarker(1, center.x, center.y, center.z - 5.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, radius * 2.0, radius * 2.0, 10.0, 255, 255, 255, 75, false, false, 2, false, nil, nil, false)
end

local function hideBars()
    if not barsShown then return end
    barsShown = false
    Joqer.SendNUI(TIMER_BARS, nil)
end

local function sendBars()
    local time = GetGameTimer()
    if time < nextBars then return end
    nextBars = time + BARS_REFRESH_MS
    barsShown = true
    Joqer.SendNUI(TIMER_BARS, {
        { type = 'text', title = 'Tour N°', text = tostring(laps.count) },
        { type = 'text', title = 'Meilleur temps', text = timeOrNone(laps.best) },
        { type = 'text', title = 'Dernier tour', text = timeOrNone(laps.last) },
        { type = 'text', title = 'Tour en cours', text = formatTime(now() - laps.current) }
    })
end

local function rebuild()
    local items = {
        { type = 'subtitle', name = 'Configuration' },
        { type = 'checkbox', name = 'Gérer la zone via une course', checked = zone.withRace, onChange = function(_, checked)
            zone.withRace = checked
            rebuild()
        end }
    }
    if not zone.withRace then
        items[#items + 1] = { type = 'button', name = zone.checkpoint and 'Supprimer la zone' or 'Placer la zone', onSelect = function()
            if zone.checkpoint then
                zone.state = STATE_NONE
                zone.checkpoint = nil
            else
                zone.state = STATE_SET
                zone.checkpoint = GetEntityCoords(PlayerPedId())
            end
            rebuild()
        end }
        items[#items + 1] = { type = 'button', name = 'Taille de la zone', onSelect = function()
            CreateThread(function()
                local radius = tonumber(Joqer.Input('Entrez la taille'))
                if radius then zone.radius = radius end
            end)
        end }
    end
    items[#items + 1] = { type = 'checkbox', name = 'Voir la zone quand le menu est fermé', checked = zone.showCheckpoint, onChange = function(_, checked)
        zone.showCheckpoint = checked
    end }

    items[#items + 1] = { type = 'subtitle', name = 'Gestion' }
    local running = zone.state == STATE_START
    items[#items + 1] = { type = 'button', name = running and '~r~Arrêter le chrono' or '~b~Démarrer le chrono', locked = not running and zone.withRace, onSelect = function()
        if running then
            lapStart = 0
            zone.state = STATE_STOP
            hideBars()
        else
            lapStart = now()
            zone.state = STATE_START
            resetLaps()
            laps.current = lapStart
        end
        Joqer.Notify(running and '⏱️ Chronomètre stoppé !' or '⏱️ Chronomètre lancé !')
        rebuild()
    end }

    local mean = average()
    items[#items + 1] = { type = 'subtitle', name = 'Stats' }
    items[#items + 1] = { type = 'button', name = 'Meilleur temps', rightLabel = timeOrNone(laps.best) }
    items[#items + 1] = { type = 'button', name = 'Dernier tour', rightLabel = timeOrNone(laps.last) }
    items[#items + 1] = { type = 'button', name = 'Temps moyen', rightLabel = (mean and mean > 0) and formatTime(mean) or 'Aucun(e)' }
    items[#items + 1] = { type = 'subtitle', name = 'Tous les temps' }
    if laps.count == 0 then
        items[#items + 1] = { type = 'button', name = 'Aucun(e)', locked = true }
    end
    for index, lap in ipairs(laps.list) do
        items[#items + 1] = { type = 'button', name = ('Tour N°%s'):format(index), rightLabel = formatTime(lap) }
    end
    stopwatchMenu.items = items
end

function Joqer.Vehicules.StopwatchMenu()
    stopwatchMenu = { title = JoqerConfig.ServerName, subtitle = 'Chronomètre', items = {}, onClose = function() menuVisible = false end }
    rebuild()
    menuVisible = true
    return stopwatchMenu
end

AddEventHandler('joqer:vehicules:stopwatchStart', function(checkpoint)
    if not zone.withRace or zone.state == STATE_START then return end
    lapStart = now()
    resetLaps()
    laps.current = lapStart
    zone.state = STATE_START
    zone.radius = zone.radius or 10.0
    zone.checkpoint = checkpoint or zone.checkpoint or GetEntityCoords(PlayerPedId())
    Joqer.Notify('⏱️ Chronomètre démarré via une course !')
    if menuVisible then
        rebuild()
        Joqer.RefreshMenu()
    end
end)

local function tickLap(coords)
    local center, radius = zone.checkpoint, zone.radius
    local dx, dy = coords.x - center.x, coords.y - center.y
    local inside = dx * dx + dy * dy <= radius * radius
    if not laps.current then laps.current = now() end
    if inside and not wasInside then
        local time = now()
        local elapsed = time - lapStart
        if elapsed > 5 and lapStart > 0 then
            lapStart = time
            if not laps.best or elapsed < laps.best then
                laps.best = elapsed
                Joqer.Notify('⏱️ Nouveau meilleur temps : ' .. formatTime(laps.best) .. ' !')
            end
            laps.last = elapsed
            laps.current = time
            laps.count = laps.count + 1
            laps.list[laps.count] = elapsed
            if menuVisible then
                rebuild()
                Joqer.RefreshMenu()
            end
        end
    end
    sendBars()
    wasInside = inside
end

CreateThread(function()
    while true do
        local sleep = 1000
        local ped = PlayerPedId()
        if menuVisible and Joqer.IsMenuOpen() and not zone.withRace then
            drawZone(zone.checkpoint or GetEntityCoords(ped), zone.radius or 5.0)
            sleep = 0
        end
        if zone.state ~= STATE_NONE then
            if zone.checkpoint and zone.radius and zone.showCheckpoint then
                drawZone(zone.checkpoint, zone.radius)
            end
            if zone.state == STATE_START and zone.checkpoint and zone.radius then
                tickLap(GetEntityCoords(ped))
            end
            sleep = 0
        end
        if zone.state ~= STATE_START then hideBars() end
        Wait(sleep)
    end
end)
