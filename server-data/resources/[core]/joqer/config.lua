local RESOURCE = GetCurrentResourceName()
local SERVER = IsDuplicityVersion()

Joqer.Reglages = { Version = 0, Refus = {} }

local Reglages = Joqer.Reglages
local check

local function readJson(path)
    local content = LoadResourceFile(RESOURCE, path)
    if not content or content == '' then return nil end
    local ok, data = pcall(json.decode, content)
    if ok and type(data) == 'table' then return data end
    Reglages.Refus[#Reglages.Refus + 1] = ('%s : fichier illisible, valeurs par défaut gardées'):format(path)
    return nil
end

local function finite(value)
    if type(value) ~= 'number' or value ~= value or value == math.huge or value == -math.huge then return nil end
    return value
end

local function tooMany(def, count)
    return count > (def.max or 200) or count < (def.min or 0)
end

local function size(value)
    local count = 0
    for _ in pairs(value) do count = count + 1 end
    return count
end

local CHECKS = {}

function CHECKS.booleen(_, value)
    return type(value) == 'boolean', value
end

function CHECKS.nombre(def, value)
    if not finite(value) or value < def.min or value > def.max then return false end
    return true, value + 0.0
end

function CHECKS.entier(def, value)
    if not finite(value) or math.floor(value) ~= value or value < def.min or value > def.max then return false end
    return true, math.tointeger(value)
end

function CHECKS.texte(def, value)
    if type(value) ~= 'string' or value:find('[%z\1-\9\11-\31\127]') then return false end
    if not def.long and value:find('\n', 1, true) then return false end
    local length = utf8.len(value)
    if not length or length > def.max or length < (def.min or 0) then return false end
    return true, value
end

function CHECKS.choix(def, value)
    for _, option in ipairs(def.options) do
        if option.valeur == value then return true, value end
    end
    return false
end

function CHECKS.couleur(_, value)
    return type(value) == 'string' and value:match('^#%x%x%x%x%x%x$') ~= nil, value
end

function CHECKS.lien(def, value)
    if value == '' then return def.vide == true, value end
    if def.motif and not (type(value) == 'string' and value:match(def.motif)) then return false end
    return type(value) == 'string' and #value <= 400 and value:match('^https://[%w%.%-]+[%w%-%._~:/%?#@!%$&%(%)%*%+,;=%%]*$') ~= nil, value
end

function CHECKS.media(def, value)
    if type(value) == 'string' and value:match('^[%w_%-]+%.%l%l%l%l?$') then return true, value end
    return CHECKS.lien(def, value)
end

function CHECKS.touche(_, value)
    return type(value) == 'string' and (value == '' or value:match('^[A-Z0-9_]+$') ~= nil) and #value <= 16, value
end

function CHECKS.identifiant(def, value)
    return type(value) == 'string' and #value <= (def.max or 64) and value:match(def.motif or '^[%w_]+$') ~= nil, value
end

function CHECKS.objet(_, value)
    return type(value) == 'string' and JoqerConfig.Items[value] ~= nil, value
end

function CHECKS.position(def, value)
    if type(value) ~= 'table' then return false end
    local x, y, z, h = finite(value.x), finite(value.y), finite(value.z), finite(value.h or 0)
    if not x or not y or not z or not h or math.abs(x) > 10000 or math.abs(y) > 10000 or math.abs(z) > 3000 or math.abs(h) > 360 then return false end
    if def.forme == 'vector4' then return true, vector4(x + 0.0, y + 0.0, z + 0.0, h + 0.0) end
    if def.forme == 'vector3' then return true, vector3(x + 0.0, y + 0.0, z + 0.0) end
    return true, { x = x + 0.0, y = y + 0.0, z = z + 0.0 }
end

function CHECKS.fiche(def, value)
    if type(value) ~= 'table' then return false end
    local out = {}
    for _, field in ipairs(def.champs) do
        local given = value[field.cle]
        if given == nil then
            if not field.facultatif then return false end
        else
            local ok, clean = check(field, given)
            if not ok then return false end
            out[field.cle] = clean
        end
    end
    if def.ordre and out[def.ordre[1]] > out[def.ordre[2]] then return false end
    return true, out
end

function CHECKS.suite(def, value)
    if type(value) ~= 'table' or #value ~= #def.champs then return false end
    local out = {}
    for index, field in ipairs(def.champs) do
        local ok, clean = check(field, value[index])
        if not ok then return false end
        out[index] = clean
    end
    if def.ordre and out[1] > out[2] then return false end
    return true, out
end

function CHECKS.liste(def, value)
    if type(value) ~= 'table' or size(value) ~= #value or tooMany(def, #value) then return false end
    local out = {}
    for index, item in ipairs(value) do
        local ok, clean = check(def.de, item)
        if not ok then return false end
        if def.ensemble then out[clean] = true else out[index] = clean end
    end
    return true, out
end

function CHECKS.dictionnaire(def, value, current)
    if type(value) ~= 'table' or tooMany(def, size(value)) then return false end
    local out = {}
    if def.fixe or def.fusion then
        for key, item in pairs(current or {}) do out[key] = item end
    end
    for key, item in pairs(value) do
        local okKey, cleanKey = check(def.cles, key)
        local base = out[cleanKey]
        if not okKey or (def.fixe and base == nil) then return false end
        if def.fusion and base then
            if type(item) ~= 'table' or item[1] ~= nil then return false end
            local merged = {}
            for field, content in pairs(base) do merged[field] = content end
            for _, field in ipairs(def.valeurs.champs) do
                if item[field.cle] ~= nil then
                    local ok, clean = check(field, item[field.cle])
                    if not ok then return false end
                    merged[field.cle] = clean
                end
            end
            out[cleanKey] = merged
        else
            local ok, clean = check(def.valeurs, item)
            if not ok then return false end
            out[cleanKey] = clean
        end
    end
    return true, out
end

function check(def, value, current)
    local fn = CHECKS[def.type]
    if not fn or value == nil then return false end
    return fn(def, value, current)
end

Reglages.Check = check

function Reglages.Resolve(key)
    local holder, name = JoqerConfig, nil
    for part in key:gmatch('[^.]+') do
        if name ~= nil then holder = holder[name] end
        if type(holder) ~= 'table' then return nil end
        name = part
        if holder[name] == nil and holder[tonumber(part)] ~= nil then name = tonumber(part) end
    end
    return holder, name
end

function Reglages.Schema()
    local schema = readJson('schema.json')
    return schema and schema.reglages or {}
end

local function apply(values, schema, private)
    for key, value in pairs(values) do
        local def = schema[key]
        local holder, name = nil, nil
        if def and (def.prive == true) == private then holder, name = Reglages.Resolve(key) end
        if holder and name and holder[name] ~= nil then
            local fine, ok, clean = pcall(check, def, value, holder[name])
            if fine and ok then
                if type(clean) == 'number' and math.type(holder[name]) == 'integer' then clean = math.tointeger(clean) or clean end
                holder[name] = clean
            else
                Reglages.Refus[#Reglages.Refus + 1] = ('%s : valeur refusée, valeur par défaut gardée'):format(key)
            end
        else
            Reglages.Refus[#Reglages.Refus + 1] = ('%s : réglage inconnu, ignoré'):format(tostring(key):sub(1, 60))
        end
    end
end

local public = readJson('data/public.json')
local private = SERVER and readJson('data/prive.json') or nil

if SERVER then
    Reglages.Default = {}
    for _, def in ipairs(Reglages.Schema()) do
        local holder, name = Reglages.Resolve(def.cle)
        Reglages.Default[def.cle] = holder and holder[name]
    end
end

if public or private then
    local schema = {}
    for _, def in ipairs(Reglages.Schema()) do schema[def.cle] = def end
    if public and type(public.reglages) == 'table' then
        local items = public.reglages.Items
        if items ~= nil then apply({ Items = items }, schema, false) end
        public.reglages.Items = nil
        apply(public.reglages, schema, false)
        Reglages.Version = tonumber(public.version) or 0
    end
    if private and type(private.reglages) == 'table' then apply(private.reglages, schema, true) end
end

for _, fn in ipairs(JoqerConfig.Apres) do fn() end
