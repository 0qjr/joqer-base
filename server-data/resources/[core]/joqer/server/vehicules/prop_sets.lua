local NAME_MAX = 32
local MAX_PROPS = 20
local MAX_PER_OWNER = 20
local REACH = 10.0
local STATE_KEY = 'joqer:propSet'

local sets = {}

local function cleanName(value)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('%c', ''):sub(1, NAME_MAX)
    return value ~= '' and value or nil
end

local function cleanProp(prop)
    if type(prop) ~= 'table' or type(prop.model) ~= 'string' or #prop.model == 0 or #prop.model > 64 then return nil end
    local out = { model = prop.model, boneIndex = math.floor(tonumber(prop.boneIndex) or -1) }
    for _, key in ipairs({ 'xPos', 'yPos', 'zPos', 'xRot', 'yRot', 'zRot' }) do
        local value = tonumber(prop[key]) or 0.0
        if key:sub(2) == 'Pos' and math.abs(value) > 20.0 then return nil end
        out[key] = value + 0.0
    end
    return out
end

local function fromRow(row)
    return {
        id = row.id,
        name = row.name,
        modelName = row.model_name,
        validated = row.validated == 1 or row.validated == true,
        owner = row.owner,
        props = json.decode(row.props or '[]') or {}
    }
end

local function broadcast(id)
    TriggerClientEvent('joqer:vehicules:propSetUpdated', -1, id, sets[id])
end

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin')
end

local function vehicleNear(src, netId)
    netId = tonumber(netId)
    local vehicle = netId and NetworkGetEntityFromNetworkId(netId) or 0
    if vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return nil end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(vehicle)) > REACH then return nil end
    return vehicle
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_vehicle_prop_sets` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `name` VARCHAR(32) NOT NULL,
        `model_name` VARCHAR(32) NOT NULL,
        `validated` TINYINT(1) NOT NULL DEFAULT 0,
        `owner` VARCHAR(64) NOT NULL,
        `props` LONGTEXT NOT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `model_name` (`model_name`),
        KEY `owner` (`owner`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `name`, `model_name`, `validated`, `owner`, `props` FROM `joqer_vehicle_prop_sets`') or {}) do
        sets[row.id] = fromRow(row)
    end
end)

Joqer.RegisterCallback('joqer:vehicules:propSets', function()
    local list = {}
    for _, entry in pairs(sets) do list[#list + 1] = entry end
    return list
end)

RegisterNetEvent('joqer:vehicules:createPropSet', function(name, modelName, props)
    local src = source
    local player = Joqer.GetPlayer(src)
    name = cleanName(name)
    if not player or not player.character or not name or type(modelName) ~= 'string' or type(props) ~= 'table' then return end
    local list = {}
    for _, prop in pairs(props) do
        local cleaned = cleanProp(prop)
        if not cleaned then return end
        list[#list + 1] = cleaned
        if #list > MAX_PROPS then return end
    end
    if #list == 0 then return end
    local staff = isStaff(src)
    if not staff then
        local count = 0
        for _, entry in pairs(sets) do
            if entry.owner == player.license then count = count + 1 end
        end
        if count >= MAX_PER_OWNER then
            Joqer.Notify(src, '~r~Limite de propsets atteinte.')
            return
        end
    end
    modelName = modelName:lower():sub(1, NAME_MAX)
    local id = MySQL.insert.await('INSERT INTO `joqer_vehicle_prop_sets` (`name`, `model_name`, `validated`, `owner`, `props`) VALUES (?, ?, ?, ?, ?)',
        { name, modelName, staff and 1 or 0, player.license, json.encode(list) })
    if not id then return end
    sets[id] = { id = id, name = name, modelName = modelName, validated = staff, owner = player.license, props = list }
    broadcast(id)
    Joqer.Notify(src, staff and '~g~Propset créé.' or '~g~Propset envoyé en validation.')
end)

RegisterNetEvent('joqer:vehicules:validatePropSet', function(id, validated)
    local src = source
    local entry = sets[tonumber(id) or -1]
    if not entry or not isStaff(src) then return end
    entry.validated = validated == true
    MySQL.update.await('UPDATE `joqer_vehicle_prop_sets` SET `validated` = ? WHERE `id` = ?', { entry.validated and 1 or 0, entry.id })
    broadcast(entry.id)
end)

RegisterNetEvent('joqer:vehicules:renamePropSet', function(id, name)
    local src = source
    local entry = sets[tonumber(id) or -1]
    name = cleanName(name)
    if not entry or not name or not isStaff(src) then return end
    entry.name = name
    MySQL.update.await('UPDATE `joqer_vehicle_prop_sets` SET `name` = ? WHERE `id` = ?', { name, entry.id })
    broadcast(entry.id)
end)

RegisterNetEvent('joqer:vehicules:copyPropSet', function(id, modelName)
    local src = source
    local entry = sets[tonumber(id) or -1]
    local player = Joqer.GetPlayer(src)
    if not entry or not player or not isStaff(src) or type(modelName) ~= 'string' or modelName == '' then return end
    modelName = modelName:lower():sub(1, NAME_MAX)
    if modelName == entry.modelName then return end
    local copyId = MySQL.insert.await('INSERT INTO `joqer_vehicle_prop_sets` (`name`, `model_name`, `validated`, `owner`, `props`) VALUES (?, ?, ?, ?, ?)',
        { entry.name, modelName, entry.validated and 1 or 0, entry.owner, json.encode(entry.props) })
    if not copyId then return end
    sets[copyId] = { id = copyId, name = entry.name, modelName = modelName, validated = entry.validated, owner = entry.owner, props = entry.props }
    broadcast(copyId)
end)

RegisterNetEvent('joqer:vehicules:testPropSet', function(id)
    local src = source
    local entry = sets[tonumber(id) or -1]
    local vehicle = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if not entry or vehicle == 0 or not isStaff(src) then return end
    Entity(vehicle).state:set(STATE_KEY, entry.id, true)
end)

RegisterNetEvent('joqer:vehicules:deletePropSet', function(id)
    local src = source
    local entry = sets[tonumber(id) or -1]
    local player = Joqer.GetPlayer(src)
    if not entry or not player or (not isStaff(src) and entry.owner ~= player.license) then return end
    MySQL.update.await('DELETE FROM `joqer_vehicle_prop_sets` WHERE `id` = ?', { entry.id })
    sets[entry.id] = nil
    broadcast(entry.id)
end)

RegisterNetEvent('joqer:vehicules:applyPropSet', function(id, netId)
    local src = source
    local entry = sets[tonumber(id) or -1]
    local vehicle = vehicleNear(src, netId)
    if not entry or not vehicle or not Joqer.GetCharacter(src) then return end
    if not isStaff(src) then
        if not entry.validated then return end
        if GetEntityModel(vehicle) & 0xFFFFFFFF ~= joaat(entry.modelName) & 0xFFFFFFFF then return end
    end
    Entity(vehicle).state:set(STATE_KEY, entry.id, true)
end)

RegisterNetEvent('joqer:vehicules:clearPropSet', function(netId)
    local src = source
    local vehicle = vehicleNear(src, netId) or GetVehiclePedIsIn(GetPlayerPed(src), false)
    if not vehicle or vehicle == 0 or not Joqer.GetCharacter(src) then return end
    Entity(vehicle).state:set(STATE_KEY, nil, true)
end)
