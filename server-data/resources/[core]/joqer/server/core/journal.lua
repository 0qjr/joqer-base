local Config = JoqerConfig.Donnees
local DIR = ('@%s/journal/'):format(Config.Resource)
local FLUSH_MS = 2000
local LINE_MAX = 600
local DAY = 86400

local buffer = {}
local full = {}
local warned = false

local function clean(text)
    return (tostring(text):gsub('%^%d', ''):gsub('~[%w_]~', ''):gsub('[%c|]', ' '))
end

local function actorOf(src)
    if src == 0 then return 'console' end
    local player = Joqer.Players[src]
    local character = player and player.character
    if character then
        return ('%s %s (perso #%s, joueur %d)'):format(character.firstname or '?', character.lastname or '?', tostring(character.id), src)
    end
    return ('%s (joueur %d)'):format(player and player.name or GetPlayerName(tostring(src)) or '?', src)
end

local function flush()
    if #buffer == 0 then return end
    local lines = buffer
    buffer = {}
    local day = os.date('%Y-%m-%d')
    if full[day] then return end
    local file = io.open(DIR .. day .. '.log', 'a')
    if not file then
        if not warned then
            warned = true
            print(('^1Journal : écriture impossible dans %s. Vérifiez add_filesystem_permission dans server.cfg.^0'):format(Config.Resource))
        end
        return
    end
    file:write(table.concat(lines, '\n') .. '\n')
    if (file:seek('end') or 0) > Config.Journal.MaxMoParJour * 1024 * 1024 then
        full[day] = true
        file:write('--- Taille maximale atteinte, journal suspendu jusqu\'à demain ---\n')
        print('^3Journal : taille maximale du jour atteinte.^0')
    end
    file:close()
end

local function purge()
    local limit = os.date('%Y-%m-%d', os.time() - Config.Journal.JoursConserves * DAY)
    local directory = io.readdir(DIR)
    if not directory then return end
    for name in directory:lines() do
        local day = name:match('^(%d%d%d%d%-%d%d%-%d%d)%.log$')
        if day and day < limit then os.remove(DIR .. name) end
    end
end

function Joqer.Log(module, fmt, ...)
    local args = table.pack(...)
    local actor
    if type(args[1]) == 'number' and fmt:find('^%%[sd] : ') then
        actor = actorOf(args[1])
        fmt = fmt:gsub('^%%[sd] : ', '', 1)
        args = table.pack(table.unpack(args, 2, args.n))
    end
    local ok, message = pcall(string.format, fmt, table.unpack(args, 1, args.n))
    if not ok then message = fmt end
    local line = ('%s | %s | %s'):format(clean(module), clean(actor or '-'), clean(message))
    Joqer.Webhooks.FromLog(module, clean(actor or '-'), clean(message):sub(1, LINE_MAX))
    if Joqer.Pont then Joqer.Pont.Push(module, clean(actor or '-'), clean(message):sub(1, LINE_MAX)) end
    if #line > LINE_MAX then line = line:sub(1, LINE_MAX) .. '...' end
    buffer[#buffer + 1] = ('%s | %s'):format(os.date('%Y-%m-%d %H:%M:%S'), line)
    print(line)
end

CreateThread(function()
    local purgedOn
    while true do
        Wait(FLUSH_MS)
        flush()
        local day = os.date('%Y-%m-%d')
        if purgedOn ~= day then
            purgedOn = day
            purge()
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then flush() end
end)
