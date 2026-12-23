Joqer.Objets = {}

local Config = JoqerConfig.Props
local ARROW = '→→→'
local PLACE_CONTROLS = { 14, 15, 16, 17, 21, 22, 24, 25, 30, 31, 32, 33, 34, 35, 37, 38, 44, 140, 141, 142, 257 }
local HELP = 'ZQSD : déplacer · A/E : hauteur · Molette : tourner · Maj : rapide · G : poser au sol · Entrée : valider · Retour : annuler'

local props = {}
local spawned = {}
local stops = {}
local placing = false

function Joqer.Objets.Edit(entity, reach)
    if placing then return nil end
    placing = true
    local ped = PlayerPedId()
    local startCoords, startRotation = GetEntityCoords(entity), GetEntityRotation(entity, 2)
    local coords, heading = startCoords, startRotation.z
    FreezeEntityPosition(ped, true)
    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, false, false)
    SetEntityAlpha(entity, 180, false)
    local result
    while placing and DoesEntityExist(entity) do
        for _, control in ipairs(PLACE_CONTROLS) do DisableControlAction(0, control, true) end
        Joqer.Hud.ShowHelp(HELP)
        local speed = (IsDisabledControlPressed(0, 21) and 4.0 or 1.0) * GetFrameTime()
        local yaw = math.rad(GetGameplayCamRot(2).z)
        local forward, right = vector3(-math.sin(yaw), math.cos(yaw), 0.0), vector3(math.cos(yaw), math.sin(yaw), 0.0)
        local target = coords
        if IsDisabledControlPressed(0, 32) then target = target + forward * speed end
        if IsDisabledControlPressed(0, 33) then target = target - forward * speed end
        if IsDisabledControlPressed(0, 34) then target = target - right * speed end
        if IsDisabledControlPressed(0, 35) then target = target + right * speed end
        if IsDisabledControlPressed(0, 38) then target = target + vector3(0.0, 0.0, speed) end
        if IsDisabledControlPressed(0, 44) then target = target - vector3(0.0, 0.0, speed) end
        if not reach or #(target - GetEntityCoords(ped)) <= reach then coords = target end
        if IsDisabledControlJustPressed(0, 15) then heading = heading + 5.0 end
        if IsDisabledControlJustPressed(0, 14) then heading = heading - 5.0 end
        if IsControlJustPressed(0, 47) then
            local found, ground = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 1.0, false)
            if found then
                local minimum = GetModelDimensions(GetEntityModel(entity))
                coords = vector3(coords.x, coords.y, ground - minimum.z)
            end
        end
        SetEntityCoordsNoOffset(entity, coords.x, coords.y, coords.z, false, false, false)
        SetEntityRotation(entity, startRotation.x, startRotation.y, heading, 2, true)
        if IsControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 191) then
            result = true
            break
        end
        if IsControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 177) or Joqer.Joueur.IsDead() then break end
        Wait(0)
    end
    placing = false
    FreezeEntityPosition(ped, false)
    if not DoesEntityExist(entity) then return nil end
    ResetEntityAlpha(entity)
    SetEntityCollision(entity, true, true)
    if result then return coords, vector3(startRotation.x, startRotation.y, heading) end
    SetEntityCoordsNoOffset(entity, startCoords.x, startCoords.y, startCoords.z, false, false, false)
    SetEntityRotation(entity, startRotation.x, startRotation.y, startRotation.z, 2, true)
end

function Joqer.Objets.Preview(model, reach)
    local hash = Joqer.LoadModel(model)
    if not hash then
        Joqer.Notify('~r~Modèle introuvable.')
        return nil
    end
    local ped = PlayerPedId()
    local at = GetOffsetFromEntityInWorldCoords(ped, 0.0, 1.8, 0.0)
    local object = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityHeading(object, GetEntityHeading(ped))
    PlaceObjectOnGroundProperly(object)
    local coords, rotation = Joqer.Objets.Edit(object, reach)
    if DoesEntityExist(object) then DeleteEntity(object) end
    return coords, rotation
end

function Joqer.Objets.AskAndPlace(persistent)
    local model = Joqer.Input('Modèle de l\'objet', 'Ex : prop_bench_01a')
    if not model or model == '' then return end
    local coords, rotation = Joqer.Objets.Preview(model)
    if not coords then return end
    if persistent then
        Joqer.TriggerCallback('joqer:admin:run', 'createpropat', { model, coords.x, coords.y, coords.z, rotation.x, rotation.y, rotation.z })
    else
        TriggerServerEvent('joqer:objets:place', model, coords, rotation)
    end
end

function Joqer.Objets.Move(entity)
    if not Joqer.TakeControl(entity) and NetworkGetEntityIsNetworked(entity) then return Joqer.Notify('~r~Impossible de prendre le contrôle.') end
    Joqer.Objets.Edit(entity)
end

local function despawn(id)
    if spawned[id] and DoesEntityExist(spawned[id]) then DeleteEntity(spawned[id]) end
    spawned[id] = nil
end

RegisterNetEvent('joqer:objets:placed', function(prop) props[prop.id] = prop end)
RegisterNetEvent('joqer:objets:removed', function(id)
    props[id] = nil
    despawn(id)
end)

local function addStop(zone)
    if zone.bucket ~= Joqer.Markers.Routing() then return end
    local blip = AddBlipForRadius(zone.x, zone.y, zone.z, zone.radius)
    SetBlipColour(blip, 1)
    SetBlipAlpha(blip, 90)
    stops[zone.id] = { zone = AddRoadNodeSpeedZone(zone.x, zone.y, zone.z, zone.radius, 0.0, false), blip = blip }
end

RegisterNetEvent('joqer:objets:stopZone', addStop)
RegisterNetEvent('joqer:objets:stopZoneRemoved', function(id)
    local stop = stops[id]
    if not stop then return end
    RemoveRoadNodeSpeedZone(stop.zone)
    RemoveBlip(stop.blip)
    stops[id] = nil
end)

AddEventHandler('joqer:core:characterLoaded', function()
    CreateThread(function()
        local data = Joqer.TriggerCallback('joqer:objets:list') or {}
        for _, prop in pairs(data.props or {}) do props[prop.id] = prop end
        for _, zone in pairs(data.stops or {}) do
            if not stops[zone.id] then addStop(zone) end
        end
    end)
end)

CreateThread(function()
    while true do
        Wait(600)
        if next(props) or next(spawned) then
            local here, routing = GetEntityCoords(PlayerPedId()), Joqer.Markers.Routing()
            for id, prop in pairs(props) do
                local near = prop.bucket == routing and #(here - vector3(prop.x, prop.y, prop.z)) < Config.Affichage
                if near and not spawned[id] then
                    local hash = Joqer.LoadModel(prop.model)
                    if hash and props[id] then
                        local object = CreateObjectNoOffset(hash, prop.x, prop.y, prop.z, false, false, false)
                        SetEntityRotation(object, prop.rx, prop.ry, prop.rz, 2, true)
                        FreezeEntityPosition(object, true)
                        SetModelAsNoLongerNeeded(hash)
                        spawned[id] = object
                    end
                elseif not near and spawned[id] then
                    despawn(id)
                end
            end
        end
    end
end)

local function nearestProp()
    local here, best, bestDistance = GetEntityCoords(PlayerPedId()), nil, 3.0
    for id, prop in pairs(props) do
        local distance = #(here - vector3(prop.x, prop.y, prop.z))
        if distance < bestDistance then best, bestDistance = id, distance end
    end
    return best
end

local function hasService(list)
    for _, permission in ipairs(list) do
        if Joqer.Jobs.HasPermission(permission) then return true end
    end
    return false
end

function Joqer.Objets.CanStopTraffic()
    return hasService(Config.ZoneArret.permission)
end

function Joqer.Objets.Menu()
    local items = {}
    local function addAll(entries)
        for _, entry in ipairs(entries) do
            items[#items + 1] = { type = 'button', name = entry[1], rightLabel = ARROW, onSelect = function()
                Joqer.CloseMenu()
                CreateThread(function()
                    if GetVehiclePedIsIn(PlayerPedId(), false) ~= 0 then return Joqer.Notify('~r~Descendez du véhicule.') end
                    local coords, rotation = Joqer.Objets.Preview(entry[2], Config.Portee)
                    if coords then TriggerServerEvent('joqer:objets:place', entry[2], coords, rotation) end
                end)
            end }
        end
    end
    items[#items + 1] = { type = 'button', name = 'Ramasser l\'objet proche', rightLabel = ARROW, onSelect = function()
        local id = nearestProp()
        if not id then return Joqer.Notify('~r~Aucun objet proche.') end
        TriggerServerEvent('joqer:objets:remove', id)
    end }
    items[#items + 1] = { type = 'button', name = 'Retirer tous mes objets', rightLabel = ARROW, onSelect = function() TriggerServerEvent('joqer:objets:remove', 'tous') end }
    if hasService(Config.Service.permission) then
        items[#items + 1] = { type = 'subtitle', name = 'Matériel de service' }
        addAll(Config.Service.objets)
    end
    items[#items + 1] = { type = 'subtitle', name = 'Objets' }
    addAll(Config.Catalogue)
    return { title = JoqerConfig.ServerName, subtitle = 'Props', items = items }
end

function Joqer.Objets.StopMenu()
    local items = { { type = 'button', name = 'Retirer ma zone', rightLabel = ARROW, onSelect = function() TriggerServerEvent('joqer:objets:stopZone', 0) end } }
    for _, radius in ipairs({ 15, 25, 40, 60 }) do
        items[#items + 1] = { type = 'button', name = ('Arrêter la circulation à %d m'):format(radius), rightLabel = ARROW, onSelect = function() TriggerServerEvent('joqer:objets:stopZone', radius) end }
    end
    return { title = JoqerConfig.ServerName, subtitle = 'Zone d\'arrêt', items = items }
end
