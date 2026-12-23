local Config = JoqerConfig.Coffres

local function isFood(_, def)
    return def.hunger ~= nil or def.thirst ~= nil
end

local function isClothes(_, def)
    return def.clothes == true
end

local function checkOf(marker)
    return function(src) return Joqer.Markers.Get(marker.markerId) ~= nil and Joqer.Markers.IsNear(src, marker) end
end

local function sizeOf(marker, default)
    local details = type(marker.actionDetails) == 'table' and marker.actionDetails or {}
    return math.tointeger(tonumber(details.slots)) or default.slots, tonumber(details.poids) or default.poids
end

local function open(src, marker, key, label, default, extra)
    local slots, poids = sizeOf(marker, default)
    local options = { kind = 'marker', label = label, slots = slots, poids = poids, check = checkOf(marker) }
    for name, value in pairs(extra or {}) do options[name] = value end
    Joqer.Coffres.Open(src, key, options)
end

local function managesLockers(src, marker)
    if Joqer.Admin.HasBypass(src) then return true end
    local character = Joqer.GetCharacter(src)
    if not character or type(marker.allowedGroups) ~= 'table' then return false end
    for id, group in pairs(Joqer.Groupes.All()) do
        local name, tag = tostring(group.name or ''):upper(), tostring(group.tag or ''):upper()
        for _, key in ipairs(marker.allowedGroups) do
            if (key == name or key == tag) and Joqer.Jobs.HasPermission(id, character.id, 'chest.manage') then return true end
        end
    end
    return false
end
Joqer.Coffres.ManagesLockers = managesLockers

local function lockerKey(marker, charId)
    return ('marker-%d-%d'):format(marker.markerId, charId)
end

CreateThread(function()
    local register = Joqer.Markers.RegisterAction
    for _, kind in ipairs({ 'chest', 'fastchest' }) do
        register(kind, function(src, marker) open(src, marker, 'marker-' .. marker.markerId, marker.name or 'Coffre', Config.Marqueur) end)
    end
    register('foodchest', function(src, marker)
        open(src, marker, 'marker-' .. marker.markerId, marker.name or 'Frigo', Config.Nourriture, { filter = isFood })
    end)
    register('clotheschest', function(src, marker)
        open(src, marker, 'marker-' .. marker.markerId, marker.name or 'Penderie', Config.Vetements, { filter = isClothes })
    end)
    register('trash', function(src, marker)
        local key = 'marker-' .. marker.markerId
        open(src, marker, key, marker.name or 'Poubelle', Config.Poubelle, { persistent = false, onClose = function()
            local stash = Joqer.Coffres.Loaded()[key]
            if stash and not next(stash.viewers) then Joqer.Coffres.Empty(key) end
        end })
    end)
    register('personal_chest', function(src, marker)
        open(src, marker, lockerKey(marker, Joqer.GetCharacter(src).id), marker.name or 'Casier personnel', Config.Personnel)
    end)
    register('multi_chest', function(src, marker)
        local charId = Joqer.GetCharacter(src).id
        if not managesLockers(src, marker) then
            return open(src, marker, lockerKey(marker, charId), marker.name or 'Casier', Config.Personnel)
        end
        local rows = MySQL.query.await('SELECT `owner` FROM `joqer_stashes` WHERE `owner` LIKE ?', { ('marker-%d-%%'):format(marker.markerId) }) or {}
        local lockers = { { charId = charId, name = 'Mon casier' } }
        for _, row in ipairs(rows) do
            local id = tonumber(row.owner:match('%-(%d+)$'))
            if id and id ~= charId then lockers[#lockers + 1] = { charId = id, name = Joqer.Jobs.CharacterName(id) or ('#%d'):format(id) } end
        end
        TriggerClientEvent('joqer:coffres:lockers', src, marker.markerId, marker.name or 'Casiers', lockers)
    end)
    register('group_chest', function(src, marker)
        local details = type(marker.actionDetails) == 'table' and marker.actionDetails or {}
        local group = Joqer.Groupes.Get(details.groupId)
        if not group then return Joqer.Notify(src, '~r~Ce groupe n\'existe plus.') end
        local charId = Joqer.GetCharacter(src).id
        if not Joqer.Admin.HasBypass(src) and not Joqer.Jobs.HasPermission(group.id, charId, 'chest.access') then
            return Joqer.Notify(src, ('~r~Votre grade ne permet pas d\'ouvrir le coffre de %s.'):format(group.name))
        end
        open(src, marker, 'group-' .. group.id, 'Coffre ' .. group.name, Config.Groupe, { kind = 'group' })
    end)
end)

RegisterNetEvent('joqer:coffres:locker', function(markerId, charId)
    local src = source
    local marker = Joqer.Markers.Get(markerId)
    charId = math.tointeger(tonumber(charId))
    local character = Joqer.GetCharacter(src)
    if not marker or marker.action ~= 'multi_chest' or not charId or not character then return end
    if not Joqer.Markers.IsNear(src, marker) or not Joqer.Markers.IsAllowed(src, marker) then return end
    if charId ~= character.id and not managesLockers(src, marker) then return end
    open(src, marker, lockerKey(marker, charId), charId == character.id and 'Mon casier' or 'Casier de ' .. (Joqer.Jobs.CharacterName(charId) or '?'), Config.Personnel)
end)

local CHESTS = { chest = true, fastchest = true, foodchest = true, clotheschest = true, trash = true, personal_chest = true, multi_chest = true }

function Joqer.Coffres.IsChest(action)
    return CHESTS[action] == true
end

function Joqer.Coffres.DeleteMarker(markerId)
    local key = 'marker-' .. markerId
    Joqer.Coffres.Delete(key)
    for _, row in ipairs(MySQL.query.await('SELECT `owner` FROM `joqer_stashes` WHERE `owner` LIKE ?', { key .. '-%' }) or {}) do Joqer.Coffres.Delete(row.owner) end
end
