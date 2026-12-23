local Config = JoqerConfig.Armes
local FOCUS = 'armes'
local UNARMED = joaat('WEAPON_UNARMED')
local GET_WEAPON_HUD_STATS = 0xD92C739EE34C9EBA
local LOOK_CONTROLS = { 1, 2, 24, 25, 37, 68, 69, 70, 81, 82, 91, 92, 99, 100, 106, 114, 140, 141, 142, 257, 263, 264, 331 }

local UI = {
    open = 'd2389a35f3dc1d51575968cfefbf8e86294d473d87054556c74c08a2c5d6f47f',
    close = 'f1deae351bd1b51447281b684f57abf80f989340c8fad44f0fe1d62790e505ab',
    select = 'e4517e54396a67961c5d8e77f0bc98237b32ecca1318d305f0c44b9c58c31d9c',
    hover = '65c68386791e22f9eddeb882d255a1feef8525ff4b4740b4a2ded11b5b91f52a'
}

local function u32(hash)
    return hash & 0xFFFFFFFF
end

local weaponList = {}
local weaponsByHash = {}
for _, weapon in ipairs(Config.Weapons) do
    local info = { name = weapon.name, label = weapon.label, hash = joaat(weapon.name) }
    weaponList[#weaponList + 1] = info
    weaponsByHash[u32(info.hash)] = info
end

local groupNames = {}
for _, group in ipairs(Config.Groups) do groupNames[u32(joaat(group))] = group end

local isOpen = false
local pressedAt = 0
local holding = false
local lastWeapon
local pendingWeapon
local entryWeapon
local holstered = false
local loadedFor
local statsCache = {}

local function currentVehicle()
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    return vehicle ~= 0 and vehicle or nil
end

local function currentWeapon()
    local hash = GetSelectedPedWeapon(PlayerPedId())
    if hash == 0 or u32(hash) == u32(UNARMED) then return nil end
    return hash
end

local function owns(hash)
    return HasPedGotWeapon(PlayerPedId(), hash, false)
end

local function playSound(name)
    local sound = Config.Sounds[name]
    if sound then PlaySoundFrontend(-1, sound[1], sound[2], true) end
end

local function kvpKey()
    local character = Joqer.PlayerData.character
    return ('joqer_armes:%s'):format(character and character.id or 0)
end

local function ensureLoaded()
    local key = kvpKey()
    if loadedFor == key then return end
    loadedFor = key
    local stored = GetResourceKvpInt(key)
    lastWeapon = stored ~= 0 and stored or nil
end

local function saveLast()
    SetResourceKvpInt(kvpKey(), lastWeapon or 0)
end

local function selectWeapon(hash)
    SetCurrentPedWeapon(PlayerPedId(), hash, true)
end

local function holster()
    if currentWeapon() then selectWeapon(UNARMED) end
end

local function blocked()
    local ped = PlayerPedId()
    return (Joqer.Joueur and Joqer.Joueur.IsDead and Joqer.Joueur.IsDead()) or IsPedFatallyInjured(ped) or IsEntityDead(ped)
end

local function readStats(hash)
    local key = u32(hash)
    if statsCache[key] == nil then
        local ok, damage, speed, accuracy, range = pcall(function()
            local buffer = string.rep('\0', 40)
            Citizen.InvokeNative(GET_WEAPON_HUD_STATS, hash, buffer, Citizen.ReturnResultAnyway())
            return string.unpack('<i4', buffer, 1), string.unpack('<i4', buffer, 9), string.unpack('<i4', buffer, 25), string.unpack('<i4', buffer, 33)
        end)
        statsCache[key] = ok and (damage ~= 0 or speed ~= 0 or accuracy ~= 0 or range ~= 0)
            and { damage = damage, speed = speed, accuracy = accuracy, range = range } or false
    end
    return statsCache[key] or nil
end

local function buildEntry(weapon, held)
    local ped = PlayerPedId()
    local hash = weapon.hash
    local group = groupNames[u32(GetWeapontypeGroup(hash))]
    local entry = {
        hash = hash,
        ref = weapon.name,
        name = weapon.label,
        category = group,
        current = held ~= nil and u32(held) == u32(hash) or nil,
        img = Config.Image:format(weapon.name)
    }
    local total = GetAmmoInPedWeapon(ped, hash)
    local gauge = Config.Gauges[weapon.name]
    if gauge then
        entry.level = math.min(1, total / gauge)
    elseif group == 'GROUP_THROWN' then
        entry.clip = total
    elseif group ~= 'GROUP_MELEE' and group ~= 'GROUP_STUNGUN' then
        local clip
        if entry.current then
            local _, inClip = GetAmmoInClip(ped, hash)
            clip = inClip or 0
        else
            clip = math.min(GetMaxAmmoInClip(ped, hash, true), total)
        end
        entry.clip = clip
        entry.reserve = math.max(0, total - clip)
    end
    if not gauge then entry.stats = readStats(hash) end
    return entry
end

local function buildData(tab)
    local held = currentWeapon()
    local inVehicle = currentVehicle() ~= nil
    local exitHash
    if inVehicle then
        exitHash = (not holstered and (pendingWeapon or entryWeapon)) or UNARMED
    end
    local weapons = {
        {
            hash = UNARMED,
            name = 'Mains nues',
            category = 'GROUP_UNARMED',
            current = held == nil or nil,
            exit = exitHash ~= nil and u32(exitHash) == u32(UNARMED) or nil
        }
    }
    for _, info in ipairs(weaponList) do
        if owns(info.hash) then
            local entry = buildEntry(info, held)
            if exitHash and u32(exitHash) == u32(info.hash) then entry.exit = true end
            weapons[#weapons + 1] = entry
        end
    end
    local data = { weapons = weapons, inVehicle = inVehicle or nil, tab = tab }
    if inVehicle and Joqer.Armes.VehicleData then
        for key, value in pairs(Joqer.Armes.VehicleData()) do data[key] = value end
    end
    return data
end

local function equip(hash)
    if u32(hash) == u32(UNARMED) then
        pendingWeapon, entryWeapon = nil, nil
        holstered = currentVehicle() ~= nil
        holster()
        return
    end
    local weapon = weaponsByHash[u32(hash)]
    if not weapon or not owns(weapon.hash) then return end
    lastWeapon = weapon.hash
    saveLast()
    holstered = false
    local vehicle = currentVehicle()
    if vehicle and GetPedInVehicleSeat(vehicle, -1) ~= PlayerPedId() then
        pendingWeapon = nil
    elseif vehicle and Config.DrawOnExit then
        local held = currentWeapon() or entryWeapon
        if held and u32(held) == u32(weapon.hash) then
            pendingWeapon = nil
            return
        end
        pendingWeapon = weapon.hash
        Joqer.Notify(('%s sera sortie en descendant du véhicule'):format(weapon.label))
        return
    end
    local held = currentWeapon()
    if held and u32(held) == u32(weapon.hash) then return end
    selectWeapon(weapon.hash)
end

local function quickToggle()
    if currentVehicle() then return end
    ensureLoaded()
    local held = currentWeapon()
    if held then
        lastWeapon = held
        saveLast()
        selectWeapon(UNARMED)
    elseif lastWeapon and owns(lastWeapon) then
        selectWeapon(lastWeapon)
    end
end

local function closeWheel()
    if not isOpen then return end
    isOpen = false
    Joqer.SendNUI(UI.close, {})
    Joqer.SetFocus(FOCUS, false)
    CreateThread(function()
        local untilTime = GetGameTimer() + 300
        local playerId = PlayerId()
        while GetGameTimer() < untilTime or IsDisabledControlPressed(0, 24) do
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 257, true)
            DisablePlayerFiring(playerId, true)
            Wait(0)
            if GetGameTimer() > untilTime + 3000 then break end
        end
    end)
end

local function openWheel(tab)
    if isOpen or not Joqer.IsLoaded() or Joqer.HasFocus() or IsPauseMenuActive() or blocked() then return end
    ensureLoaded()
    isOpen = true
    Joqer.SendNUI(UI.open, buildData(tab))
    playSound('open')
    Joqer.SetFocus(FOCUS, true, true, true)
    CreateThread(function()
        for _ = 1, 4 do
            SetCursorLocation(0.5, 0.5)
            Wait(16)
        end
    end)
    CreateThread(function()
        local playerId = PlayerId()
        local nextCheck = 0
        while isOpen do
            if GetGameTimer() >= nextCheck then
                nextCheck = GetGameTimer() + 250
                if blocked() then
                    closeWheel()
                    break
                end
            end
            for i = 1, #LOOK_CONTROLS do DisableControlAction(0, LOOK_CONTROLS[i], true) end
            DisablePlayerFiring(playerId, true)
            Wait(0)
        end
    end)
end

RegisterCommand('+armes', function()
    if isOpen or not Joqer.IsLoaded() then return end
    pressedAt, holding = GetGameTimer(), true
    local at = pressedAt
    SetTimeout(Config.HoldTime, function()
        if holding and pressedAt == at then openWheel() end
    end)
end, false)

RegisterCommand('-armes', function()
    holding = false
    if isOpen then
        closeWheel()
    elseif Joqer.IsLoaded() and GetGameTimer() - pressedAt < Config.HoldTime and not Joqer.HasFocus() and not blocked() then
        quickToggle()
    end
end, false)

Joqer.Armes = Joqer.Armes or {}
Joqer.Armes.Open = openWheel
Joqer.Armes.Close = closeWheel

function Joqer.Armes.IsOpen()
    return isOpen
end

RegisterKeyMapping('+armes', 'Roue des armes (maintenir) / arme ou mains nues (appui court)', 'keyboard', Config.Key)

Joqer.RegisterNUI(UI.select, function(data)
    if type(data) ~= 'table' then return end
    if type(data.radio) == 'string' then
        playSound('select')
        return Joqer.Armes.SetStation(data.radio)
    end
    local vehicleWeapon = math.tointeger(tonumber(data.vehicleWeapon))
    if vehicleWeapon then
        playSound('select')
        return Joqer.Armes.SelectVehicleWeapon(vehicleWeapon, data.homing)
    end
    local hash = math.tointeger(tonumber(data.hash))
    if not hash then return end
    playSound('select')
    CreateThread(function() equip(hash) end)
end)

Joqer.RegisterNUI(UI.hover, function()
    playSound('hover')
end)

CreateThread(function()
    local inside
    while true do
        local vehicle = currentVehicle()
        if vehicle ~= inside then
            if vehicle then
                entryWeapon = currentWeapon()
                pendingWeapon, holstered = nil, false
            elseif inside then
                local hash = pendingWeapon or entryWeapon
                local wasHolstered = holstered
                pendingWeapon, entryWeapon, holstered = nil, nil, false
                if wasHolstered then
                    for _, delay in ipairs({ 250, 1000 }) do
                        SetTimeout(delay, function()
                            if not currentVehicle() then holster() end
                        end)
                    end
                elseif hash and Config.DrawOnExit then
                    SetTimeout(250, function()
                        local held = currentWeapon()
                        if currentVehicle() or not owns(hash) or (held and u32(held) == u32(hash)) then return end
                        selectWeapon(hash)
                    end)
                end
            end
            inside = vehicle
        end
        Wait(300)
    end
end)

CreateThread(function()
    while true do
        if Joqer.IsLoaded() then
            DisableControlAction(0, 37, true)
            for control = 157, 165 do DisableControlAction(0, control, true) end
            BlockWeaponWheelThisFrame()
            HudWeaponWheelIgnoreSelection()
            Wait(0)
        else
            Wait(500)
        end
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() and isOpen then
        Joqer.SetFocus(FOCUS, false)
        SetNuiFocusKeepInput(false)
    end
end)
