local Reglages = Joqer.Reglages

local function sortedKeys(value)
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b)
        local x, y = tonumber(a), tonumber(b)
        if x and y then return x < y end
        if x or y then return x ~= nil end
        return tostring(a) < tostring(b)
    end)
    return keys
end

local function encode(value)
    if type(value) == 'number' then return (('%.10g'):format(value)) end
    if type(value) ~= 'table' then return json.encode(value) end
    local parts = {}
    if #value > 0 or next(value) == nil then
        for index, item in ipairs(value) do parts[index] = encode(item) end
        return '[' .. table.concat(parts, ',') .. ']'
    end
    for _, key in ipairs(sortedKeys(value)) do parts[#parts + 1] = json.encode(tostring(key)) .. ':' .. encode(value[key]) end
    return '{' .. table.concat(parts, ',') .. '}'
end

local function export(def, value)
    if def.type == 'position' then
        local parts = { ('"x":%.10g,"y":%.10g,"z":%.10g'):format(value.x, value.y, value.z) }
        if def.forme == 'vector4' then parts[2] = ('"h":%.10g'):format(value.w) end
        return '{' .. table.concat(parts, ',') .. '}'
    end
    local parts = {}
    if def.type == 'fiche' then
        for _, field in ipairs(def.champs) do
            if value[field.cle] ~= nil then parts[#parts + 1] = json.encode(field.cle) .. ':' .. export(field, value[field.cle]) end
        end
        return '{' .. table.concat(parts, ',') .. '}'
    elseif def.type == 'suite' then
        for index, field in ipairs(def.champs) do parts[index] = export(field, value[index]) end
        return '[' .. table.concat(parts, ',') .. ']'
    elseif def.type == 'liste' then
        if def.ensemble then
            for _, key in ipairs(sortedKeys(value)) do parts[#parts + 1] = encode(key) end
        else
            for index, item in ipairs(value) do parts[index] = export(def.de, item) end
        end
        return '[' .. table.concat(parts, ',') .. ']'
    elseif def.type == 'dictionnaire' then
        for _, key in ipairs(sortedKeys(value)) do parts[#parts + 1] = json.encode(tostring(key)) .. ':' .. export(def.valeurs, value[key]) end
        return '{' .. table.concat(parts, ',') .. '}'
    end
    return encode(value)
end

function Reglages.Build()
    local source = json.decode(LoadResourceFile(GetCurrentResourceName(), 'schema.json'))
    local settings, problems = {}, {}
    for _, def in ipairs(source.reglages) do
        local value = Reglages.Default[def.cle]
        local previous = def.defaut
        def.defaut = nil
        local line = encode(def)
        if value == nil then
            problems[#problems + 1] = ('%s : absent de config/'):format(def.cle)
        else
            local ok, default = pcall(export, def, value)
            if not ok then
                problems[#problems + 1] = ('%s : le type ne correspond pas (%s)'):format(def.cle, tostring(default))
            else
                if previous == nil or export({ type = 'brut' }, previous) ~= encode(json.decode(default)) then
                    problems[#problems + 1] = ('%s : valeur par défaut à mettre à jour dans schema.json'):format(def.cle)
                end
                line = line:sub(1, -2) .. ',"defaut":' .. default .. '}'
            end
        end
        settings[#settings + 1] = line
    end
    local sections = {}
    for index, section in ipairs(source.sections) do sections[index] = encode(section) end
    return ('{"version":%d,\n"sections":[\n%s\n],\n"reglages":[\n%s\n]}\n'):format(source.version, table.concat(sections, ',\n'), table.concat(settings, ',\n')), problems
end

RegisterCommand('joqer:schema', function(src)
    if src ~= 0 then return end
    local content, problems = Reglages.Build()
    for _, problem in ipairs(problems) do print('[joqer:schema] ' .. problem) end
    local written = SaveResourceFile(JoqerConfig.Donnees.Resource, 'schema.json', content, #content)
    print(written and ('[joqer:schema] %d point(s), fichier écrit dans %s/schema.json'):format(#problems, JoqerConfig.Donnees.Resource) or '[joqer:schema] écriture impossible')
end, true)

CreateThread(function()
    for _, refused in ipairs(Reglages.Refus) do Joqer.Log('core', 'réglages : %s', refused) end
    if Reglages.Version > 0 then Joqer.Log('core', 'réglages du panel appliqués, version %d', Reglages.Version) end
end)
