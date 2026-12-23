local KEY = 'staff-rangs'
local RANKS = { helper = true, moderator = true, admin = true, owner = true }
local PROTECTED = { setpermission = 'owner', bypass = 'admin', giveitem = 'admin', giveitemoffline = 'admin', givemoney = 'admin', effect = 'admin', zone = 'admin', killall = 'admin', bringall = 'admin' }

local function publish()
    GlobalState.StaffRangs = Joqer.KV.Get(KEY, {})
end

local function allowedRank(command, rank)
    if not RANKS[rank] then return false end
    local floor = PROTECTED[command]
    return not floor or Joqer.GroupRank(rank) >= Joqer.GroupRank(floor)
end

Joqer.OnDatabaseReady(publish)

Joqer.RegisterCallback('joqer:admin:permissions', function(src)
    if not Joqer.HasGroup(src, 'owner') then return nil end
    local list = {}
    for name in pairs(Joqer.Admin.CommandList()) do
        list[#list + 1] = { nom = name, rang = Joqer.CommandGroup(name), minimum = PROTECTED[name] }
    end
    table.sort(list, function(a, b) return a.nom < b.nom end)
    return list
end)

Joqer.RegisterCallback('joqer:admin:setPermissionRank', function(src, command, rank)
    if not Joqer.HasGroup(src, 'owner') or type(command) ~= 'string' or not Joqer.Admin.CommandList()[command] or not allowedRank(command, rank) then return false end
    local saved = Joqer.KV.Get(KEY, {})
    saved[command] = rank ~= (JoqerConfig.Admin.Rangs[command] or 'admin') and rank or nil
    Joqer.KV.Set(KEY, saved)
    publish()
    Joqer.Log('admin', '%s : la commande %s demande maintenant le rang %s', src, command, rank)
    return true
end)
