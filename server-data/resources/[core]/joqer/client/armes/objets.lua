local Config = JoqerConfig.Armes
local UNARMED = joaat('WEAPON_UNARMED')
local CHECK_MS, REPORT_MS = 1000, 2500

local hashes = {}
for _, weapon in ipairs(Config.Weapons) do hashes[weapon.name] = joaat(weapon.name) end

local wanted = {}
local known = {}
local lastPed = 0

local function forbidden()
    local state = LocalPlayer.state
    return state.armesInterdites == true or state.menotte ~= nil
end

local function apply()
    local ped = PlayerPedId()
    if ped ~= lastPed then
        lastPed = ped
        known = {}
        SetPedDropsWeaponsWhenDead(ped, false)
        DisablePlayerVehicleRewards(PlayerId())
    end
    local blocked = forbidden()
    for name, hash in pairs(hashes) do
        local item = not blocked and wanted[name] or nil
        local has = HasPedGotWeapon(ped, hash, false)
        if item and not has then
            GiveWeaponToPed(ped, hash, 0, false, false)
            SetPedAmmo(ped, hash, item.ammo)
            known[name] = item.ammo
        elseif not item and has then
            RemoveWeaponFromPed(ped, hash)
            known[name] = nil
        elseif item and known[name] and item.ammo > known[name] then
            SetPedAmmo(ped, hash, GetAmmoInPedWeapon(ped, hash) + item.ammo - known[name])
            known[name] = item.ammo
        end
    end
end

AddEventHandler('joqer:inventaire:update', function(entries)
    wanted = {}
    for _, entry in ipairs(entries or {}) do
        local def = JoqerConfig.Items[entry.name]
        if def and entry.slot <= JoqerConfig.Inventaire.Slots and hashes[entry.name] then
            if def.lancer then
                local current = wanted[entry.name]
                wanted[entry.name] = { ammo = (current and current.ammo or 0) + entry.count, lancer = true }
            elseif not wanted[entry.name] then
                wanted[entry.name] = { ammo = math.tointeger(tonumber(entry.vars and entry.vars.munitions)) or 0 }
            end
        end
    end
    if Joqer.IsLoaded() then apply() end
end)

RegisterNetEvent('joqer:armes:draw', function(name)
    local hash = hashes[name]
    if not hash or forbidden() then return end
    Joqer.Inventaire.Close()
    apply()
    local ped = PlayerPedId()
    if GetVehiclePedIsIn(ped, false) ~= 0 or not HasPedGotWeapon(ped, hash, false) then return end
    SetCurrentPedWeapon(ped, GetSelectedPedWeapon(ped) == hash and UNARMED or hash, true)
end)

Joqer.RegisterClientCallback('joqer:armes:held', function()
    local selected = GetSelectedPedWeapon(PlayerPedId())
    for name, hash in pairs(hashes) do
        if hash == selected then return name end
    end
    return nil
end)

CreateThread(function()
    while true do
        Wait(CHECK_MS)
        if Joqer.IsLoaded() and not IsEntityDead(PlayerPedId()) then apply() end
    end
end)

CreateThread(function()
    while true do
        Wait(REPORT_MS)
        if Joqer.IsLoaded() and lastPed == PlayerPedId() then
            local report, changed = {}, false
            for name, ammo in pairs(known) do
                local current = GetAmmoInPedWeapon(lastPed, hashes[name])
                if HasPedGotWeapon(lastPed, hashes[name], false) and current < ammo then
                    report[name], known[name], changed = current, current, true
                end
            end
            if changed then TriggerServerEvent('joqer:armes:ammo', report) end
        end
    end
end)
