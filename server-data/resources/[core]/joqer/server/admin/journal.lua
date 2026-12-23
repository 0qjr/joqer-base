local Config = JoqerConfig.Donnees
local DIR = ('@%s/journal/'):format(Config.Resource)
local PAGE, KEEP = 40, 400
local HIDDEN_FROM_MODERATORS = { admin = true, banque = true, economie = true }

local lastRead = {}

local function mayRead(src)
    return Joqer.HasGroup(src, 'moderator') and Joqer.Admin.IsStaffMode(src)
end

Joqer.RegisterCallback('joqer:admin:logDays', function(src)
    if not mayRead(src) then return nil end
    local days = {}
    for offset = 0, math.min(13, Config.Journal.JoursConserves - 1) do
        local day = os.date('%Y-%m-%d', os.time() - offset * 86400)
        local file = io.open(DIR .. day .. '.log', 'r')
        if file then
            local size = file:seek('end') or 0
            file:close()
            days[#days + 1] = { jour = day, ko = math.ceil(size / 1024) }
        end
    end
    return days
end)

Joqer.RegisterCallback('joqer:admin:logs', function(src, day, filter, module, page)
    if not mayRead(src) or type(day) ~= 'string' or not day:match('^%d%d%d%d%-%d%d%-%d%d$') then return nil end
    local now = GetGameTimer()
    if lastRead[src] and now - lastRead[src] < 700 then return nil end
    lastRead[src] = now
    local file = io.open(DIR .. day .. '.log', 'r')
    if not file then return { lignes = {}, total = 0, modules = {} } end
    filter = type(filter) == 'string' and filter ~= '' and filter:sub(1, 60):lower() or nil
    module = type(module) == 'string' and module ~= '' and module or nil
    page = math.max(1, math.tointeger(tonumber(page)) or 1)
    local full = Joqer.HasGroup(src, 'admin')
    local kept, total, modules = {}, 0, {}
    for line in file:lines() do
        local hour, from, actor, text = line:match('^%S+ (%S+) | (.-) | (.-) | (.*)$')
        if hour and (full or not HIDDEN_FROM_MODERATORS[from]) then
            modules[from] = true
            if (not module or from == module) and (not filter or line:lower():find(filter, 1, true)) then
                total = total + 1
                kept[(total - 1) % KEEP + 1] = { heure = hour, module = from, auteur = actor, texte = text }
            end
        end
    end
    file:close()
    local lines, available = {}, math.min(total, KEEP)
    for offset = (page - 1) * PAGE, math.min(available, page * PAGE) - 1 do
        lines[#lines + 1] = kept[(total - offset - 1) % KEEP + 1]
    end
    local names = {}
    for name in pairs(modules) do names[#names + 1] = name end
    table.sort(names)
    return { lignes = lines, total = total, pages = math.max(1, math.ceil(available / PAGE)), modules = names }
end)

AddEventHandler('joqer:core:playerDropped', function(src) lastRead[src] = nil end)
