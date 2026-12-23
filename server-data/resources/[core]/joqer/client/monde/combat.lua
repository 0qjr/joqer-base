local UNARMED = joaat('WEAPON_UNARMED')
local RUN_OVER, RAMMED = joaat('WEAPON_RUN_OVER_BY_CAR'), joaat('WEAPON_RAMMED_BY_CAR')
local ALARM_ZANCUDO = 'PORT_OF_LS_HEIST_FORT_ZANCUDO_ALARMS'
local CTRL = { SPRINT = 21, JUMP = 22, ATTACK = 24, AIM = 25, MELEE_HOLD = 345, MELEE_LEFT = 346, MELEE_RIGHT = 347 }
local LEG_BONES = { [58271] = true, [63931] = true, [2108] = true, [14201] = true, [36864] = true, [51826] = true, [20781] = true, [52301] = true, [35502] = true, [24806] = true }

local function direction(rotation)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    return vector3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))
end

local function trace(from, to, ped)
    local probe = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, ped, 4)
    local _, hit, at = GetShapeTestResult(probe)
    return hit == 1 or hit == true, at
end

local function peeking(ped)
    local camera = GetGameplayCamCoord()
    local far = camera + direction(GetGameplayCamRot(2)) * 80.0
    local hit, target = trace(camera, far, ped)
    if not hit then target = far end
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local blocked, at = trace(head, target, ped)
    return blocked and #(at - head) < 1.6 and #(target - at) > 1.5
end

CreateThread(function()
    local player = PlayerId()
    local crossed, checkedAt = false, 0
    while true do
        local ped = PlayerPedId()
        local wait = 200
        if IsPedArmed(ped, 4) and IsPlayerFreeAiming(player) then
            wait = 0
            if GlobalState.NoRightPeek then
                local now = GetGameTimer()
                if now - checkedAt > 80 then crossed, checkedAt = peeking(ped), now end
                if crossed then
                    DisablePlayerFiring(player, true)
                    DisableControlAction(0, CTRL.ATTACK, true)
                    Joqer.DrawText3D(GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.35), '~r~✖', 0.4)
                end
            end
            if not GlobalState.AllowStrafe then
                DisableControlAction(0, CTRL.JUMP, true)
                DisableControlAction(0, CTRL.SPRINT, true)
                SetPedMoveRateOverride(ped, 0.8)
            end
        end
        if not GlobalState.BikeHit then
            local vehicle = GetVehiclePedIsIn(ped, false)
            if vehicle ~= 0 and GetVehicleClass(vehicle) == 8 then
                wait = 0
                DisableControlAction(0, CTRL.MELEE_HOLD, true)
                DisableControlAction(0, CTRL.MELEE_LEFT, true)
                DisableControlAction(0, CTRL.MELEE_RIGHT, true)
            end
        end
        Wait(wait)
    end
end)

CreateThread(function()
    local carkill, zancudo, water
    while true do
        if carkill ~= GlobalState.AntiCarkill then
            carkill = GlobalState.AntiCarkill
            SetWeaponDamageModifier(RUN_OVER, carkill and 0.0 or 1.0)
            SetWeaponDamageModifier(RAMMED, carkill and 0.0 or 1.0)
        end
        if (zancudo or false) ~= (GlobalState.AlarmZancudo == true) then
            zancudo = GlobalState.AlarmZancudo == true
            if zancudo then
                local deadline = GetGameTimer() + 10000
                while not PrepareAlarm(ALARM_ZANCUDO) and GetGameTimer() < deadline do Wait(100) end
                StartAlarm(ALARM_ZANCUDO, true)
            else
                StopAlarm(ALARM_ZANCUDO, true)
            end
        end
        local level = GlobalState.SandyWater or JoqerConfig.Monde.EauSandy.Normal
        if water ~= level and (water or level ~= JoqerConfig.Monde.EauSandy.Normal) then
            water = level
            local done = {}
            for _, point in ipairs(JoqerConfig.Monde.EauSandy.Points) do
                local found, quad = GetWaterQuadAtCoords(point[1], point[2])
                quad = quad or found
                if type(quad) == 'number' and quad >= 0 and not done[quad] then
                    done[quad] = true
                    SetWaterQuadLevel(quad, level + 0.0)
                end
            end
        end
        Wait(1500)
    end
end)

AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' or not GlobalState.RagdollDamage then return end
    local ped = PlayerPedId()
    if args[1] ~= ped or IsPedRagdoll(ped) or GetVehiclePedIsIn(ped, false) ~= 0 or Joqer.Joueur.IsDead() then return end
    local hit, bone = GetPedLastDamageBone(ped)
    if hit and LEG_BONES[bone] and not HasEntityBeenDamagedByWeapon(ped, UNARMED, 0) then SetPedToRagdoll(ped, 1800, 2500, 0, true, true, false) end
end)

CreateThread(function()
    local settings = JoqerConfig.Monde.Afk
    local last, lastCoords, lastHeading, away, warned = GetGameTimer(), vector3(0.0, 0.0, 0.0), 0.0, false, false
    while true do
        Wait(1000)
        local ped = PlayerPedId()
        local coords, heading = GetEntityCoords(ped), GetGameplayCamRelativeHeading()
        local active = #(coords - lastCoords) > 0.5 or math.abs(heading - lastHeading) > 2.0 or Joqer.HasFocus() or GlobalState.DisableAfk or not Joqer.IsLoaded()
        if active then
            last, lastCoords, lastHeading, warned = GetGameTimer(), coords, heading, false
            if away then
                away = false
                LocalPlayer.state:set('isAFK', false, true)
            end
        else
            local minutes = (GetGameTimer() - last) / 60000
            if not away and minutes >= settings.AbsentMinutes then
                away = true
                LocalPlayer.state:set('isAFK', true, true)
                Joqer.Notify('~o~Vous êtes noté absent. Bougez pour revenir.', nil, 10000)
            end
            if settings.ExpulsionMinutes > 0 then
                if not warned and minutes >= settings.ExpulsionMinutes - 1 then
                    warned = true
                    Joqer.Notify('~r~Expulsion pour inactivité dans une minute.', nil, 15000)
                elseif minutes >= settings.ExpulsionMinutes then
                    TriggerServerEvent('joqer:monde:afkKick')
                    Wait(60000)
                end
            end
        end
    end
end)

local SNOW = { Xmas = true, Snowlight = true, Blizzard = true }
RegisterCommand('bouledeneige', function()
    local weather = tostring(GlobalState.Weather or '')
    if GlobalState.DisableSnowballs then return Joqer.Notify('~o~Les activités de neige sont désactivées.') end
    if not (weather:find('SnowLayer') or SNOW[weather:gsub('WetLayer', '')]) then return Joqer.Notify('~o~Il n\'y a pas de neige.') end
    local ped = PlayerPedId()
    if Joqer.HasFocus() or Joqer.Joueur.IsDead() or GetVehiclePedIsIn(ped, false) ~= 0 or GetInteriorFromEntity(ped) ~= 0 or IsPedSwimming(ped) then return end
    TriggerServerEvent('joqer:monde:snowball')
end, false)
RegisterKeyMapping('bouledeneige', 'Ramasser une boule de neige', 'keyboard', '')
