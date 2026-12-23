Joqer.Objets = {}

local Config = JoqerConfig.Props

local placed = {}
local nextId = 0
local stops = {}

local function serviceOf(list, src)
    for _, permission in ipairs(list) do
        if Joqer.Jobs.Can(src, permission, true) then return true end
    end
    return false
end

local function listed(catalogue, model)
    for _, entry in ipairs(catalogue) do
        if entry[2] == model then return true end
    end
    return false
end

local function validVector(value)
    return type(value) == 'vector3' and value.x == value.x and math.abs(value.x) < 20000 and math.abs(value.y) < 20000
end

local function remove(id)
    placed[id] = nil
    TriggerClientEvent('joqer:objets:removed', -1, id)
end

RegisterNetEvent('joqer:objets:place', function(model, coords, rotation)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or type(model) ~= 'string' or not validVector(coords) or not validVector(rotation) or Joqer.Joueur.IsDead(src) or Player(src).state.menotte then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - coords) > Config.Portee + 2.0 then return Joqer.Notify(src, '~r~Trop loin...') end
    local service = listed(Config.Service.objets, model) and serviceOf(Config.Service.permission, src)
    if not service and not listed(Config.Catalogue, model) then return end
    if not service and Joqer.Monde.Actif('props_staff') and not Joqer.Admin.IsStaffMode(src) then return Joqer.Notify(src, '~r~La pose d\'objets est réservée au staff.') end
    local count, limit = 0, service and Config.Service.ParJoueur or Config.ParJoueur
    for _, prop in pairs(placed) do
        if prop.charId == character.id and prop.service == service then count = count + 1 end
    end
    if count >= limit then return Joqer.Notify(src, ('~r~%d objets maximum : ramassez-en un.'):format(limit)) end
    nextId = nextId + 1
    placed[nextId] = {
        id = nextId, charId = character.id, model = model, x = coords.x, y = coords.y, z = coords.z, rx = rotation.x, ry = rotation.y, rz = rotation.z,
        bucket = GetPlayerRoutingBucket(src), ends = os.time() + Config.DureeMinutes * 60, service = service
    }
    TriggerClientEvent('joqer:objets:placed', -1, placed[nextId])
    Joqer.Log('objets', '%s : pose %s', src, model)
end)

RegisterNetEvent('joqer:objets:remove', function(id)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character then return end
    if id == 'tous' then
        for key, prop in pairs(placed) do
            if prop.charId == character.id then remove(key) end
        end
        return
    end
    local prop = placed[math.tointeger(tonumber(id)) or -1]
    if not prop then return end
    local staff = Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
    if prop.charId ~= character.id and not staff and not (prop.service and serviceOf(Config.Service.permission, src)) then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(prop.x, prop.y, prop.z)) > 10.0 then return Joqer.Notify(src, '~r~Trop loin...') end
    remove(prop.id)
end)

RegisterNetEvent('joqer:objets:stopZone', function(radius)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character then return end
    for id, zone in pairs(stops) do
        if zone.charId == character.id then
            stops[id] = nil
            TriggerClientEvent('joqer:objets:stopZoneRemoved', -1, id)
        end
    end
    radius = tonumber(radius)
    if not radius or radius <= 0 then return Joqer.Notify(src, '~o~Zone d\'arrêt retirée.') end
    if not serviceOf(Config.ZoneArret.permission, src) then return Joqer.Notify(src, '~r~Prenez votre service.') end
    local coords = GetEntityCoords(GetPlayerPed(src))
    nextId = nextId + 1
    stops[nextId] = { id = nextId, charId = character.id, x = coords.x, y = coords.y, z = coords.z, radius = math.min(radius, Config.ZoneArret.rayonMax), ends = os.time() + Config.ZoneArret.dureeMinutes * 60, bucket = GetPlayerRoutingBucket(src) }
    TriggerClientEvent('joqer:objets:stopZone', -1, stops[nextId])
    Joqer.Notify(src, '~g~Circulation arrêtée dans la zone.')
    Joqer.Log('objets', '%s : zone d\'arrêt de %d m', src, stops[nextId].radius)
end)

Joqer.RegisterCallback('joqer:objets:list', function()
    return { props = placed, stops = stops }
end)

CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()
        for id, prop in pairs(placed) do
            if prop.ends <= now then remove(id) end
        end
        for id, zone in pairs(stops) do
            if zone.ends <= now then
                stops[id] = nil
                TriggerClientEvent('joqer:objets:stopZoneRemoved', -1, id)
            end
        end
    end
end)
