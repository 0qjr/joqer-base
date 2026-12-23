Joqer.Admin = Joqer.Admin or {}

local function run(name, ...)
    Joqer.TriggerCallback('joqer:admin:run', name, { ... })
end

local function waypoint()
    local blip = GetFirstBlipInfoId(8)
    if not DoesBlipExist(blip) then return nil end
    return GetBlipInfoIdCoord(blip)
end

local function canStaff()
    if Joqer.GroupRank(Joqer.PlayerData.group) < Joqer.Groups.admin then
        Joqer.Notify('~r~Rang admin requis.', nil, 6000)
        return false
    end
    if not Joqer.Admin.IsStaffMode() then
        Joqer.Notify('~r~Activez le mode staff pour utiliser vos permissions.', nil, 6000)
        return false
    end
    return true
end

for _, name in ipairs({ 'tpm', 'tpw' }) do
    RegisterCommand(name, function()
        local coords = waypoint()
        if not coords then return Joqer.Notify('~r~Aucun point posé sur la carte.') end
        CreateThread(function() run(name, coords.x, coords.y) end)
    end, false)
end

for _, name in ipairs({ 'playertotpw', 'playertotpm', 'tpplayertotpw', 'tpplayertotpm' }) do
    RegisterCommand(name, function(_, args)
        if not tonumber(args[1]) then return Joqer.Notify(('~r~Usage : /%s <id perso>'):format(name)) end
        local coords = waypoint()
        if not coords then return Joqer.Notify('~r~Aucun point posé sur la carte.') end
        CreateThread(function() run(name, args[1], coords.x, coords.y) end)
    end, false)
end

RegisterCommand('insertxvehicle', function()
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    if vehicle == 0 then return Joqer.Notify('~r~Vous devez être dans un véhicule.') end
    local model = GetEntityArchetypeName(vehicle)
    CreateThread(function() run('insertxvehicle', model) end)
end, false)

local function openItemCatalog(term)
    local names = {}
    for name, item in pairs(JoqerConfig.Items) do
        if not term or name:find(term, 1, true) or item.label:lower():find(term, 1, true) then
            names[#names + 1] = name
        end
    end
    if #names == 0 then return Joqer.Notify(('~r~Aucun objet ne contient \'%s\'.'):format(term)) end
    table.sort(names, function(a, b) return JoqerConfig.Items[a].label < JoqerConfig.Items[b].label end)
    local items = {}
    for _, name in ipairs(names) do
        items[#items + 1] = { type = 'button', name = JoqerConfig.Items[name].label, rightLabel = name, onSelect = function()
            CreateThread(function()
                local count = Joqer.Input('Quantité', '1')
                if count == nil then return end
                run('giveitem', 'me', name, count)
            end)
        end }
    end
    Joqer.OpenMenu({ title = JoqerConfig.ServerName, subtitle = term and ('Recherche : %s'):format(term) or 'Objets', items = items })
end

RegisterCommand('giveadmin', function()
    if not canStaff() then return end
    openItemCatalog(nil)
end, false)

RegisterCommand('givesearch', function(_, args)
    if not canStaff() then return end
    local term = table.concat(args, ' '):lower():match('^%s*(.-)%s*$')
    if #term < 2 then return Joqer.Notify('~r~Usage : /givesearch <recherche>   ex: /givesearch pain') end
    openItemCatalog(term)
end, false)

RegisterNetEvent('joqer:admin:teleportGround', function(x, y)
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    local entity = vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped and vehicle or ped
    DoScreenFadeOut(150)
    local deadline = GetGameTimer() + 1000
    while not IsScreenFadedOut() and GetGameTimer() < deadline do Wait(0) end
    FreezeEntityPosition(entity, true)
    local z = 1000.0
    for height = 1000.0, 0.0, -25.0 do
        SetPedCoordsKeepVehicle(ped, x + 0.0, y + 0.0, height)
        RequestCollisionAtCoord(x + 0.0, y + 0.0, height)
        Wait(0)
        local found, groundZ = GetGroundZFor_3dCoord(x + 0.0, y + 0.0, height, false)
        if found then
            z = groundZ
            break
        end
    end
    SetPedCoordsKeepVehicle(ped, x + 0.0, y + 0.0, z)
    FreezeEntityPosition(entity, false)
    DoScreenFadeIn(250)
end)

RegisterNetEvent('joqer:admin:unstuck', function()
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    ClearPedTasksImmediately(ped)
    ClearTimecycleModifier()
    AnimpostfxStopAll()
    if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(500) end
end)

RegisterNetEvent('joqer:admin:setArmor', function(value)
    SetPedArmour(PlayerPedId(), value)
end)

RegisterNetEvent('joqer:admin:freeze', function(state)
    FreezeEntityPosition(PlayerPedId(), state == true)
end)

RegisterNetEvent('joqer:admin:console', function(text)
    print(text)
end)

RegisterNetEvent('joqer:admin:destroyVehicle', function(netId)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle == 0 or not DoesEntityExist(vehicle) then return end
    NetworkExplodeVehicle(vehicle, true, false, false)
end)

RegisterNetEvent('joqer:admin:repairVehicle', function(netId)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle == 0 or not DoesEntityExist(vehicle) then return end
    SetVehicleFixed(vehicle)
    SetVehicleDeformationFixed(vehicle)
    SetVehicleEngineHealth(vehicle, 1000.0)
    SetVehicleBodyHealth(vehicle, 1000.0)
end)

Joqer.RegisterClientCallback('joqer:admin:tankVolume', function(netId)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle == 0 or not DoesEntityExist(vehicle) then return nil end
    return GetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fPetrolTankVolume')
end)

RegisterNetEvent('joqer:admin:launch', function(height)
    local ped = PlayerPedId()
    local velocity = GetEntityVelocity(ped)
    local duration = math.floor(height / 9.81 * 2 * 1000 + 5000)
    SetPedToRagdoll(ped, duration, duration, 0, false, false, false)
    SetEntityVelocity(ped, velocity.x, velocity.y, velocity.z + height)
end)

RegisterNetEvent('joqer:admin:shockwave', function()
    local ped = PlayerPedId()
    local forward = GetEntityForwardVector(ped)
    ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.4)
    SetPedToRagdollWithFall(ped, 1500, 2000, 3, forward.x, forward.y, forward.z, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
end)

RegisterNetEvent('joqer:admin:ragdoll', function(ms)
    local ped = PlayerPedId()
    if ms < 0 then
        ClearPedTasksImmediately(ped)
        SetPedCanRagdoll(ped, true)
        return
    end
    SetPedToRagdoll(ped, ms, ms, 0, false, false, false)
end)

RegisterNetEvent('joqer:admin:fire', function(state)
    if state then StartEntityFire(PlayerPedId()) else StopEntityFire(PlayerPedId()) end
end)

RegisterNetEvent('joqer:admin:emote', function(ref)
    if not ref then return Joqer.Animations.Stop() end
    local emote = Joqer.Animations.ByRef[tostring(ref):lower()]
    if emote then Joqer.Animations.Play(emote.emoteId) end
end)

RegisterNetEvent('joqer:admin:breakVehicle', function()
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    if vehicle == 0 then return end
    SetVehicleEngineHealth(vehicle, 0.0)
    SetVehiclePetrolTankHealth(vehicle, 0.0)
    SetVehicleBodyHealth(vehicle, 0.0)
    SetVehicleUndriveable(vehicle, true)
    for door = 0, 5 do SetVehicleDoorBroken(vehicle, door, true) end
    for tyre = 0, 5 do SetVehicleTyreBurst(vehicle, tyre, true, 1000.0) end
end)

RegisterNetEvent('joqer:admin:eject', function()
    TaskLeaveAnyVehicle(PlayerPedId(), 0, 16)
end)

RegisterNetEvent('joqer:admin:enterVehicle', function(netId, coords)
    local ped = PlayerPedId()
    SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z + 2.0, false, false, false)
    local deadline = GetGameTimer() + 5000
    while not NetworkDoesEntityExistWithNetworkId(netId) and GetGameTimer() < deadline do Wait(100) end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle == 0 or not DoesEntityExist(vehicle) then return end
    for seat = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
        if IsVehicleSeatFree(vehicle, seat) then
            return TaskWarpPedIntoVehicle(ped, vehicle, seat)
        end
    end
    Joqer.Notify('~r~Aucune place libre dans le véhicule.')
end)
