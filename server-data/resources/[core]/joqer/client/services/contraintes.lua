Joqer.Contraintes = {}

local CUFF_DICT, CUFF_CLIP = 'mp_arresting', 'idle'
local HANDS_DICT, HANDS_CLIP = 'missminuteman_1ig_2', 'handsup_base'
local CARRIER = { dict = 'missfinale_c2mcs_1', clip = 'fin_c2_mcs_1_camman' }
local CARRIED = { dict = 'nm', clip = 'firemans_carry' }
local CUFFED_CONTROLS = { 21, 22, 23, 24, 25, 36, 37, 44, 45, 47, 58, 59, 71, 72, 73, 75, 140, 141, 142, 143, 257, 263, 264, 288, 289, 170, 166, 167 }
local CARRIER_CONTROLS = { 21, 22, 24, 25, 44, 140, 141, 142, 257 }
local CONTROL_RELEASE = 73

local handsUp = false

local function mine(key)
    return LocalPlayer.state[key]
end

function Joqer.Contraintes.Cuffed()
    return mine('menotte')
end

function Joqer.Contraintes.HandsUp()
    return handsUp
end

function Joqer.Contraintes.Holding()
    local holder = mine('porteur')
    return holder and holder.cible or nil
end

function Joqer.Contraintes.Act(action, target, extra)
    TriggerServerEvent('joqer:contraintes:act', action, target, extra)
end

local function setHandsUp(state)
    if handsUp == state then return end
    handsUp = state
    local ped = PlayerPedId()
    if state then
        if not Joqer.LoadAnim(HANDS_DICT) then return end
        TaskPlayAnim(ped, HANDS_DICT, HANDS_CLIP, 3.0, 3.0, -1, 49, 0, false, false, false)
    else
        StopAnimTask(ped, HANDS_DICT, HANDS_CLIP, 3.0)
    end
    TriggerServerEvent('joqer:contraintes:handsUp', state)
end

RegisterCommand('mainsenlair', function()
    if not Joqer.IsLoaded() or Joqer.HasFocus() or Joqer.Joueur.IsDead() or mine('menotte') or mine('porte') or mine('porteur') then return end
    CreateThread(function() setHandsUp(not handsUp) end)
end, false)
RegisterKeyMapping('mainsenlair', 'Lever les mains', 'keyboard', JoqerConfig.Contraintes.ToucheMains)

CreateThread(function()
    while true do
        local kind = Joqer.IsLoaded() and mine('menotte')
        if kind then
            local ped = PlayerPedId()
            if handsUp then setHandsUp(false) end
            if not Joqer.Joueur.IsDead() and not IsEntityPlayingAnim(ped, CUFF_DICT, CUFF_CLIP, 3) and Joqer.LoadAnim(CUFF_DICT) then
                SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
                TaskPlayAnim(ped, CUFF_DICT, CUFF_CLIP, 8.0, -8.0, -1, 49, 0, false, false, false)
            end
            for _, control in ipairs(CUFFED_CONTROLS) do DisableControlAction(0, control, true) end
            SetPedCanPlayGestureAnims(ped, false)
            if kind == 'police' then SetEnableHandcuffs(ped, true) end
            Wait(0)
            if not mine('menotte') then
                SetEnableHandcuffs(ped, false)
                SetPedCanPlayGestureAnims(ped, true)
                StopAnimTask(ped, CUFF_DICT, CUFF_CLIP, 3.0)
            end
        elseif handsUp then
            local ped = PlayerPedId()
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 37, true)
            if IsPedRagdoll(ped) or IsPedInAnyVehicle(ped, true) or Joqer.Joueur.IsDead() then setHandsUp(false) end
            Wait(0)
        else
            Wait(300)
        end
    end
end)

CreateThread(function()
    while true do
        local held = Joqer.IsLoaded() and mine('porte')
        if held then
            local player = GetPlayerFromServerId(held.par)
            local carrier = player ~= -1 and GetPlayerPed(player) or 0
            local ped = PlayerPedId()
            if carrier ~= 0 and not IsEntityAttachedToEntity(ped, carrier) then
                if held.mode == 'porter' then
                    if Joqer.LoadAnim(CARRIED.dict) then TaskPlayAnim(ped, CARRIED.dict, CARRIED.clip, 8.0, -8.0, -1, 33, 0, false, false, false) end
                    AttachEntityToEntity(ped, carrier, 0, 0.27, 0.15, 0.63, 0.5, 0.5, 180.0, false, false, false, false, 2, false)
                else
                    AttachEntityToEntity(ped, carrier, 11816, 0.38, 0.4, 0.0, 0.0, 0.0, 0.0, false, false, true, true, 2, true)
                end
            end
            if held.mode == 'porter' and not mine('menotte') and not Joqer.Joueur.IsDead() then
                Joqer.Hud.ShowHelp('~73~ Descendre')
                if IsControlJustPressed(0, CONTROL_RELEASE) or IsDisabledControlJustPressed(0, CONTROL_RELEASE) then TriggerServerEvent('joqer:contraintes:release') end
            end
            Wait(0)
            if not mine('porte') then
                DetachEntity(ped, true, false)
                StopAnimTask(ped, CARRIED.dict, CARRIED.clip, 3.0)
            end
        else
            Wait(250)
        end
    end
end)

CreateThread(function()
    while true do
        local holder = Joqer.IsLoaded() and mine('porteur')
        if holder then
            local ped = PlayerPedId()
            if holder.mode == 'porter' and not IsEntityPlayingAnim(ped, CARRIER.dict, CARRIER.clip, 3) and Joqer.LoadAnim(CARRIER.dict) then
                TaskPlayAnim(ped, CARRIER.dict, CARRIER.clip, 8.0, -8.0, -1, 49, 0, false, false, false)
            end
            for _, control in ipairs(CARRIER_CONTROLS) do DisableControlAction(0, control, true) end
            Joqer.Hud.ShowHelp('~73~ Lâcher la personne')
            if IsControlJustPressed(0, CONTROL_RELEASE) then TriggerServerEvent('joqer:contraintes:release') end
            Wait(0)
            if not mine('porteur') then StopAnimTask(ped, CARRIER.dict, CARRIER.clip, 3.0) end
        else
            Wait(250)
        end
    end
end)

RegisterNetEvent('joqer:contraintes:released', function()
    DetachEntity(PlayerPedId(), true, false)
end)

RegisterNetEvent('joqer:contraintes:beingCuffed', function(_, duration)
    Joqer.Notify('~o~On essaie de vous attacher...', nil, duration)
end)

RegisterNetEvent('joqer:contraintes:carryRequest', function(name)
    CreateThread(function()
        local index = Joqer.Prompt({ title = ('%s veut vous porter'):format(name), buttons = { { text = 'Refuser', color = 'red', icon = 'cancel' }, { text = 'Accepter', color = 'black' } } })
        TriggerServerEvent('joqer:contraintes:carryAnswer', index == 2)
    end)
end)

RegisterNetEvent('joqer:contraintes:enterVehicle', function(netId)
    local vehicle = Joqer.EntityFromNet(netId)
    if not vehicle then return end
    local ped = PlayerPedId()
    DetachEntity(ped, true, false)
    for _, seat in ipairs({ 1, 2, 0, 3, 4, 5, 6 }) do
        if seat < GetVehicleModelNumberOfSeats(GetEntityModel(vehicle)) - 1 and IsVehicleSeatFree(vehicle, seat) then
            TaskWarpPedIntoVehicle(ped, vehicle, seat)
            return
        end
    end
end)

RegisterNetEvent('joqer:contraintes:tackle', function()
    local ped = PlayerPedId()
    if Joqer.LoadAnim('swimming@first_person@diving') then
        TaskPlayAnim(ped, 'swimming@first_person@diving', 'dive_run_fwd_-45_loop', 8.0, -8.0, 700, 49, 0, false, false, false)
    end
    Wait(500)
    SetPedToRagdoll(ped, 1200, 1200, 0, false, false, false)
end)

RegisterNetEvent('joqer:contraintes:tackled', function(duration)
    SetPedToRagdoll(PlayerPedId(), duration, duration, 0, false, false, false)
end)

RegisterNetEvent('joqer:contraintes:helpUp', function()
    local ped = PlayerPedId()
    if IsPedRagdoll(ped) then
        SetPedToRagdoll(ped, 1, 1, 0, false, false, false)
        ClearPedTasks(ped)
    end
end)

CreateThread(function()
    while true do
        local hood = Joqer.IsLoaded() and mine('cagoule') ~= nil
        if hood then
            DrawRect(0.5, 0.5, 1.0, 1.0, 0, 0, 0, 252)
            Wait(0)
        else
            Wait(300)
        end
    end
end)

local bags = {}

CreateThread(function()
    local model = joaat('prop_money_bag_01')
    while true do
        Wait(1000)
        local seen = {}
        for _, player in ipairs(GetActivePlayers()) do
            local serverId = GetPlayerServerId(player)
            if Player(serverId).state.cagoule and player ~= PlayerId() then
                seen[serverId] = true
                if not bags[serverId] and Joqer.LoadModel(model) then
                    local ped = GetPlayerPed(player)
                    local coords = GetEntityCoords(ped)
                    local bag = CreateObject(model, coords.x, coords.y, coords.z, false, false, false)
                    AttachEntityToEntity(bag, ped, GetPedBoneIndex(ped, 12844), 0.2, 0.04, 0.0, 0.0, 270.0, 60.0, true, true, false, true, 1, true)
                    bags[serverId] = bag
                end
            end
        end
        for serverId, bag in pairs(bags) do
            if not seen[serverId] or not DoesEntityExist(bag) then
                if DoesEntityExist(bag) then DeleteEntity(bag) end
                bags[serverId] = nil
            end
        end
    end
end)
