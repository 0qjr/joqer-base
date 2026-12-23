local WET_RATIO = 0.3
local PRISON_ALARM = 'PRISON_ALARMS'
local CARRIER_IPLS = {
    'hei_carrier', 'hei_carrier_int1', 'hei_carrier_int1_lod', 'hei_carrier_int2', 'hei_carrier_int2_lod',
    'hei_carrier_int3', 'hei_carrier_int3_lod', 'hei_carrier_int4', 'hei_carrier_int4_lod', 'hei_carrier_int5',
    'hei_carrier_int5_lod', 'hei_carrier_int6', 'hei_carrier_int6_lod', 'hei_carrier_lod', 'hei_carrier_slod'
}

local appliedWeather
local applied = {}
local paused = {}

local function onChange(key, value, fn)
    if applied[key] == value then return end
    applied[key] = value
    fn(value)
end

local function applyWeather(weather)
    local upper = weather:upper()
    local wet = upper:find('WETLAYER') ~= nil
    local base = upper:gsub('SNOWLAYER', ''):gsub('WETLAYER', '')
    if appliedWeather ~= upper then
        local transition = GlobalState.WeatherTransitionTime or 60.0
        if appliedWeather == nil or transition <= 0 or wet then
            ClearOverrideWeather()
            SetWeatherTypePersist(base)
            SetWeatherTypeNow(base)
            SetWeatherTypeNowPersist(base)
        else
            SetWeatherTypeOvertimePersist(base, transition)
        end
        appliedWeather = upper
        local snow = base == 'XMAS' or upper:find('SNOWLAYER') ~= nil
        SetForceVehicleTrails(snow)
        SetForcePedFootstepsTracks(snow)
        ForceSnowPass(snow)
        if not wet then SetRainLevel(-1.0) end
    end
    if wet then
        SetWeatherTypeTransition(GetHashKey(base), GetHashKey('RAIN'), WET_RATIO)
        SetRainLevel(0.0)
    end
end

CreateThread(function()
    while true do
        local hour = GlobalState.TimeHour
        if not next(paused) then
            if hour then NetworkOverrideClockTime(hour, GlobalState.TimeMinute or 0, 0) end
            if GlobalState.Weather then applyWeather(GlobalState.Weather) end
        end
        SetArtificialLightsState(GlobalState.Blackout == true)
        SetArtificialLightsStateAffectsVehicles(false)
        onChange('DisableTrain', GlobalState.DisableTrain == true, function(disabled)
            SetRandomTrains(not disabled)
            if disabled then DeleteAllTrains() end
        end)
        onChange('AutoReload', GlobalState.AutoReload == true, function(enabled)
            SetWeaponsNoAutoreload(not enabled)
        end)
        onChange('CayoIsland', GlobalState.CayoIsland == true, function(enabled)
            SetIslandEnabled('HeistIsland', enabled)
            SetAiGlobalPathNodesType(enabled and 1 or 0)
            SetScenarioGroupEnabled('Heist_Island_Peds', enabled)
        end)
        onChange('CarrierIpls', GlobalState.CarrierIpls == true, function(enabled)
            for _, ipl in ipairs(CARRIER_IPLS) do
                if enabled then RequestIpl(ipl) else RemoveIpl(ipl) end
            end
        end)
        onChange('AlarmPrison', GlobalState.AlarmPrison == true, function(enabled)
            if enabled then
                while not PrepareAlarm(PRISON_ALARM) do Wait(100) end
                StartAlarm(PRISON_ALARM, true)
            else
                StopAlarm(PRISON_ALARM, true)
            end
        end)
        local ped = PlayerPedId()
        SetPedSuffersCriticalHits(ped, GlobalState.Headshot == true)
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GlobalState.DisableVehicleKers then SetVehicleKersAllowed(vehicle, false) end
        Wait(1000)
    end
end)

AddEventHandler('joqer:monde:disableWeather', function(key, disabled)
    paused[key] = disabled or nil
    if not disabled then appliedWeather = nil end
end)

RegisterNetEvent('joqer:monde:lightning', function()
    ForceLightningFlash()
end)
