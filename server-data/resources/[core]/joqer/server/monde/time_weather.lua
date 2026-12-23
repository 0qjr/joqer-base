local Config = JoqerConfig.Admin

local TICK_MS, NIGHT_TICK_MS = 2000, 400
local DAY_START, NIGHT_START = 4, 22
local BOOT_HOUR = 9
local TRANSITION_S = 60.0
local LAYERS = { 'SnowLayer', 'WetLayer' }

local TOGGLES = {
    NpcBlocked = true,
    DisableTrain = true,
    AutoReload = true,
    Headshot = true,
    DisableVehicleKers = true,
    CayoIsland = true,
    CarrierIpls = true,
    AlarmPrison = true,
    AlarmZancudo = true,
    DisableCarjacking = true,
    DisableCarjackEvents = true,
    VehicleAlarmPolice = true,
    NoRightPeek = true,
    AllowStrafe = true,
    RagdollDamage = true,
    AntiCarkill = true,
    BikeHit = true,
    ExplosionOpens = true,
    SearchAnim = true,
    DisableAfk = true,
    HideDisconnected = true,
    DisableSelling = true,
    DisableIllegalEvents = true,
    DisableAds = true,
    DisableDispatch = true,
    DisableRadios = true,
    StaffOnlyProps = true,
    StaffOnlyTexts = true,
    DisableSnowballs = true
}

local ACTIVE_BY_DEFAULT = { DisableCarjacking = true, VehicleAlarmPolice = true, AllowStrafe = true, BikeHit = true, SearchAnim = true }

Joqer.Monde = {}

local MEANINGS = {
    dispatch = '!DisableDispatch', alarme_police = 'VehicleAlarmPolice', fouille_anim = 'SearchAnim', vente = '!DisableSelling',
    evenements_illegaux = '!DisableIllegalEvents', annonces = '!DisableAds', radios = '!DisableRadios', props_staff = 'StaffOnlyProps',
    textes_staff = 'StaffOnlyTexts', masquer_deconnexions = 'HideDisconnected', vol_vehicule = '!DisableCarjackEvents',
    explosion_ouvre = 'ExplosionOpens', afk = '!DisableAfk'
}

function Joqer.Monde.Actif(name)
    local key = MEANINGS[name]
    if key:sub(1, 1) == '!' then return GlobalState[key:sub(2)] ~= true end
    return GlobalState[key] == true
end

local WEATHERS = {}
for _, weather in ipairs(Config.Weathers) do WEATHERS[weather[1]] = true end

local function save(key, value)
    MySQL.query.await('INSERT INTO `joqer_world_settings` (`key`, `value`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `value` = VALUES(`value`)', { key, json.encode({ value = value }) })
end

local function setState(key, value)
    GlobalState[key] = value
    save(key, value)
end

local function validWeather(weather)
    local base = weather
    for _, layer in ipairs(LAYERS) do base = base:gsub(layer, '') end
    return WEATHERS[base] == true
end

local function applyWeather(weather, transition)
    GlobalState.WeatherTransitionTime = transition
    setState('Weather', weather)
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_world_settings` (
        `key` VARCHAR(64) NOT NULL,
        `value` LONGTEXT NOT NULL,
        PRIMARY KEY (`key`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    local saved = {}
    for _, row in ipairs(MySQL.query.await('SELECT `key`, `value` FROM `joqer_world_settings`') or {}) do
        local decoded = json.decode(row.value)
        if type(decoded) == 'table' then saved[row.key] = decoded.value end
    end
    for key in pairs(TOGGLES) do
        if saved[key] == nil then GlobalState[key] = ACTIVE_BY_DEFAULT[key] == true else GlobalState[key] = saved[key] == true end
    end
    GlobalState.NpcDensity = tonumber(saved.NpcDensity) or 1.0
    GlobalState.Blackout = saved.Blackout == true
    GlobalState.FreezeTime = saved.FreezeTime == true
    local clock = GlobalState.FreezeTime and tonumber(saved.FrozenClock) or BOOT_HOUR * 60
    GlobalState.TimeHour = math.floor(clock / 60) % 24
    GlobalState.TimeMinute = math.floor(clock % 60)
    GlobalState.DynamicWeatherEnabled = saved.DynamicWeatherEnabled == true
    GlobalState.WeatherTransitionTime = TRANSITION_S
    GlobalState.Weather = type(saved.Weather) == 'string' and validWeather(saved.Weather) and saved.Weather or 'Clear'
end)

local function isNight(hour)
    return hour >= NIGHT_START or hour < DAY_START
end

CreateThread(function()
    while true do
        Wait(isNight(GlobalState.TimeHour or 0) and NIGHT_TICK_MS or TICK_MS)
        if GlobalState.TimeHour and not GlobalState.FreezeTime then
            local minute = (GlobalState.TimeMinute or 0) + 1
            if minute >= 60 then
                minute = 0
                GlobalState.TimeHour = (GlobalState.TimeHour + 1) % 24
            end
            GlobalState.TimeMinute = minute
        end
    end
end)

local CYCLE_TICK_MS = 15000
local cycle = { anchor = nil, anchorDate = nil }

local function hashOf(text)
    local value = math.floor(GetHashKey(text)) & 0xFFFFFFFF
    return value >= 0x80000000 and value - 0x100000000 or value
end

local function pick(weights, seed)
    local keys, total = {}, 0
    for key, value in pairs(weights) do
        if value > 0 then
            keys[#keys + 1] = key
            total = total + value
        end
    end
    if total <= 0 then return 'Clear' end
    table.sort(keys)
    local roll = seed % total + 1
    for _, key in ipairs(keys) do
        if roll - weights[key] <= 0 then return key end
    end
    return 'Clear'
end

local function weightsFor(month, previous)
    local settings = Config.WeatherCycle
    local weights = {}
    for key, value in pairs(settings.BaseWeights) do weights[key] = value end
    if settings.WinterMonths[month] then
        for key, value in pairs(settings.WinterWeights) do weights[key] = (weights[key] or 0) + value end
    end
    if previous and settings.TransitionModifiers[previous] then
        for key, value in pairs(settings.TransitionModifiers[previous]) do weights[key] = (weights[key] or 0) + value end
    end
    if month == 12 or month == 1 then
        weights.Snowlight = math.max(weights.Snowlight or 0, 1)
        weights.Blizzard = weights.Blizzard or 0
    else
        weights.Snowlight, weights.Blizzard = 0, 0
        if weights.Xmas then weights.Xmas = 0 end
    end
    return weights
end

local function dayChain(year, month, day, anchor)
    local step = math.max(1, Config.WeatherCycle.SlotMinutes)
    local previous = anchor or pick(weightsFor(month, nil), hashOf(('%04d-%02d-%02d-init'):format(year, month, day)))
    local chain = {}
    for slot = 0, math.floor(1439 / step) do
        previous = pick(weightsFor(month, previous), hashOf(('%04d-%02d-%02d-%02d'):format(year, month, day, slot)))
        chain[slot + 1] = previous
    end
    return chain
end

local function rollAnchor(date)
    if cycle.anchorDate == date then return end
    if cycle.anchorDate then
        local year, month, day = cycle.anchorDate:match('(%d+)-(%d+)-(%d+)')
        local chain = dayChain(tonumber(year), tonumber(month), tonumber(day), cycle.anchor)
        cycle.anchor = chain[#chain]
    else
        cycle.anchor = nil
    end
    cycle.anchorDate = date
    save('WeatherCycleState', cycle)
end

local function applySlot()
    if not GlobalState.DynamicWeatherEnabled then return end
    local now = os.date('*t')
    rollAnchor(('%04d-%02d-%02d'):format(now.year, now.month, now.day))
    local chain = dayChain(now.year, now.month, now.day, cycle.anchor)
    local minutes = (GlobalState.TimeHour or 12) * 60 + (GlobalState.TimeMinute or 0)
    local weather = chain[math.floor(minutes / math.max(1, Config.WeatherCycle.SlotMinutes)) + 1] or chain[#chain]
    if weather and GlobalState.Weather ~= weather then
        applyWeather(weather, TRANSITION_S)
        Joqer.Log('monde', 'météo dynamique -> %s', weather)
    end
end

Joqer.OnDatabaseReady(function()
    CreateThread(function()
        while not GlobalState.Weather do Wait(500) end
        local saved = MySQL.scalar.await('SELECT `value` FROM `joqer_world_settings` WHERE `key` = ?', { 'WeatherCycleState' })
        local decoded = saved and json.decode(saved)
        if type(decoded) == 'table' and type(decoded.value) == 'table' then
            cycle.anchor = type(decoded.value.anchor) == 'string' and decoded.value.anchor or nil
            cycle.anchorDate = type(decoded.value.anchorDate) == 'string' and decoded.value.anchorDate or nil
        end
        while true do
            applySlot()
            Wait(CYCLE_TICK_MS)
        end
    end)
end)

local command = Joqer.Admin.Command

command('worldhour', function(src, args)
    local hour = tonumber(args[1])
    if not hour then return end
    hour = math.floor(hour) % 24
    GlobalState.TimeHour = hour
    GlobalState.TimeMinute = 0
    if GlobalState.FreezeTime then save('FrozenClock', hour * 60) end
    Joqer.Log('monde', '%s : heure -> %02d:00', src, hour)
end, { hidden = true })

command('worldfreeze', function(src, args)
    setState('FreezeTime', args[1] == '1')
    save('FrozenClock', (GlobalState.TimeHour or 0) * 60 + (GlobalState.TimeMinute or 0))
    Joqer.Log('monde', '%s : heure figée -> %s', src, tostring(GlobalState.FreezeTime))
end, { hidden = true })

command('worldblackout', function(src)
    setState('Blackout', not GlobalState.Blackout)
    Joqer.Log('monde', '%s : blackout -> %s', src, tostring(GlobalState.Blackout))
end, { hidden = true })

command('worldstate', function(src, args)
    local key = args[1]
    if not TOGGLES[key] then return end
    setState(key, args[2] == '1')
    Joqer.Log('monde', '%s : %s -> %s', src, key, tostring(GlobalState[key]))
end, { hidden = true })

command('worlddensity', function(src, args)
    local percent = tonumber(args[1])
    if not percent then return end
    setState('NpcDensity', math.max(0, math.min(100, percent)) / 100)
    Joqer.Log('monde', '%s : densité PNJ -> %d %%', src, math.floor(GlobalState.NpcDensity * 100 + 0.5))
end, { hidden = true })

command('worldweather', function(src, args)
    local weather = args[1]
    if not weather or not validWeather(weather) then return end
    if GlobalState.DynamicWeatherEnabled then
        setState('DynamicWeatherEnabled', false)
        Joqer.Admin.Say(src, '~o~Météo dynamique désactivée : la météo choisie est conservée.', 5000)
    end
    local transition = tonumber(args[2])
    applyWeather(weather, transition and math.max(0.0, math.min(600.0, transition)) or TRANSITION_S)
    Joqer.Log('monde', '%s : météo -> %s', src, weather)
end, { hidden = true })

command('worlddynamic', function(src, args)
    setState('DynamicWeatherEnabled', args[1] == '1')
    applySlot()
    Joqer.Log('monde', '%s : météo dynamique -> %s', src, tostring(GlobalState.DynamicWeatherEnabled))
end, { hidden = true })

command('worldlightning', function(src)
    TriggerClientEvent('joqer:monde:lightning', -1)
    Joqer.Log('monde', '%s : éclair forcé', src)
end, { hidden = true })

local CYCLE_TABLES = { base = 'BaseWeights', hiver = 'WinterWeights' }

local function setCycle(section, key, value)
    if section == 'creneau' then
        Config.WeatherCycle.SlotMinutes = math.max(5, math.min(240, math.floor(value)))
        return true
    end
    local target = CYCLE_TABLES[section]
    if not target or not WEATHERS[key] then return false end
    Config.WeatherCycle[target][key] = math.max(-50, math.min(100, math.floor(value)))
    return true
end

Joqer.OnDatabaseReady(function()
    for name, value in pairs(Joqer.KV.Get('cycle-meteo', {})) do
        local section, key = name:match('^(%w+)%.?(%w*)$')
        if section and tonumber(value) then setCycle(section, key, tonumber(value)) end
    end
end)

Joqer.RegisterCallback('joqer:monde:cycle', function(src)
    if not Joqer.HasGroup(src, 'admin') then return nil end
    return { creneau = Config.WeatherCycle.SlotMinutes, base = Config.WeatherCycle.BaseWeights, hiver = Config.WeatherCycle.WinterWeights }
end)

command('worldcycle', function(src, args)
    local value = tonumber(args[3])
    if not value or not setCycle(args[1], args[2] or '', value) then return end
    local saved = Joqer.KV.Get('cycle-meteo', {})
    saved[args[1] == 'creneau' and 'creneau' or args[1] .. '.' .. args[2]] = value
    Joqer.KV.Set('cycle-meteo', saved)
    applySlot()
    Joqer.Log('monde', '%s : cycle météo %s %s -> %s', src, args[1], args[2] or '', args[3])
end, { hidden = true })
