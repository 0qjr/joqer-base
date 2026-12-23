Joqer.Vehicules = Joqer.Vehicules or {}
Joqer.Vehicules.Reglages = {}

local KEY = 'vehicules-reglages'
local FIELDS = {}
for _, field in ipairs(JoqerConfig.Vehicules.Conduite) do FIELDS[field.key] = field end

local models = {}
local names = {}

local function index()
    names = {}
    for model in pairs(models) do names[GetHashKey(model)] = model end
end

local function cleanModel(value)
    if type(value) ~= 'string' then return nil end
    value = value:lower():gsub('%s', '')
    return value:match('^[%w_%-]+$') and #value <= 40 and value or nil
end

function Joqer.Vehicules.Reglages.Of(hash)
    return names[hash] and models[names[hash]] or nil
end

local function set(model, key, value)
    local entry = models[model] or {}
    if FIELDS[key] then
        entry.conduite = entry.conduite or {}
        entry.conduite[key] = value and math.max(FIELDS[key].min, math.min(FIELDS[key].max, value)) or nil
        if not next(entry.conduite) then entry.conduite = nil end
    elseif key == 'vitesse' then
        entry.vitesse = value and value > 0 and math.min(value, 600) or nil
    elseif key == 'poids' then
        entry.poids = value and value > 0 and math.min(value, 5000) or nil
    elseif key == 'slots' then
        entry.slots = value and value >= 1 and math.floor(math.min(value, 60)) or nil
    else
        return false
    end
    models[model] = next(entry) and entry or nil
    index()
    Joqer.KV.Set(KEY, models)
    TriggerClientEvent('joqer:vehicules:reglages', -1, models)
    return true
end

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

Joqer.RegisterCallback('joqer:vehicules:reglages', function() return models end)

RegisterNetEvent('joqer:vehicules:setReglage', function(model, key, value)
    local src = source
    model = cleanModel(model)
    if not isStaff(src) or not model or type(key) ~= 'string' then return end
    value = tonumber(value)
    if value and (value ~= value or value == math.huge or value == -math.huge) then return end
    if set(model, key, value) then Joqer.Log('admin', '%s : véhicule %s, %s -> %s', src, model, key, value or 'valeur du jeu') end
end)

RegisterNetEvent('joqer:vehicules:resetReglages', function(model)
    local src = source
    model = cleanModel(model)
    if not isStaff(src) or not model or not models[model] then return end
    models[model] = nil
    index()
    Joqer.KV.Set(KEY, models)
    TriggerClientEvent('joqer:vehicules:reglages', -1, models)
    Joqer.Log('admin', '%s : véhicule %s remis aux valeurs du jeu', src, model)
end)

Joqer.OnDatabaseReady(function()
    models = Joqer.KV.Get(KEY, {})
    index()
end)
