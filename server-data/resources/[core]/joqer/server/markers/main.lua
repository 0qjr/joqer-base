Joqer.Markers = {}

local REACH_MARGIN = 6.0
local REACH_HEIGHT = 30.0
local ZONE_HEIGHT = 1.5
local DEFAULT_RADIUS = 1.5

local markers = {}

local COLUMNS = {
    { 'polyzone', 'polyzone' },
    { 'polyzoneTarget', 'polyzone_target' },
    { 'allowedGroups', 'allowed_groups' },
    { 'actionDetails', 'action_details' },
    { 'displayedMarker', 'displayed_marker' }
}

local function decode(text)
    if type(text) ~= 'string' or text == '' then return nil end
    local ok, value = pcall(json.decode, text)
    return ok and value or nil
end

local function encode(value)
    return value ~= nil and json.encode(value) or ''
end

local function fromRow(row)
    local marker = { markerId = row.id, name = row.name, action = row.action, pushFor = row.push_for ~= '' and row.push_for or nil, position = decode(row.position) }
    for _, column in ipairs(COLUMNS) do
        marker[column[1]] = decode(row[column[2]])
    end
    return marker
end

local function toParams(marker)
    local params = { marker.name, marker.action, marker.pushFor or '', encode(marker.position) }
    for _, column in ipairs(COLUMNS) do
        params[#params + 1] = encode(marker[column[1]])
    end
    return params
end

local function broadcast(id)
    TriggerClientEvent('joqer:markers:update', -1, id, markers[id] or false)
end

local function save(id)
    local marker = markers[id]
    if not marker then return end
    local params = toParams(marker)
    params[#params + 1] = id
    MySQL.update('UPDATE `joqer_markers` SET `name` = ?, `action` = ?, `push_for` = ?, `position` = ?, `polyzone` = ?, `polyzone_target` = ?, `allowed_groups` = ?, `action_details` = ?, `displayed_marker` = ? WHERE `id` = ?', params)
end

local function placeOf(src)
    local ped = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    return { x = coords.x + 0.0, y = coords.y + 0.0, z = coords.z + 0.0, w = GetEntityHeading(ped) + 0.0, routing = GetPlayerRoutingBucket(src) }
end

local function inAllowedGroups(marker, charId)
    for _, group in pairs(Joqer.Groupes and Joqer.Groupes.All() or {}) do
        if group.members and group.members[charId] then
            local name, tag = tostring(group.name or ''):upper(), tostring(group.tag or ''):upper()
            for _, key in ipairs(marker.allowedGroups) do
                if key == name or key == tag then return true end
            end
        end
    end
    return false
end

local function isNear(src, marker)
    local position = marker.position
    if type(position) ~= 'table' then return false end
    if position.routing and position.routing ~= GetPlayerRoutingBucket(src) then return false end
    local zone = type(marker.polyzone) == 'table' and marker.polyzone or {}
    local reach = math.max(tonumber(zone.radiusX) or 0, tonumber(zone.radiusY) or 0, 3.0)
    if type(zone.coord) == 'table' then
        reach = reach + math.sqrt((zone.coord.x - position.x) ^ 2 + (zone.coord.y - position.y) ^ 2)
    end
    local here = GetEntityCoords(GetPlayerPed(src))
    local dx, dy = here.x - position.x, here.y - position.y
    return math.sqrt(dx * dx + dy * dy) <= reach + REACH_MARGIN and math.abs(here.z - position.z) <= REACH_HEIGHT
end

local ACTIONS = {
    emote = function(src, marker)
        local emote = type(marker.actionDetails) == 'table' and marker.actionDetails.emote
        if type(emote) ~= 'string' or not emote:match('^[%w_%-]+$') then
            Joqer.Notify(src, '~r~Aucune animation configurée ici.')
            return
        end
        TriggerClientEvent('joqer:markers:emote', src, emote)
    end
}

function Joqer.Markers.RegisterAction(name, fn)
    ACTIONS[name] = fn
end

function Joqer.Markers.HasAction(name)
    return ACTIONS[name] ~= nil
end

function Joqer.Markers.ActionNames()
    local names = {}
    for name in pairs(ACTIONS) do names[#names + 1] = name end
    table.sort(names)
    return names
end

Joqer.Markers.IsNear = isNear

function Joqer.Markers.IsAllowed(src, marker)
    if type(marker.allowedGroups) ~= 'table' or #marker.allowedGroups == 0 or Joqer.Admin.HasBypass(src) then return true end
    local character = Joqer.GetCharacter(src)
    return character ~= nil and inAllowedGroups(marker, character.id)
end

function Joqer.Markers.Get(id)
    return markers[tonumber(id) or -1]
end

function Joqer.Markers.All()
    return markers
end

local loaded = false

function Joqer.Markers.Loaded()
    return loaded
end

function Joqer.Markers.Create(src, name, action, details)
    return Joqer.Markers.CreateAt(placeOf(src), name, action, details)
end

function Joqer.Markers.CreateAt(position, name, action, details, groups)
    local marker = {
        name = name,
        action = action,
        position = position,
        polyzone = {
            type = 'CircleZone',
            coord = { x = position.x, y = position.y, z = position.z },
            radiusX = DEFAULT_RADIUS,
            minZ = position.z - ZONE_HEIGHT,
            maxZ = position.z + ZONE_HEIGHT
        },
        actionDetails = details,
        allowedGroups = groups,
        displayedMarker = { type = 23, red = 255, green = 255, blue = 255, alpha = 100, scaleX = 0.5, scaleY = 0.5, scaleZ = 0.5, globalSize = 0.5 }
    }
    local id = MySQL.insert.await('INSERT INTO `joqer_markers` (`name`, `action`, `push_for`, `position`, `polyzone`, `polyzone_target`, `allowed_groups`, `action_details`, `displayed_marker`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', toParams(marker))
    if not id then return nil end
    marker.markerId = id
    markers[id] = marker
    broadcast(id)
    return id
end

function Joqer.Markers.Update(id)
    save(id)
    broadcast(id)
end

function Joqer.Markers.Delete(id)
    if not markers[id] then return false end
    markers[id] = nil
    MySQL.update('DELETE FROM `joqer_markers` WHERE `id` = ?', { id })
    broadcast(id)
    return true
end

function Joqer.Markers.MoveTo(id, src)
    local marker = markers[id]
    if not marker or type(marker.position) ~= 'table' then return false end
    local place = placeOf(src)
    local dz = place.z - marker.position.z
    marker.position.x, marker.position.y, marker.position.z, marker.position.w = place.x, place.y, place.z, place.w
    local zone = marker.polyzone
    if type(zone) == 'table' then
        zone.coord = { x = place.x, y = place.y, z = place.z }
        if zone.minZ then zone.minZ = zone.minZ + dz end
        if zone.maxZ then zone.maxZ = zone.maxZ + dz end
    end
    Joqer.Markers.Update(id)
    return true
end

function Joqer.Markers.Duplicate(id, src)
    local original = markers[id]
    if not original then return nil end
    local copy = json.decode(json.encode(original))
    copy.markerId = nil
    copy.position.routing = GetPlayerRoutingBucket(src)
    local newId = MySQL.insert.await('INSERT INTO `joqer_markers` (`name`, `action`, `push_for`, `position`, `polyzone`, `polyzone_target`, `allowed_groups`, `action_details`, `displayed_marker`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', toParams(copy))
    if not newId then return nil end
    copy.markerId = newId
    markers[newId] = copy
    Joqer.Markers.MoveTo(newId, src)
    return newId
end

Joqer.RegisterCallback('joqer:markers:routing', function(src)
    return GetPlayerRoutingBucket(src)
end)

RegisterNetEvent('joqer:markers:interact', function(markerId)
    local src = source
    local player = Joqer.GetPlayer(src)
    local marker = markers[tonumber(markerId) or -1]
    if not player or not player.character or not marker or not isNear(src, marker) then return end
    if type(marker.allowedGroups) == 'table' and #marker.allowedGroups > 0 and not Joqer.Admin.HasBypass(src) and not inAllowedGroups(marker, player.character.id) then
        Joqer.Notify(src, ('~r~Réservé au groupe %s.'):format(table.concat(marker.allowedGroups, ', ')))
        return
    end
    local action = ACTIONS[marker.action]
    if action then
        action(src, marker)
    else
        Joqer.Notify(src, ('Marker %s sans action serveur'):format(tostring(marker.action)))
    end
end)

AddEventHandler('joqer:core:playerJoined', function(src)
    TriggerClientEvent('joqer:markers:setAll', src, markers)
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_markers` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `name` VARCHAR(64) NULL DEFAULT NULL,
        `action` VARCHAR(32) NULL DEFAULT NULL,
        `push_for` VARCHAR(64) NULL DEFAULT NULL,
        `position` LONGTEXT NOT NULL,
        `polyzone` LONGTEXT NULL DEFAULT NULL,
        `polyzone_target` LONGTEXT NULL DEFAULT NULL,
        `allowed_groups` LONGTEXT NULL DEFAULT NULL,
        `action_details` LONGTEXT NULL DEFAULT NULL,
        `displayed_marker` LONGTEXT NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_markers`') or {}) do
        local marker = fromRow(row)
        if type(marker.position) == 'table' then markers[marker.markerId] = marker end
    end
    loaded = true
    TriggerClientEvent('joqer:markers:setAll', -1, markers)
end)
