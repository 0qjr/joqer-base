local NAME_MAX = 64
local EMOTE_MAX = 32
local GROUPS_MAX = 128
local ZONE_MAX_RADIUS = 100.0
local ZONE_TYPES = { CircleZone = true, BoxZone = true }
local ZONE_KEYS = { polyzone = true, polyzoneTarget = true }

local function staff(src)
    return Joqer.HasGroup(src, 'admin')
end

local function editable(src, markerId)
    if not staff(src) then return nil end
    local marker = Joqer.Markers.Get(markerId)
    if not marker then
        Joqer.Notify(src, ('Marker %s inconnu du serveur'):format(tostring(markerId)))
        return nil
    end
    return marker.markerId, marker
end

local function clean(text, max)
    if type(text) ~= 'string' then return nil end
    text = text:gsub('%c', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if text == '' then return nil end
    return text:sub(1, max)
end

local function clamp(value, low, high, default)
    value = tonumber(value)
    if not value or value ~= value then return default end
    return math.max(low, math.min(high, value))
end

local function point(value)
    if type(value) ~= 'table' and type(value) ~= 'vector3' then return nil end
    local x, y, z = tonumber(value.x), tonumber(value.y), tonumber(value.z)
    if not x or not y or not z then return nil end
    return { x = x + 0.0, y = y + 0.0, z = z + 0.0 }
end

local function zoneOf(raw)
    if type(raw) ~= 'table' or not ZONE_TYPES[raw.type] then return nil end
    return {
        type = raw.type,
        coord = point(raw.coord),
        radiusX = clamp(raw.radiusX, 0.0, ZONE_MAX_RADIUS, 1.0) + 0.0,
        radiusY = raw.type == 'BoxZone' and clamp(raw.radiusY, 0.0, ZONE_MAX_RADIUS, 1.0) + 0.0 or nil,
        heading = raw.type == 'BoxZone' and clamp(raw.heading, 0.0, 360.0, 0.0) + 0.0 or nil,
        minZ = tonumber(raw.minZ),
        maxZ = tonumber(raw.maxZ)
    }
end

local function displayOf(raw)
    return {
        type = math.floor(clamp(raw.type, -1, 43, -1)),
        red = math.floor(clamp(raw.red, 0, 255, 127)),
        green = math.floor(clamp(raw.green, 0, 255, 127)),
        blue = math.floor(clamp(raw.blue, 0, 255, 127)),
        alpha = math.floor(clamp(raw.alpha, 0, 255, 127)),
        scaleX = clamp(raw.scaleX, 0.1, 2.5, 1.0) + 0.0,
        scaleY = clamp(raw.scaleY, 0.1, 2.5, 1.0) + 0.0,
        scaleZ = clamp(raw.scaleZ, 0.1, 2.5, 1.0) + 0.0,
        globalSize = clamp(raw.globalSize, 0.1, 2.5, 1.0) + 0.0,
        faceCamera = raw.faceCamera == true or nil,
        bobUpAndDown = raw.bobUpAndDown == true or nil
    }
end

local function groupExists(key)
    for _, group in pairs(Joqer.Groupes and Joqer.Groupes.All() or {}) do
        if tostring(group.name or ''):upper() == key or tostring(group.tag or ''):upper() == key then return true end
    end
    return false
end

RegisterNetEvent('joqer:markers:create', function(name)
    local src = source
    if not staff(src) then return end
    name = clean(name, NAME_MAX)
    if not name then return end
    local id = Joqer.Markers.Create(src, name, 'marker')
    if id then Joqer.Log('markers', '%s : marqueur #%d \'%s\' créé', src, id, name) end
end)

RegisterNetEvent('joqer:markers:createEmote', function(emote)
    local src = source
    if not staff(src) then return end
    emote = clean(emote, EMOTE_MAX)
    if not emote or not emote:match('^[%w_%-]+$') then return end
    local name = 'Animation ' .. emote
    local id = Joqer.Markers.Create(src, name, 'emote', { emote = emote })
    if not id then return end
    Joqer.Log('markers', '%s : marqueur emote #%d créé', src, id)
    Joqer.Notify(src, ('~g~%s créé : marqueur #%d.'):format(name, id))
end)

local QUICK_KINDS = {
    chest = true, fastchest = true, personal_chest = true, multi_chest = true, foodchest = true, clotheschest = true,
    set_clothes = true, buy_clothes = true, buy_accessories = true, hairdresser = true, tattoos = true,
    garage = true, repair_vehicle = true, customize_vehicle = true, bank = true, atm = true, trash = true
}

RegisterNetEvent('joqer:markers:quick', function(form)
    local src = source
    if not staff(src) or type(form) ~= 'table' or not QUICK_KINDS[form.kind] or not Joqer.Markers.HasAction(form.kind) then return end
    local name = clean(form.name, NAME_MAX) or form.kind
    local radius = clamp(form.radius, 0.5, 10.0, 1.5) + 0.0
    local groups = {}
    for part in tostring(form.groups or ''):sub(1, GROUPS_MAX):gmatch('[^,]+') do
        local key = part:gsub('^%s+', ''):gsub('%s+$', ''):upper()
        if key ~= '' then
            if not groupExists(key) then
                Joqer.Notify(src, ('~r~Groupe introuvable : %s (nom ou tag exact).'):format(key), nil, 6000)
                return
            end
            groups[#groups + 1] = key
        end
    end
    local details = {}
    if form.kind == 'garage' and (form.vehicleClass == 'air' or form.vehicleClass == 'ground' or form.vehicleClass == 'boat') then
        details.vehicleClass = form.vehicleClass
    end
    local id = Joqer.Markers.Create(src, name, form.kind, details)
    if not id then return end
    local marker = Joqer.Markers.Get(id)
    marker.polyzone.radiusX = radius
    marker.allowedGroups = #groups > 0 and groups or nil
    Joqer.Markers.Update(id)
    Joqer.Notify(src, ('~g~Marker #%d \'%s\' créé%s.'):format(id, name, #groups > 0 and (' (réservé a ' .. table.concat(groups, ', ') .. ')') or ''), nil, 6000)
    Joqer.Log('markers', '%s : marker rapide #%d %s \'%s\'', src, id, form.kind, name)
end)

RegisterNetEvent('joqer:markers:rename', function(markerId, name)
    local src = source
    local id, marker = editable(src, markerId)
    name = clean(name, NAME_MAX)
    if not id or not name then return end
    marker.name = name
    Joqer.Markers.Update(id)
end)

RegisterNetEvent('joqer:markers:setGroups', function(markerId, text)
    local src = source
    local id, marker = editable(src, markerId)
    if not id or type(text) ~= 'string' or #text > GROUPS_MAX then return end
    local groups, unknown = {}, {}
    for part in text:gmatch('[^,]+') do
        local key = part:gsub('^%s+', ''):gsub('%s+$', ''):upper()
        if key ~= '' then
            if groupExists(key) then
                groups[#groups + 1] = key
            else
                unknown[#unknown + 1] = key
            end
        end
    end
    if #unknown > 0 then
        Joqer.Notify(src, ('Groupe introuvable : %s (nom ou tag exact)'):format(table.concat(unknown, ', ')))
        return
    end
    marker.allowedGroups = #groups > 0 and groups or nil
    Joqer.Markers.Update(id)
    Joqer.Notify(src, #groups > 0 and ('Marker réservé a : %s'):format(table.concat(groups, ', ')) or 'Marker accessible a tous')
end)

RegisterNetEvent('joqer:markers:setRouting', function(markerId, routing)
    local src = source
    local id, marker = editable(src, markerId)
    if not id then return end
    marker.position.routing = tonumber(routing) and math.floor(tonumber(routing)) or nil
    Joqer.Markers.Update(id)
end)

RegisterNetEvent('joqer:markers:setDisplay', function(markerId, raw)
    local src = source
    local id, marker = editable(src, markerId)
    if not id or type(raw) ~= 'table' then return end
    marker.displayedMarker = displayOf(raw)
    Joqer.Markers.Update(id)
end)

RegisterNetEvent('joqer:markers:setZone', function(markerId, key, raw)
    local src = source
    local id, marker = editable(src, markerId)
    if not id or not ZONE_KEYS[key] then return end
    marker[key] = zoneOf(raw)
    Joqer.Markers.Update(id)
end)

RegisterNetEvent('joqer:markers:teleport', function(markerId)
    local src = source
    local id, marker = editable(src, markerId)
    if not id then return end
    Joqer.Admin.Teleport(src, marker.position.x, marker.position.y, marker.position.z)
    Joqer.Log('markers', '%s : téléporté au marqueur %d', src, id)
end)

RegisterNetEvent('joqer:markers:moveHere', function(markerId)
    local src = source
    local id = editable(src, markerId)
    if not id then return end
    Joqer.Markers.MoveTo(id, src)
    Joqer.Log('markers', '%s : marqueur %d déplacé', src, id)
end)

RegisterNetEvent('joqer:markers:duplicate', function(markerId)
    local src = source
    local id = editable(src, markerId)
    if not id then return end
    local copy = Joqer.Markers.Duplicate(id, src)
    if copy then Joqer.Log('markers', '%s : marqueur %d dupliqué en #%d', src, id, copy) end
end)

RegisterNetEvent('joqer:markers:delete', function(markerId)
    local src = source
    local id = editable(src, markerId)
    if not id then return end
    Joqer.Markers.Delete(id)
    Joqer.Log('markers', '%s : marqueur %d supprimé', src, id)
end)

local function actionCounts()
    local counts = {}
    for _, marker in pairs(Joqer.Markers.All()) do
        if marker.action then counts[marker.action] = (counts[marker.action] or 0) + 1 end
    end
    return counts
end

Joqer.RegisterCallback('joqer:markers:actions', function(src)
    if not staff(src) then return nil end
    local counts, list, seen = actionCounts(), {}, {}
    for _, name in ipairs(Joqer.Markers.ActionNames()) do
        seen[name] = true
        list[#list + 1] = { nom = name, total = counts[name] or 0 }
    end
    for name, total in pairs(counts) do
        if not seen[name] then list[#list + 1] = { nom = name, total = total } end
    end
    table.sort(list, function(a, b) return a.nom < b.nom end)
    return list
end)

RegisterNetEvent('joqer:markers:setAction', function(markerId, action)
    local src = source
    local id, marker = editable(src, markerId)
    if not id or type(action) ~= 'string' or not Joqer.Markers.HasAction(action) or marker.action == action then return end
    marker.action = action
    Joqer.Markers.Update(id)
    Joqer.Notify(src, ('~g~Marker #%d : action « %s ».'):format(id, action))
    Joqer.Log('markers', '%s : marqueur #%d, action %s', src, id, action)
end)

local DETAILS_MAX, DETAIL_TEXT = 20, 200

RegisterNetEvent('joqer:markers:setDetail', function(markerId, key, value)
    local src = source
    local id, marker = editable(src, markerId)
    if not id or type(key) ~= 'string' or not key:match('^[%a_][%w_]*$') or #key > 32 or key == 'ped' then return end
    local details = type(marker.actionDetails) == 'table' and marker.actionDetails or {}
    if type(details[key]) == 'table' then return Joqer.Notify(src, '~r~Ce réglage se modifie depuis sa propre page.') end
    if type(value) == 'string' then
        value = value:sub(1, DETAIL_TEXT)
        if value == '' then value = nil elseif value == 'true' then value = true elseif value == 'false' then value = false else value = tonumber(value) or value end
    elseif type(value) ~= 'number' and type(value) ~= 'boolean' then
        value = nil
    end
    local count = 0
    for _ in pairs(details) do count = count + 1 end
    if value ~= nil and details[key] == nil and count >= DETAILS_MAX then return end
    details[key] = value
    marker.actionDetails = next(details) and details or nil
    Joqer.Markers.Update(id)
    Joqer.Log('markers', '%s : marqueur #%d, réglage %s = %s', src, id, key, tostring(value))
end)

RegisterNetEvent('joqer:markers:setPed', function(markerId, model, scenario)
    local src = source
    local id, marker = editable(src, markerId)
    if not id then return end
    local details = type(marker.actionDetails) == 'table' and marker.actionDetails or {}
    if model == nil or model == '' then
        details.ped = nil
    else
        if type(model) ~= 'string' or not model:match('^[%w_]+$') or #model > 40 then return end
        local ped = GetPlayerPed(src)
        local at = GetEntityCoords(ped)
        details.ped = { modele = model, x = at.x, y = at.y, z = at.z, h = GetEntityHeading(ped), scenario = type(scenario) == 'string' and scenario:match('^[%w_]+$') or nil }
    end
    marker.actionDetails = next(details) and details or nil
    Joqer.Markers.Update(id)
    Joqer.Log('markers', '%s : marqueur #%d, personnage %s', src, id, tostring(model))
end)

RegisterNetEvent('joqer:markers:deleteAll', function(markerId)
    local src = source
    local id, marker = editable(src, markerId)
    if not id then return end
    if Joqer.Coffres.IsChest(marker.action) then Joqer.Coffres.DeleteMarker(id) end
    Joqer.Markers.Delete(id)
    Joqer.Log('markers', '%s : marqueur %d supprimé avec son contenu', src, id)
end)
