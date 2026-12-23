local Config = JoqerConfig.Evenements
local USE_CONTROL = 38
local FALL_MS, FALL_HEIGHT = 12000, 90.0

local crates = {}

local function removeCrate(id)
    local crate = crates[id]
    if not crate then return end
    crates[id] = nil
    if crate.object and DoesEntityExist(crate.object) then DeleteEntity(crate.object) end
    if crate.blip then RemoveBlip(crate.blip) end
end

local function spawnCrate(crate, falling)
    local view, definition = crate.view, Config.Largages[crate.view.kind]
    local hash = Joqer.LoadModel(definition.modele)
    if not hash or not crates[view.id] then return end
    local object = CreateObjectNoOffset(type(hash) == 'number' and hash or joaat(definition.modele), view.x, view.y, view.z + (falling and FALL_HEIGHT or 0.0), false, false, false)
    crate.object = object
    FreezeEntityPosition(object, true)
    if falling then
        local start = GetGameTimer()
        while GetGameTimer() - start < FALL_MS and DoesEntityExist(object) do
            local progress = (GetGameTimer() - start) / FALL_MS
            SetEntityCoordsNoOffset(object, view.x, view.y, view.z + FALL_HEIGHT * (1.0 - progress), false, false, false)
            Wait(0)
        end
    end
    if not DoesEntityExist(object) then return end
    SetEntityCoordsNoOffset(object, view.x, view.y, view.z + 0.2, false, false, false)
    PlaceObjectOnGroundProperly(object)
    crate.landed = true
end

RegisterNetEvent('joqer:evenements:crate', function(view, falling)
    local definition = Config.Largages[view.kind]
    if crates[view.id] or not definition then return end
    local crate = { view = view, landed = false }
    crates[view.id] = crate
    if not definition.illegal or #(GetEntityCoords(PlayerPedId()) - vector3(view.x, view.y, view.z)) < 1500.0 then
        crate.blip = AddBlipForCoord(view.x, view.y, view.z)
        SetBlipSprite(crate.blip, definition.blip)
        SetBlipColour(crate.blip, definition.couleur)
        SetBlipScale(crate.blip, 0.8)
        Joqer.SetBlipName(crate.blip, definition.nom)
        if definition.illegal then Joqer.Notify('~o~Une caisse vient de tomber dans le secteur...', nil, 12000) end
    end
    CreateThread(function() spawnCrate(crate, falling) end)
end)

RegisterNetEvent('joqer:evenements:crateGone', removeCrate)

CreateThread(function()
    while true do
        local wait = 800
        if next(crates) then
            local ped = PlayerPedId()
            local here = GetEntityCoords(ped)
            for id, crate in pairs(crates) do
                local distance = #(here - vector3(crate.view.x, crate.view.y, crate.view.z))
                if crate.landed and distance < 2.8 and GetVehiclePedIsIn(ped, false) == 0 and not Joqer.HasFocus() and not Joqer.Joueur.IsDead() then
                    wait = 0
                    Joqer.Hud.ShowHelp('~38~ Ouvrir la caisse')
                    if IsControlJustPressed(0, USE_CONTROL) then TriggerServerEvent('joqer:evenements:open', id) end
                end
            end
        end
        Wait(wait)
    end
end)

local function loadParticles(asset)
    RequestNamedPtfxAsset(asset)
    local deadline = GetGameTimer() + 5000
    while not HasNamedPtfxAssetLoaded(asset) and GetGameTimer() < deadline do Wait(0) end
    return HasNamedPtfxAssetLoaded(asset)
end

CreateThread(function()
    local handles = {}
    local function clear()
        for _, handle in ipairs(handles) do StopParticleFxLooped(handle, false) end
        handles = {}
    end
    while true do
        local tornado = GlobalState.Tornade
        local now = GetCloudTimeAsInt()
        if type(tornado) ~= 'table' or now >= tornado.stop then
            if #handles > 0 then clear() end
            Wait(1000)
        else
            local elapsed = now - tornado.start + (GetGameTimer() % 1000) / 1000
            local travel = elapsed * Config.Tornade.Vitesse
            local x, y = tornado.x + tornado.dx * travel + math.sin(elapsed / 9) * 14.0, tornado.y + tornado.dy * travel + math.cos(elapsed / 7) * 14.0
            local ped = PlayerPedId()
            local here = GetEntityCoords(ped)
            local distance = #(vector2(here.x, here.y) - vector2(x, y))
            if distance > 900.0 then
                if #handles > 0 then clear() end
                Wait(500)
            else
                local found, ground = GetGroundZFor_3dCoord(x, y, tornado.z + 80.0, false)
                local z = found and ground or tornado.z
                if #handles == 0 and loadParticles('core') then
                    for index = 1, 24 do
                        UseParticleFxAsset('core')
                        handles[index] = StartParticleFxLoopedAtCoord('ent_amb_smoke_foundry', x, y, z, 0.0, 0.0, 0.0, 1.0 + index * 0.35, false, false, false, false)
                    end
                end
                for index, handle in ipairs(handles) do
                    local angle, radius = elapsed * 5.0 + index * 0.9, 1.5 + index * 0.55
                    SetParticleFxLoopedOffsets(handle, x + math.cos(angle) * radius, y + math.sin(angle) * radius, z + index * 2.4, 0.0, 0.0, 0.0)
                end
                local reach = Config.Tornade.Rayon
                local function pull(entity, force)
                    local at = GetEntityCoords(entity)
                    local gap = vector3(x - at.x, y - at.y, 0.0)
                    local length = math.max(1.0, #gap)
                    if length > reach then return end
                    local strength = force * (1.0 - length / reach)
                    local swirl = vector3(-gap.y / length, gap.x / length, 0.0)
                    ApplyForceToEntity(entity, 1, (gap.x / length * 0.8 + swirl.x) * strength, (gap.y / length * 0.8 + swirl.y) * strength, strength * 1.1, 0.0, 0.0, 0.0, 0, false, true, true, false, true)
                end
                if distance < reach + 60.0 then
                    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
                        if NetworkHasControlOfEntity(vehicle) and not IsEntityPositionFrozen(vehicle) then pull(vehicle, 2.2) end
                    end
                    if distance < reach and GetVehiclePedIsIn(ped, false) == 0 and GetInteriorFromEntity(ped) == 0 then
                        if distance < 14.0 and not IsPedRagdoll(ped) then SetPedToRagdoll(ped, 3000, 4000, 0, true, true, false) end
                        pull(ped, 1.4)
                    end
                    ShakeGameplayCam('ROAD_VIBRATION_SHAKE', 0.5)
                end
                Wait(0)
            end
        end
    end
end)

RegisterNetEvent('joqer:evenements:fireworks', function(x, y, z)
    if #(GetEntityCoords(PlayerPedId()) - vector3(x, y, z)) > 600.0 or not loadParticles('scr_indep_fireworks') then return end
    local effects = { 'scr_indep_firework_starburst', 'scr_indep_firework_fountain', 'scr_indep_firework_shotburst', 'scr_indep_firework_trailburst' }
    for shot = 1, Config.FeuArtifice.Tirs do
        UseParticleFxAsset('scr_indep_fireworks')
        local angle = shot * 2.4
        StartParticleFxNonLoopedAtCoord(effects[shot % #effects + 1], x + math.cos(angle) * 6.0, y + math.sin(angle) * 6.0, z + 0.5, 0.0, 0.0, 0.0, 1.6, false, false, false)
        Wait(Config.FeuArtifice.Intervalle)
    end
    RemoveNamedPtfxAsset('scr_indep_fireworks')
end)

local messageId = 0
RegisterNetEvent('joqer:evenements:bigMessage', function(title, text, seconds)
    messageId = messageId + 1
    local id = messageId
    local scaleform = RequestScaleformMovie('MP_BIG_MESSAGE_FREEMODE')
    local limit = GetGameTimer() + 5000
    while not HasScaleformMovieLoaded(scaleform) do
        if GetGameTimer() > limit then return end
        Wait(0)
    end
    BeginScaleformMovieMethod(scaleform, 'SHOW_SHARD_WASTED_MP_MESSAGE')
    ScaleformMovieMethodAddParamTextureNameString(title)
    ScaleformMovieMethodAddParamTextureNameString(text)
    EndScaleformMovieMethod()
    PlaySoundFrontend(-1, 'CHALLENGE_UNLOCKED', 'HUD_AWARDS', true)
    local stopAt = GetGameTimer() + seconds * 1000
    while GetGameTimer() < stopAt and id == messageId do
        DrawScaleformMovieFullscreen(scaleform, 255, 255, 255, 255, 0)
        Wait(0)
    end
    SetScaleformMovieAsNoLongerNeeded(scaleform)
end)

RegisterNetEvent('joqer:evenements:stopSounds', function()
    StopAllAlarms(true)
    StopStream()
    StopAudioScenes()
    for id = 0, 99 do StopSound(id) end
end)

local soleil = nil
RegisterNetEvent('joqer:evenements:soleil', function(text, red)
    local running = soleil ~= nil
    soleil = { text = text, red = red }
    PlaySoundFrontend(-1, red and 'CHECKPOINT_MISSED' or 'CHECKPOINT_NORMAL', 'HUD_MINI_GAME_SOUNDSET', true)
    if running then return end
    CreateThread(function()
        while soleil do
            SetTextFont(4)
            SetTextScale(0.0, 1.6)
            SetTextColour(soleil.red and 235 or 130, soleil.red and 50 or 230, soleil.red and 70 or 130, 240)
            SetTextOutline()
            SetTextCentre(true)
            BeginTextCommandDisplayText('STRING')
            AddTextComponentSubstringPlayerName(soleil.text)
            EndTextCommandDisplayText(0.5, 0.14)
            Wait(0)
        end
    end)
end)
RegisterNetEvent('joqer:evenements:soleilEnd', function() soleil = nil end)

CreateThread(function()
    local reported = 0
    while true do
        Wait(250)
        local vehicle = GetVehiclePedIsTryingToEnter(PlayerPedId())
        if vehicle ~= 0 and vehicle ~= reported and NetworkGetEntityIsNetworked(vehicle) then
            local driver = GetPedInVehicleSeat(vehicle, -1)
            if driver ~= 0 and not IsPedAPlayer(driver) and not IsPedDeadOrDying(driver, true) then
                reported = vehicle
                TriggerServerEvent('joqer:monde:carjack', NetworkGetNetworkIdFromEntity(vehicle))
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(crates) do removeCrate(id) end
end)
