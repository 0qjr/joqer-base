Joqer.Elements = {}

local Config = JoqerConfig.Elements
local USE_CONTROL = 38

local elements = {}
local live = {}
local runtimes = {}
local nearest = nil
local prompting = nil

function Joqer.Elements.Runtime(kind, runtime)
    runtimes[kind] = runtime
end

function Joqer.Elements.Of(kind)
    local list = {}
    for _, element in pairs(elements) do
        if element.kind == kind then list[#list + 1] = element end
    end
    return list
end

function Joqer.Elements.Prompting()
    return prompting
end

local function position(element)
    return vector3(element.x, element.y, element.z)
end

local function rgb(hex)
    return tonumber(hex:sub(2, 3), 16) or 255, tonumber(hex:sub(4, 5), 16) or 255, tonumber(hex:sub(6, 7), 16) or 255
end

local function hide(id)
    local entry = live[id]
    if not entry then return end
    live[id] = nil
    local runtime = runtimes[entry.element.kind]
    if runtime and runtime.hide then runtime.hide(entry.element, entry.state) end
    if nearest and nearest.id == id then nearest = nil end
end

local function set(id, element)
    hide(id)
    elements[id] = element
    TriggerEvent('joqer:elements:changed', id, element)
end

RegisterNetEvent('joqer:elements:set', function(id, element) set(id, element) end)
RegisterNetEvent('joqer:elements:all', function(list)
    for id in pairs(live) do hide(id) end
    elements = {}
    for id, element in pairs(list) do elements[tonumber(id)] = element end
    TriggerEvent('joqer:elements:changed')
end)

CreateThread(function()
    while true do
        Wait(500)
        if Joqer.IsLoaded() then
            local here, routing = GetEntityCoords(PlayerPedId()), Joqer.Markers.Routing()
            for id, element in pairs(elements) do
                local runtime, kind = runtimes[element.kind], Config.Kinds[element.kind]
                local near = runtime ~= nil and element.enabled and (kind.partout or (element.bucket == routing and #(here - position(element)) < kind.portee))
                if near and not live[id] then
                    live[id] = { element = element, state = {} }
                    if runtime.show then CreateThread(function() runtime.show(element, live[id] and live[id].state or {}) end) end
                elseif not near and live[id] then
                    hide(id)
                end
            end
        end
    end
end)

CreateThread(function()
    while true do
        local busy = false
        local ped = PlayerPedId()
        local here = GetEntityCoords(ped)
        local best, bestDistance = nil, math.huge
        for _, entry in pairs(live) do
            local runtime, element = runtimes[entry.element.kind], entry.element
            local distance = #(here - position(element))
            if runtime.draw then
                busy = true
                runtime.draw(element, entry.state, distance)
            end
            if runtime.prompt and distance <= (runtime.reach and runtime.reach(element) or Config.PorteeUsage) and distance < bestDistance then best, bestDistance = element, distance end
        end
        nearest = best
        prompting = nil
        if best and GetVehiclePedIsIn(ped, false) == 0 and not Joqer.HasFocus() and not Joqer.Joueur.IsDead() then
            busy = true
            local text = runtimes[best.kind].prompt(best)
            if text then
                prompting = best.kind
                Joqer.Hud.ShowHelp('~38~ ' .. text)
                if IsControlJustPressed(0, USE_CONTROL) then TriggerServerEvent('joqer:elements:use', best.id) end
            end
        end
        Wait(busy and 0 or 300)
    end
end)

Joqer.Elements.Runtime('texte', { draw = function(element, _, distance)
    if distance > element.data.distance then return end
    local onScreen, x, y = GetScreenCoordFromWorldCoord(element.x, element.y, element.z + 0.5)
    if not onScreen then return end
    local r, g, b = rgb(element.data.couleur)
    SetTextScale(0.0, element.data.taille / 100)
    SetTextFont(4)
    SetTextColour(r, g, b, 235)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(element.data.texte)
    EndTextCommandDisplayText(x, y)
end })

Joqer.Elements.Runtime('lumiere', { draw = function(element)
    if element.data.clignote and GetGameTimer() % 1000 < 500 then return end
    local r, g, b = rgb(element.data.couleur)
    DrawLightWithRange(element.x, element.y, element.z + 0.5, r, g, b, element.data.rayon + 0.0, element.data.intensite + 0.0)
end })

Joqer.Elements.Runtime('particule', {
    show = function(element, state)
        RequestNamedPtfxAsset(element.data.dictionnaire)
        local deadline = GetGameTimer() + 5000
        while not HasNamedPtfxAssetLoaded(element.data.dictionnaire) do
            if GetGameTimer() > deadline then return end
            Wait(50)
        end
        if not live[element.id] then return end
        UseParticleFxAsset(element.data.dictionnaire)
        state.handle = StartParticleFxLoopedAtCoord(element.data.nom, element.x, element.y, element.z, 0.0, 0.0, element.h, element.data.echelle / 10, false, false, false, false)
    end,
    hide = function(_, state) if state.handle then StopParticleFxLooped(state.handle, false) end end
})

Joqer.Elements.Runtime('son', {
    show = function(element, state)
        state.active = true
        while state.active and live[element.id] do
            if #(GetEntityCoords(PlayerPedId()) - position(element)) <= element.data.portee then
                state.sound = GetSoundId()
                PlaySoundFromCoord(state.sound, element.data.nom, element.x, element.y, element.z, element.data.groupe, false, math.floor(element.data.portee), false)
                ReleaseSoundId(state.sound)
                if element.data.repeter == 0 then return end
            end
            Wait(math.max(1, element.data.repeter) * 1000)
        end
    end,
    hide = function(_, state)
        state.active = false
        if state.sound then StopSound(state.sound) end
    end
})

Joqer.Elements.Runtime('animal', {
    show = function(element, state)
        state.peds = {}
        local hash = Joqer.LoadModel(element.data.modele)
        if not hash then return end
        for index = 1, element.data.nombre do
            if not live[element.id] then break end
            local angle = index / element.data.nombre * math.pi * 2
            local x, y = element.x + math.cos(angle) * element.data.rayon * 0.4, element.y + math.sin(angle) * element.data.rayon * 0.4
            local found, ground = GetGroundZFor_3dCoord(x, y, element.z + 5.0, false)
            local ped = CreatePed(28, hash, x, y, found and ground or element.z, math.random(360) + 0.0, false, false)
            SetBlockingOfNonTemporaryEvents(ped, false)
            TaskWanderInArea(ped, element.x, element.y, element.z, element.data.rayon + 0.0, 5.0, 10.0)
            state.peds[index] = ped
        end
        SetModelAsNoLongerNeeded(hash)
        if not live[element.id] then
            for _, ped in ipairs(state.peds) do DeleteEntity(ped) end
        end
    end,
    hide = function(_, state)
        for _, ped in ipairs(state.peds or {}) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
    end
})

local function doorHash(element)
    return joaat('joqer_porte_' .. element.id)
end

Joqer.Elements.Runtime('porte', {
    show = function(element)
        local model = tonumber(element.data.modele) or joaat(element.data.modele)
        local hash = doorHash(element)
        if not IsDoorRegisteredWithSystem(hash) then AddDoorToSystem(hash, model, element.x, element.y, element.z, false, false, false) end
        DoorSystemSetDoorState(hash, element.data.verrouillee and 1 or 0, false, false)
    end,
    hide = function(element)
        if IsDoorRegisteredWithSystem(doorHash(element)) then RemoveDoorFromSystem(doorHash(element)) end
    end,
    draw = function(element, _, distance)
        if distance < element.data.portee then Joqer.DrawText3D(position(element), element.data.verrouillee and '~r~Verrouillée' or '~g~Ouverte') end
    end,
    prompt = function(element)
        if element.data.groupes:match('^%s*$') then return nil end
        return element.data.verrouillee and 'Déverrouiller' or 'Verrouiller'
    end,
    reach = function(element) return element.data.portee end
})

Joqer.Elements.Runtime('loot', {
    show = function(element, state)
        if element.data.modele == '' then return end
        local hash = Joqer.LoadModel(element.data.modele)
        if not hash or not live[element.id] then return end
        state.object = CreateObjectNoOffset(hash, element.x, element.y, element.z, false, false, false)
        SetEntityHeading(state.object, element.h)
        PlaceObjectOnGroundProperly(state.object)
        FreezeEntityPosition(state.object, true)
        SetModelAsNoLongerNeeded(hash)
    end,
    hide = function(_, state) if state.object and DoesEntityExist(state.object) then DeleteEntity(state.object) end end,
    prompt = function() return 'Fouiller' end
})

Joqer.Elements.Runtime('emote', { prompt = function(element) return element.data.libelle end })
Joqer.Elements.Runtime('recolte', {
    prompt = function(element) return element.data.libelle end,
    reach = function(element) return element.data.rayon end,
    draw = function(element, _, distance)
        if distance < 25.0 and element.data.rayon <= 6 then
            DrawMarker(27, element.x, element.y, element.z - 0.95, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, element.data.rayon * 2.0, element.data.rayon * 2.0, 0.6, 255, 46, 126, 120, false, false, 2, false, nil, nil, false)
        end
    end
})
Joqer.Elements.Runtime('braquage', { prompt = function(element)
    if Joqer.Activites.IsRobbing() or (element.data.arme and not IsPedArmed(PlayerPedId(), 7)) then return nil end
    return 'Braquer : ' .. element.name
end })
Joqer.Elements.Runtime('marche', {
    show = function(element, state)
        if element.data.modele == '' then return end
        local hash = Joqer.LoadModel(element.data.modele)
        if not hash or not IsModelAPed(hash) or not live[element.id] then return end
        state.ped = CreatePed(4, hash, element.x, element.y, element.z - 1.0, element.h, false, false)
        SetModelAsNoLongerNeeded(hash)
        FreezeEntityPosition(state.ped, true)
        SetEntityInvincible(state.ped, true)
        SetBlockingOfNonTemporaryEvents(state.ped, true)
        TaskStartScenarioInPlace(state.ped, 'WORLD_HUMAN_SMOKING', 0, true)
    end,
    hide = function(_, state) if state.ped and DoesEntityExist(state.ped) then DeleteEntity(state.ped) end end,
    prompt = function() return 'Parler' end
})

RegisterNetEvent('joqer:elements:emote', function(id)
    local element = elements[id]
    if not element or not tostring(element.data.emote):match('^[%w_%-]+$') then return end
    SetEntityHeading(PlayerPedId(), element.h)
    ExecuteCommand('e ' .. element.data.emote)
end)

local inside = {}
local zoneBlips = {}

local function refreshZoneBlips()
    for _, blip in ipairs(zoneBlips) do RemoveBlip(blip) end
    zoneBlips = {}
    for _, element in pairs(elements) do
        if element.kind == 'zone' and element.enabled and element.data.carte then
            local radius = AddBlipForRadius(element.x, element.y, element.z, element.data.rayon + 0.0)
            SetBlipColour(radius, math.floor(element.data.couleur))
            SetBlipAlpha(radius, 80)
            zoneBlips[#zoneBlips + 1] = radius
        elseif element.kind == 'recolte' and element.enabled and element.data.blip > 0 and not element.data.illegal then
            local blip = AddBlipForCoord(element.x, element.y, element.z)
            SetBlipSprite(blip, math.floor(element.data.blip))
            SetBlipScale(blip, 0.7)
            SetBlipColour(blip, 48)
            SetBlipAsShortRange(blip, true)
            Joqer.SetBlipName(blip, element.name)
            zoneBlips[#zoneBlips + 1] = blip
        end
    end
end
AddEventHandler('joqer:elements:changed', refreshZoneBlips)

Joqer.Elements.Runtime('zone', {
    draw = function(element, state, distance)
        local within = distance <= element.data.rayon
        if within ~= (inside[element.id] == true) then
            inside[element.id] = within or nil
            local text = within and element.data.entree or element.data.sortie
            if text ~= '' then Joqer.Notify(text) end
            if not within and element.data.vitesse > 0 then
                local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
                if vehicle ~= 0 then SetVehicleMaxSpeed(vehicle, 0.0) end
            end
        end
        if not within then return end
        local ped = PlayerPedId()
        if element.data.sanscombat and not Joqer.Admin.IsNoclip() then
            DisablePlayerFiring(PlayerId(), true)
            for _, control in ipairs({ 24, 25, 45, 140, 141, 142, 257, 263 }) do DisableControlAction(0, control, true) end
        end
        if element.data.vitesse > 0 then
            local vehicle = GetVehiclePedIsIn(ped, false)
            if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then SetVehicleMaxSpeed(vehicle, element.data.vitesse / 3.6) end
        end
        if element.data.sanspnj then
            SetPedDensityMultiplierThisFrame(0.0)
            SetVehicleDensityMultiplierThisFrame(0.0)
        end
        state.within = true
    end,
    hide = function(element) inside[element.id] = nil end
})

Joqer.Elements.Runtime('texture', {
    show = function(element, state)
        local data = element.data
        if data.dictionnaire == '' or data.nom == '' or data.url == '' then return end
        local name = 'joqer_texture_' .. element.id
        local dictionary = CreateRuntimeTxd(name)
        state.dui = CreateDui(data.url, math.floor(data.largeur), math.floor(data.hauteur))
        CreateRuntimeTextureFromDuiHandle(dictionary, 'image', GetDuiHandle(state.dui))
        AddReplaceTexture(data.dictionnaire, data.nom, name, 'image')
    end,
    hide = function(element, state)
        if not state.dui then return end
        RemoveReplaceTexture(element.data.dictionnaire, element.data.nom)
        DestroyDui(state.dui)
    end
})

function Joqer.Elements.Watch(camera)
    CreateThread(function()
        local ped = PlayerPedId()
        Joqer.CloseMenu()
        DoScreenFadeOut(200)
        Wait(250)
        local handle = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', camera.x, camera.y, camera.z, camera.data.inclinaison + 0.0, 0.0, camera.h, camera.data.zoom + 0.0, false, 2)
        SetFocusPosAndVel(camera.x, camera.y, camera.z, 0.0, 0.0, 0.0)
        SetCamActive(handle, true)
        RenderScriptCams(true, false, 0, true, true)
        SetTimecycleModifier('scanline_cam_cheap')
        FreezeEntityPosition(ped, true)
        DoScreenFadeIn(200)
        local heading, pitch = camera.h, camera.data.inclinaison + 0.0
        while not IsControlJustPressed(0, 177) and not Joqer.Joueur.IsDead() do
            DisableAllControlActions(0)
            EnableControlAction(0, 177, true)
            EnableControlAction(0, 249, true)
            if IsDisabledControlPressed(0, 34) then heading = heading + 25.0 * GetFrameTime() end
            if IsDisabledControlPressed(0, 35) then heading = heading - 25.0 * GetFrameTime() end
            if IsDisabledControlPressed(0, 32) then pitch = math.min(60.0, pitch + 20.0 * GetFrameTime()) end
            if IsDisabledControlPressed(0, 33) then pitch = math.max(-85.0, pitch - 20.0 * GetFrameTime()) end
            heading = math.max(camera.h - 60.0, math.min(camera.h + 60.0, heading))
            SetCamRot(handle, pitch, 0.0, heading, 2)
            Joqer.Hud.ShowHelp(camera.name .. ' · ZQSD : tourner · Retour : quitter')
            Wait(0)
        end
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(handle, false)
        ClearFocus()
        ClearTimecycleModifier()
        FreezeEntityPosition(ped, false)
    end)
end

function Joqer.Elements.CamerasMenu(parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Caméras', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local items = {}
        for _, camera in ipairs(Joqer.TriggerCallback('joqer:elements:cameras') or {}) do
            items[#items + 1] = { type = 'button', name = camera.name, rightLabel = '→→→', onSelect = function() Joqer.Elements.Watch(camera) end }
        end
        if #items == 0 then items[1] = { type = 'button', name = 'Aucune caméra accessible' } end
        menu.items = items
        Joqer.RefreshMenu()
    end)
    return menu
end

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for id in pairs(live) do hide(id) end
end)
