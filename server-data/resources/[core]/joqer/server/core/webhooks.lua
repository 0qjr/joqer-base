Joqer.Webhooks = {}

local Config = JoqerConfig.Webhooks
local KEY = 'webhooks'
local LINES_MAX, TEXT_MAX, QUEUE_MAX = 15, 3800, 300

local categories = {}
local byModule = {}
for _, category in ipairs(Config.Categories) do
    categories[category.cle] = category
    for _, module in ipairs(category.modules) do byModule[module] = category.cle end
end

local queues = {}
local pausedUntil = {}

local function validUrl(url)
    if type(url) ~= 'string' or #url > 220 then return false end
    local host = url:match('^https://([%w%.]+)/api/webhooks/%d+/[%w_%-]+$')
    return host == 'discord.com' or host == 'discordapp.com' or host == 'ptb.discord.com' or host == 'canary.discord.com'
end

local function urls()
    return Joqer.KV.Get(KEY, {})
end

local function urlOf(key)
    local url = urls()[key] or Config.Adresses[key]
    return validUrl(url) and url or nil
end

local function known(key)
    return categories[key] ~= nil or key:match('^groupe%-%d+$') ~= nil
end

function Joqer.Webhooks.Has(key)
    return urlOf(key) ~= nil
end

function Joqer.Webhooks.Set(key, url)
    if not known(key) or (url ~= nil and not validUrl(url)) then return false end
    local saved = urls()
    saved[key] = url
    Joqer.KV.Set(KEY, saved)
    if not url then queues[key] = nil end
    return true
end

function Joqer.Webhooks.Push(key, text)
    if not Joqer.Webhooks.Has(key) then return end
    local queue = queues[key] or {}
    queues[key] = queue
    if #queue < QUEUE_MAX then queue[#queue + 1] = text end
end

function Joqer.Webhooks.FromLog(module, actor, message)
    local key = byModule[module] or byModule['*']
    if key then Joqer.Webhooks.Push(key, ('`%s` **%s** : %s'):format(os.date('%H:%M:%S'), actor, message)) end
end

local function send(key)
    local queue, url = queues[key], urlOf(key)
    if not queue or #queue == 0 or not url or os.time() < (pausedUntil[key] or 0) then return end
    local lines, size = {}, 0
    while #queue > 0 and #lines < LINES_MAX and size + #queue[1] < TEXT_MAX do
        local line = table.remove(queue, 1):gsub('@', '@\u{200B}')
        lines[#lines + 1] = line
        size = size + #line + 1
    end
    if #lines == 0 then
        table.remove(queue, 1)
        return
    end
    local category = categories[key]
    PerformHttpRequest(url, function(status, _, headers)
        if status == 429 then
            pausedUntil[key] = os.time() + math.ceil(tonumber(headers and (headers['Retry-After'] or headers['retry-after'])) or 30)
            for index = #lines, 1, -1 do table.insert(queue, 1, lines[index]) end
        elseif status == 401 or status == 404 then
            pausedUntil[key] = os.time() + 600
            print(('^3Webhook %s refusé par Discord (%d) : vérifiez son adresse.^0'):format(key, status))
        end
    end, 'POST', json.encode({
        username = JoqerConfig.ServerName,
        allowed_mentions = { parse = {} },
        embeds = { { title = category and category.nom or 'Groupe', description = table.concat(lines, '\n'), color = category and category.couleur or 0xFF2E7E } }
    }), { ['Content-Type'] = 'application/json' })
end

CreateThread(function()
    while true do
        Wait(Config.IntervalleSecondes * 1000)
        for key in pairs(queues) do send(key) end
    end
end)

local function mayEdit(src, key)
    if not Joqer.HasGroup(src, 'admin') then return false end
    return key ~= 'staff' or Joqer.HasGroup(src, 'owner')
end

Joqer.RegisterCallback('joqer:webhooks:list', function(src)
    if not Joqer.HasGroup(src, 'admin') then return nil end
    local list = {}
    for _, category in ipairs(Config.Categories) do list[#list + 1] = { cle = category.cle, nom = category.nom, actif = Joqer.Webhooks.Has(category.cle) } end
    return list
end)

Joqer.RegisterCallback('joqer:webhooks:has', function(src, key)
    return Joqer.HasGroup(src, 'admin') and type(key) == 'string' and Joqer.Webhooks.Has(key)
end)

Joqer.RegisterCallback('joqer:webhooks:set', function(src, key, url)
    if type(key) ~= 'string' or not known(key) or not mayEdit(src, key) then return false end
    if url == '' then url = nil end
    if not Joqer.Webhooks.Set(key, url) then return false end
    Joqer.Log('admin', '%s : webhook %s %s', src, key, url and 'enregistré' or 'retiré')
    return true
end)

Joqer.RegisterCallback('joqer:webhooks:test', function(src, key)
    if type(key) ~= 'string' or not mayEdit(src, key) or not Joqer.Webhooks.Has(key) then return false end
    Joqer.Webhooks.Push(key, 'Message de test envoyé depuis le menu staff.')
    return true
end)
