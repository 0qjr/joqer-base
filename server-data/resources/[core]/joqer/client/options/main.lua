local Actions = {
    optionsConfig = '4146aae5261715b2aa605449d41278a3987d54d6d8a9f7f8d458d95f8e36d6a5',
    optionChanged = '31e513c79320b6df8c120f68dcd58fbb77e56492703e17e0aff3a8e5cf49569e'
}

local Callbacks = {
    setOption = '0c1290bbda30d1a57b3b9d1d3f1d1353376e96533c98c73464076ef91bab8f8a',
    resetAll = '262015d4505a8bf5da82ce599d712770473da79ac4ccbb6f65138dd37d5452e5',
    gtaRead = '2064b48b33e6bc810b26e9c04d97f5b1dc5529df3853ddd219aef45dbe5bc117',
    gtaRefresh = '07fc2fc13119a7ddd1c93b38ef95adb99e166858080e01c275d450ab35edf409',
    sessionClose = '5751f96e97e89f43dcb3d8444872376848fbe48aaf4bfeef7de90f20b51d157d',
    sessionRelease = 'cf84298b841c4408d2a323092fe203f873b678c6632bb350f088bedf7ac801fe'
}

local values = {}

Joqer.Options = {}

local function load()
    local raw = GetResourceKvpString(JoqerConfig.Options.KvpKey)
    if not raw then return end
    local ok, decoded = pcall(json.decode, raw)
    if ok and type(decoded) == 'table' then
        values = decoded
    end
end

local function save()
    SetResourceKvp(JoqerConfig.Options.KvpKey, json.encode(values))
end

function Joqer.Options.Get(key)
    local value = values[key]
    if value ~= nil then return value end
    local config = JoqerConfig.Options.List[key]
    return config and config.default
end

function Joqer.Options.GetAll()
    local all = {}
    for key, config in pairs(JoqerConfig.Options.List) do
        all[key] = config.default
    end
    for key, value in pairs(values) do
        all[key] = value
    end
    return all
end

local function apply()
    DisplayHud(Joqer.Options.Get('hud') ~= false)
    Joqer.SendNUI(Joqer.UI.MENU_OPTIONS, {
        textSize = tonumber(Joqer.Options.Get('menuTextSize')) or 4,
        whiteBackground = Joqer.Options.Get('menuBackgroundWhite') == true
    })
end

local function isValid(key, value)
    if type(key) ~= 'string' or #key > 64 or not key:match('^%a[%w_]*$') then return false end
    local kind = type(value)
    if kind ~= 'boolean' and kind ~= 'number' and kind ~= 'string' and kind ~= 'table' then return false end
    return #json.encode(value) <= JoqerConfig.Options.MaxValueLength
end

function Joqer.Options.Set(key, value)
    if not isValid(key, value) then return false end
    values[key] = value
    save()
    apply()
    Joqer.SendNUI(Actions.optionChanged, { key = key, value = value })
    return true
end

local function sendAll()
    Joqer.SendNUI(Actions.optionsConfig, JoqerConfig.Options.List)
    Joqer.SendNUI(Joqer.UI.HUD_OPTIONS, Joqer.Options.GetAll())
    apply()
end

Joqer.RegisterNUI(Callbacks.setOption, function(data)
    if type(data) ~= 'table' then return end
    Joqer.Options.Set(data.key, data.value)
end)

Joqer.RegisterNUI(Callbacks.resetAll, function(data)
    if type(data) ~= 'table' then return end
    for key in pairs(data) do
        if JoqerConfig.Options.List[key] then
            values[key] = nil
        end
    end
    save()
    Joqer.SendNUI(Joqer.UI.HUD_OPTIONS, Joqer.Options.GetAll())
    apply()
end)

Joqer.RegisterNUI(Callbacks.gtaRead, function()
    return { ok = true, rows = {} }
end)

Joqer.RegisterNUI(Callbacks.gtaRefresh, function()
    return { ok = true, rows = {} }
end)

Joqer.RegisterNUI(Callbacks.sessionClose, function() end)

Joqer.RegisterNUI(Callbacks.sessionRelease, function() end)

load()

Joqer.OnNUIReady(sendAll)
