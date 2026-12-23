Joqer.Interactions = {}

local Config = JoqerConfig.Interactions

local notes = {}
local alcohol = 0

local function addNote(note)
    notes[note.id] = { id = note.id, text = note.text, coords = vector3(note.x, note.y, note.z), bucket = note.bucket }
end

RegisterNetEvent('joqer:interactions:note', addNote)
RegisterNetEvent('joqer:interactions:noteRemoved', function(id) notes[id] = nil end)

AddEventHandler('joqer:core:characterLoaded', function()
    CreateThread(function()
        notes = {}
        for _, note in ipairs(Joqer.TriggerCallback('joqer:interactions:notes') or {}) do addNote(note) end
    end)
end)

function Joqer.Interactions.NearestNote(coords)
    local best, bestDistance = nil, 2.0
    for id, note in pairs(notes) do
        local distance = #(note.coords - coords)
        if distance < bestDistance then best, bestDistance = id, distance end
    end
    return best
end

CreateThread(function()
    while true do
        local shown = false
        if next(notes) then
            local here = GetEntityCoords(PlayerPedId())
            for _, note in pairs(notes) do
                if #(note.coords - here) < Config.Message.distance and note.bucket == Joqer.Markers.Routing() then
                    shown = true
                    Joqer.DrawText3D(note.coords + vector3(0.0, 0.0, 0.4), note.text)
                end
            end
        end
        Wait(shown and 0 or 500)
    end
end)

RegisterNetEvent('joqer:interactions:radio', function()
    Joqer.Inventaire.Close()
    Wait(200)
    ExecuteCommand('radio')
end)

RegisterNetEvent('joqer:interactions:clean', function(netId)
    local vehicle = Joqer.EntityFromNet(netId)
    if vehicle then
        SetVehicleDirtLevel(vehicle, 0.0)
        WashDecalsFromVehicle(vehicle, 1.0)
    end
end)

RegisterNetEvent('joqer:interactions:smoke', function()
    Joqer.Inventaire.Close()
    local ped = PlayerPedId()
    if GetVehiclePedIsIn(ped, false) == 0 then TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_SMOKING', 0, true) end
end)

RegisterNetEvent('joqer:interactions:drug', function(name)
    local effect = Config.Drogues[name]
    if not effect then return end
    Joqer.Inventaire.Close()
    local ped = PlayerPedId()
    if name == 'joint' and GetVehiclePedIsIn(ped, false) == 0 then
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_SMOKING_POT', 0, true)
    end
    Wait(3000)
    if effect.vie and not IsEntityDead(ped) then SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + effect.vie)) end
    if effect.armure and effect.armure > 0 then SetPedArmour(ped, math.min(100, GetPedArmour(ped) + effect.armure)) end
    AnimpostfxPlay(effect.effet, 0, true)
    if effect.vitesse then SetRunSprintMultiplierForPlayer(PlayerId(), effect.vitesse) end
    SetTimeout(effect.duree * 1000, function()
        AnimpostfxStop(effect.effet)
        if effect.vitesse then SetRunSprintMultiplierForPlayer(PlayerId(), 1.0) end
    end)
end)

RegisterNetEvent('joqer:interactions:drink', function(strength)
    alcohol = alcohol + strength
    if alcohol < Config.Alcool.titube or Joqer.Interactions.Drunk then return end
    Joqer.Interactions.Drunk = true
    CreateThread(function()
        local clip = 'move_m@drunk@moderatedrunk'
        RequestAnimSet(clip)
        while not HasAnimSetLoaded(clip) do Wait(0) end
        SetTimecycleModifier('spectator5')
        ShakeGameplayCam('DRUNK_SHAKE', 1.0)
        SetPedIsDrunk(PlayerPedId(), true)
        local nextDrop = GetGameTimer() + Config.Alcool.baisseSecondes * 1000
        while alcohol >= Config.Alcool.titube do
            local ped = PlayerPedId()
            SetPedMovementClipset(ped, clip, 0.5)
            if alcohol >= Config.Alcool.tombe and GetVehiclePedIsIn(ped, false) == 0 and math.random(100) <= 8 then SetPedToRagdoll(ped, 2500, 2500, 0, false, false, false) end
            if GetGameTimer() > nextDrop then
                alcohol, nextDrop = alcohol - 1, GetGameTimer() + Config.Alcool.baisseSecondes * 1000
            end
            Wait(1000)
        end
        ClearTimecycleModifier()
        StopGameplayCamShaking(true)
        SetPedIsDrunk(PlayerPedId(), false)
        ResetPedMovementClipset(PlayerPedId(), 0.5)
        TriggerEvent('joqer:animations:refreshWalk')
        Joqer.Interactions.Drunk = nil
    end)
end)

AddStateBagChangeHandler('musique', nil, function(bagName, _, station)
    CreateThread(function()
        local deadline = GetGameTimer() + 2000
        local vehicle = GetEntityFromStateBagName(bagName)
        while vehicle == 0 and GetGameTimer() < deadline do
            Wait(100)
            vehicle = GetEntityFromStateBagName(bagName)
        end
        if vehicle == 0 or not IsEntityAVehicle(vehicle) then return end
        SetVehicleRadioEnabled(vehicle, station ~= nil)
        SetVehicleRadioLoud(vehicle, station ~= nil)
        if station then
            if NetworkHasControlOfEntity(vehicle) and not GetIsVehicleEngineRunning(vehicle) then SetVehicleEngineOn(vehicle, true, true, false) end
            SetVehRadioStation(vehicle, station)
        else
            SetVehicleRadioEnabled(vehicle, true)
        end
    end)
end)

CreateThread(function()
    while true do
        local netId = Joqer.IsLoaded() and LocalPlayer.state.dansCoffre
        if netId then
            local ped = PlayerPedId()
            local vehicle = Joqer.EntityFromNet(netId, 1000)
            if vehicle and Joqer.LoadAnim('timetable@floyd@cryingonbed@base') then
                local _, maximum = GetModelDimensions(GetEntityModel(vehicle))
                local minimum = GetModelDimensions(GetEntityModel(vehicle))
                SetVehicleDoorOpen(vehicle, 5, false, false)
                Wait(400)
                AttachEntityToEntity(ped, vehicle, 0, 0.0, minimum.y + 0.9, maximum.z * 0.35, 0.0, 0.0, 90.0, false, false, false, false, 2, true)
                TaskPlayAnim(ped, 'timetable@floyd@cryingonbed@base', 'base', 8.0, -8.0, -1, 1, 0, false, false, false)
                SetVehicleDoorShut(vehicle, 5, false)
                SetEntityVisible(ped, false, false)
                while LocalPlayer.state.dansCoffre and DoesEntityExist(vehicle) do
                    Joqer.Hud.ShowHelp('~38~ Sortir du coffre')
                    DisableControlAction(0, 24, true)
                    DisableControlAction(0, 25, true)
                    DisableControlAction(0, 37, true)
                    if IsControlJustPressed(0, 38) and GetVehicleDoorLockStatus(vehicle) ~= 2 then TriggerServerEvent('joqer:interactions:leaveTrunk') end
                    Wait(0)
                end
                DetachEntity(ped, true, true)
                SetEntityVisible(ped, true, false)
                StopAnimTask(ped, 'timetable@floyd@cryingonbed@base', 'base', 3.0)
                if DoesEntityExist(vehicle) then
                    SetVehicleDoorOpen(vehicle, 5, false, false)
                    local out = GetOffsetFromEntityInWorldCoords(vehicle, 0.0, minimum.y - 0.8, 0.0)
                    SetEntityCoords(ped, out.x, out.y, out.z, false, false, false, false)
                    SetTimeout(800, function() if DoesEntityExist(vehicle) then SetVehicleDoorShut(vehicle, 5, false) end end)
                end
            else
                TriggerServerEvent('joqer:interactions:leaveTrunk')
                Wait(1000)
            end
        else
            Wait(500)
        end
    end
end)

function Joqer.Interactions.SellVehicle(target)
    CreateThread(function()
        local items = {}
        for _, vehicle in ipairs(Joqer.TriggerCallback('joqer:interactions:myVehicles') or {}) do
            items[#items + 1] = { type = 'button', name = vehicle.label or vehicle.model, rightLabel = vehicle.plate, onSelect = function()
                CreateThread(function()
                    local price = tonumber(Joqer.Input('Prix de vente'))
                    if not price then return end
                    Joqer.CloseMenu()
                    TriggerServerEvent('joqer:interactions:offerVehicle', target, vehicle.plate, price)
                end)
            end }
        end
        if #items == 0 then return Joqer.Notify('~r~Vous n\'avez aucun véhicule à vendre.') end
        Joqer.OpenMenu({ title = JoqerConfig.ServerName, subtitle = 'Vendre un véhicule', items = items })
    end)
end

RegisterNetEvent('joqer:interactions:vehicleOffer', function(seller, model, plate, price)
    CreateThread(function()
        local index = Joqer.Prompt({
            title = ('%s vous vend %s (%s) pour %d $'):format(seller, model, plate, price), column = true,
            buttons = { { text = 'Refuser', color = 'red', icon = 'cancel' }, { text = 'Payer en espèces', color = 'black', icon = 'wallet' }, { text = 'Payer par la banque', color = 'black', icon = 'card' } }
        })
        TriggerServerEvent('joqer:interactions:answerOffer', index == 2 and 'cash' or index == 3 and 'bank' or nil)
    end)
end)

function Joqer.Interactions.Analyse(target)
    CreateThread(function()
        local data = Joqer.TriggerCallback('joqer:interactions:irs', target)
        if not data then return Joqer.Notify('~r~Analyse impossible : prenez votre service.') end
        local items = { { type = 'button', name = 'Espèces', rightLabel = data.cash .. ' $' } }
        for _, account in ipairs(data.accounts) do
            items[#items + 1] = { type = 'subtitle', name = account.label }
            items[#items + 1] = { type = 'button', name = 'Solde', rightLabel = tostring(account.balance) .. ' $' }
            for _, move in ipairs(account.moves or {}) do
                items[#items + 1] = { type = 'button', name = tostring(move.reference or move.kind), rightLabel = tostring(move.amount) .. ' $', description = tostring(move.counterparty or '') }
            end
        end
        Joqer.OpenMenu({ title = JoqerConfig.ServerName, subtitle = data.name, items = items })
    end)
end

RegisterNetEvent('joqer:interactions:bleed', function()
    local ped = PlayerPedId()
    ApplyPedDamagePack(ped, 'BigHitByVehicle', 0.0, 1.0)
end)

CreateThread(function()
    while true do
        local shown = false
        if Joqer.IsLoaded() then
            local here = GetEntityCoords(PlayerPedId())
            for _, player in ipairs(GetActivePlayers()) do
                local text = Player(GetPlayerServerId(player)).state.texteTete
                local ped = text and GetPlayerPed(player) or 0
                if ped ~= 0 and IsEntityVisible(ped) and #(GetEntityCoords(ped) - here) < 15.0 then
                    shown = true
                    Joqer.DrawText3D(GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0) + vector3(0.0, 0.0, 0.45), text)
                end
            end
        end
        Wait(shown and 0 or 700)
    end
end)
