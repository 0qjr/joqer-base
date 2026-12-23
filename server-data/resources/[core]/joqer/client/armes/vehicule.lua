local Config = JoqerConfig.Armes
local INPUT_VEH_RADIO_WHEEL = 85
local HUD_RADIO_STATIONS = 16
local VOLUME_KEY = 'joqer_armes:radioVolume'

local UI = {
    track = '9423148b9b5664f9fe2374315bdf5498eda750c7c8697b06e373029f40a91b84',
    setting = '0c1290bbda30d1a57b3b9d1d3f1d1353376e96533c98c73464076ef91bab8f8a'
}

local function u32(hash)
    return hash & 0xFFFFFFFF
end

Joqer.Armes = Joqer.Armes or {}

local vehicleWeapons
local homingOn
local storedVolume = GetResourceKvpInt(VOLUME_KEY)
local volume = storedVolume > 0 and storedVolume - 1 or 100

local function currentVehicle()
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    return vehicle ~= 0 and vehicle or nil
end

local function applyVolume()
    local scene = Config.RadioScene
    if volume >= 100 then
        StopAudioScene(scene)
        return
    end
    if not IsAudioSceneActive(scene) then StartAudioScene(scene) end
    SetAudioSceneVariable(scene, 'apply', 1.0 - volume / 100.0)
end

local function probeVehicle(vehicle)
    vehicleWeapons = nil
    if not DoesVehicleHaveWeapons(vehicle) then return end
    local ped = PlayerPedId()
    local hadWeapon, original = GetCurrentPedVehicleWeapon(ped)
    local found, tested = {}, {}
    for _, weapon in ipairs(Config.VehicleWeapons) do
        local hash = joaat(weapon.hash)
        if tested[hash] == nil then
            local selected = SetCurrentPedVehicleWeapon(ped, hash) and select(2, GetCurrentPedVehicleWeapon(ped))
            tested[hash] = selected and u32(selected) == u32(hash) or false
        end
        if tested[hash] then
            found[#found + 1] = { hash = hash, label = weapon.label, icon = weapon.icon, homing = weapon.homing }
        end
    end
    if hadWeapon and original then SetCurrentPedVehicleWeapon(ped, original) end
    if #found > 0 then vehicleWeapons = found end
end

local function buildRadios()
    local playing = GetPlayerRadioStationName()
    local active = (playing and playing ~= '' and playing ~= 'OFF') and playing or 'OFF'
    local radios = { { radio = 'OFF', name = 'Radio éteinte', current = active == 'OFF' or nil } }
    for index = 0, GetNumUnlockedRadioStations() - 1 do
        local name = GetRadioStationName(index)
        if name and name ~= '' then
            local label = GetLabelText(name)
            radios[#radios + 1] = { radio = name, name = label ~= 'NULL' and label or name, current = active == name or nil }
        end
    end
    return radios
end

local function buildVehicleWeapons()
    if not vehicleWeapons then return nil end
    local _, selected = GetCurrentPedVehicleWeapon(PlayerPedId())
    local list = {}
    for index, weapon in ipairs(vehicleWeapons) do
        list[index] = {
            vehicle = true,
            hash = weapon.hash,
            name = weapon.label,
            homing = weapon.homing,
            img = Config.Image:format(weapon.icon),
            infinite = weapon.homing == nil or nil,
            current = selected ~= nil and u32(selected) == u32(weapon.hash)
                and (weapon.homing == nil or weapon.homing == (homingOn ~= false)) or nil
        }
    end
    return list
end

local function sendTrack()
    local station = GetPlayerRadioStationName()
    local id = GetAudibleMusicTrackTextId()
    if not station or station == '' or station == 'OFF' or not id or id == 0 then
        Joqer.SendNUI(UI.track, nil)
        return
    end
    local title, artist = GetLabelText(id .. 'S'), GetLabelText(id .. 'A')
    if title == 'NULL' then
        Joqer.SendNUI(UI.track, nil)
        return
    end
    Joqer.SendNUI(UI.track, { station = station, title = title, artist = artist ~= 'NULL' and artist or '' })
end

function Joqer.Armes.VehicleData()
    SetTimeout(50, sendTrack)
    return { radios = buildRadios(), radioVolume = volume, vehicleWeapons = buildVehicleWeapons() }
end

function Joqer.Armes.SetStation(radio)
    local vehicle = currentVehicle()
    if not vehicle then return end
    SetVehRadioStation(vehicle, radio)
    SetRadioToStationName(radio)
    SetTimeout(500, sendTrack)
end

function Joqer.Armes.SelectVehicleWeapon(hash, homing)
    local ped, vehicle = PlayerPedId(), currentVehicle()
    if not vehicle then return end
    for _, weapon in ipairs(vehicleWeapons or {}) do
        if u32(weapon.hash) == u32(hash) and (weapon.homing == nil or weapon.homing == homing) then
            DisableVehicleWeapon(false, weapon.hash, vehicle, ped)
            SetCurrentPedVehicleWeapon(ped, weapon.hash)
            if weapon.homing ~= nil then
                homingOn = weapon.homing
                SetPlayerHomingDisabledForAllVehicleWeapons(PlayerId(), not weapon.homing)
            end
            return
        end
    end
end

Joqer.RegisterNUI(UI.setting, function(data)
    if type(data) ~= 'table' or data.key ~= 'vol_radio' then return end
    volume = math.max(0, math.min(100, math.floor(tonumber(data.value) or 100)))
    SetResourceKvpInt(VOLUME_KEY, volume + 1)
    applyVolume()
end)

local radioLoop = false

local function radioKeyLoop()
    if radioLoop then return end
    radioLoop = true
    CreateThread(function()
        while currentVehicle() do
            DisableControlAction(0, INPUT_VEH_RADIO_WHEEL, true)
            DisableControlAction(2, INPUT_VEH_RADIO_WHEEL, true)
            HideHudComponentThisFrame(HUD_RADIO_STATIONS)
            if IsDisabledControlJustPressed(0, INPUT_VEH_RADIO_WHEEL) and not Joqer.Armes.IsOpen() then
                Joqer.Armes.Open('radio')
            elseif IsDisabledControlJustReleased(0, INPUT_VEH_RADIO_WHEEL) and Joqer.Armes.IsOpen() then
                Joqer.Armes.Close()
            end
            Wait(0)
        end
        radioLoop = false
    end)
end

CreateThread(function()
    local inside
    while true do
        local vehicle = currentVehicle()
        if vehicle ~= inside then
            if vehicle then
                probeVehicle(vehicle)
                SetTimeout(500, applyVolume)
                if Config.RadioKey then radioKeyLoop() end
            else
                vehicleWeapons = nil
            end
            inside = vehicle
        end
        Wait(300)
    end
end)
