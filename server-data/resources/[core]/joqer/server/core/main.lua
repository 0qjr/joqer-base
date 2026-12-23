Joqer.Players = {}

local PERMANENT_BAN = '9999-12-31 23:59:59'
local CALLBACK_TIMEOUT_MS = 10000

local CORE_RESOURCES = { joqer = true, Joqer_bridge = true }

local owners = {}
for license in GetConvar('joqer_owners', ''):gmatch('[^;,%s]+') do
    owners[license] = true
end
for _, license in ipairs(JoqerConfig.Owners) do
    owners[license] = true
end

local function licenseOf(src)
    return GetPlayerIdentifierByType(tostring(src), 'license')
end

local function waitDatabase()
    while not Joqer.IsDatabaseReady() do
        Wait(100)
    end
end

function Joqer.GetPlayer(src)
    return Joqer.Players[src]
end

function Joqer.GetPlayers()
    return Joqer.Players
end

function Joqer.GetPlayerByCharId(charId)
    for _, player in pairs(Joqer.Players) do
        if player.character and player.character.id == charId then return player end
    end
    return nil
end

function Joqer.HasGroup(src, group)
    if src == 0 then return true end
    local player = Joqer.Players[src]
    if not player then return false end
    return Joqer.GroupRank(player.group) >= Joqer.GroupRank(group)
end

function Joqer.SetGroup(src, group)
    local player = Joqer.Players[src]
    if not player or not Joqer.Groups[group] then return false end
    player.group = group
    MySQL.update.await('UPDATE `joqer_users` SET `grp` = ? WHERE `license` = ?', { group, player.license })
    TriggerEvent('joqer:core:groupChanged', src, group)
    TriggerClientEvent('joqer:core:groupChanged', src, group)
    return true
end

function Joqer.Notify(src, message, kind, duration, title)
    TriggerClientEvent('joqer:core:notify', src, message, kind, duration, title)
end

function Joqer.Kick(src, reason)
    DropPlayer(tostring(src), reason or 'Expulsé du serveur.')
end

function Joqer.Ban(target, seconds, reason)
    local license = target
    if type(target) == 'number' then
        local player = Joqer.Players[target]
        license = player and player.license or licenseOf(target)
    end
    if type(license) ~= 'string' then return false end
    reason = reason or 'Aucune raison'
    local affected
    if seconds and seconds > 0 then
        affected = MySQL.update.await('UPDATE `joqer_users` SET `ban_until` = DATE_ADD(NOW(), INTERVAL ? SECOND), `ban_reason` = ? WHERE `license` = ?', { seconds, reason, license })
    else
        affected = MySQL.update.await('UPDATE `joqer_users` SET `ban_until` = ?, `ban_reason` = ? WHERE `license` = ?', { PERMANENT_BAN, reason, license })
    end
    for src, player in pairs(Joqer.Players) do
        if player.license == license then
            Joqer.Kick(src, ('Banni : %s'):format(reason))
        end
    end
    return (affected or 0) > 0
end

function Joqer.Unban(license)
    local affected = MySQL.update.await('UPDATE `joqer_users` SET `ban_until` = NULL, `ban_reason` = NULL WHERE `license` = ?', { license })
    return (affected or 0) > 0
end

function Joqer.IsOwnerLicense(license)
    return owners[license] == true
end

SetConvar('sv_hostname', JoqerConfig.Identite.Nom)

AddEventHandler('playerConnecting', function(name, _, deferrals)
    local src = source
    deferrals.defer()
    Wait(0)
    deferrals.update('Vérification de votre compte...')
    local license = licenseOf(src)
    if not license then
        deferrals.done('Licence Rockstar introuvable : relancez FiveM.')
        return
    end
    waitDatabase()
    local row = MySQL.single.await('SELECT `ban_reason`, DATE_FORMAT(`ban_until`, "%d/%m/%Y %H:%i") AS `ban_end`, `ban_until` = ? AS `permanent` FROM `joqer_users` WHERE `license` = ? AND `ban_until` > NOW()', { PERMANENT_BAN, license })
    if row then
        if row.permanent == 1 or row.permanent == true then
            deferrals.done(('Vous êtes banni définitivement : %s'):format(row.ban_reason or ''))
        else
            deferrals.done(('Vous êtes banni jusqu\'au %s : %s'):format(row.ban_end, row.ban_reason or ''))
        end
        return
    end
    while not Joqer.Acces.Ready do Wait(100) end
    local refusal = Joqer.Acces.Refusal(src, license)
    if refusal then
        Joqer.Log('acces', '%s refusé : pas dans la liste (%s)', name, table.concat(Joqer.IdentifiersOf(src), ', '))
        return deferrals.done(refusal)
    end
    MySQL.insert.await('INSERT INTO `joqer_users` (`license`, `name`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `name` = VALUES(`name`)', { license, name })
    deferrals.handover({ identite = JoqerConfig.Identite, chargement = JoqerConfig.Chargement })
    deferrals.done()
end)

local joining = {}

RegisterNetEvent('joqer:core:ready', function()
    local src = source
    local license = licenseOf(src)
    if not license or Joqer.Players[src] or joining[src] then return end
    joining[src] = true
    waitDatabase()
    local name = GetPlayerName(tostring(src)) or ''
    MySQL.insert.await('INSERT INTO `joqer_users` (`license`, `name`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `name` = VALUES(`name`)', { license, name })
    local group = MySQL.scalar.await('SELECT `grp` FROM `joqer_users` WHERE `license` = ?', { license }) or 'user'
    if owners[license] and group ~= 'owner' then
        group = 'owner'
        MySQL.update.await('UPDATE `joqer_users` SET `grp` = ? WHERE `license` = ?', { group, license })
    end
    if not Joqer.Groups[group] then group = 'user' end
    local player = { source = src, license = license, name = name, group = group, character = nil }
    joining[src] = nil
    if not GetPlayerName(tostring(src)) then return end
    Joqer.Players[src] = player
    Joqer.Log('core', '%s : connexion (rang %s)', src, group)
    TriggerEvent('joqer:core:playerJoined', src, player)
    TriggerClientEvent('joqer:core:session', src, { group = group, license = license, name = name })
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    local player = Joqer.Players[src]
    if not player then return end
    Joqer.Log('core', '%s : déconnexion (%s)', src, tostring(reason))
    TriggerEvent('joqer:core:playerDropped', src, player, reason)
    Joqer.SaveCharacter(src)
    Joqer.Players[src] = nil
end)

local callbacks = {}

function Joqer.RegisterCallback(name, fn)
    callbacks[name] = fn
end

RegisterNetEvent('joqer:core:callback', function(name, requestId, ...)
    local src = source
    local fn = callbacks[name]
    if not fn then
        Joqer.Log('core', 'callback inconnu %s demande par %d', tostring(name), src)
        TriggerClientEvent('joqer:core:callbackResult', src, requestId)
        return
    end
    local result = table.pack(pcall(fn, src, ...))
    if not result[1] then
        Joqer.Log('core', 'erreur dans le callback %s : %s', name, tostring(result[2]))
        TriggerClientEvent('joqer:core:callbackResult', src, requestId)
        return
    end
    TriggerClientEvent('joqer:core:callbackResult', src, requestId, table.unpack(result, 2, result.n))
end)

local pending = {}
local nextRequestId = 0

function Joqer.TriggerClientCallback(src, name, ...)
    nextRequestId = nextRequestId + 1
    local requestId = nextRequestId
    local p = promise.new()
    pending[requestId] = { source = src, promise = p }
    TriggerClientEvent('joqer:core:clientCallback', src, name, requestId, ...)
    SetTimeout(CALLBACK_TIMEOUT_MS, function()
        if pending[requestId] then
            pending[requestId] = nil
            p:resolve({ n = 0 })
        end
    end)
    local result = Citizen.Await(p)
    return table.unpack(result, 1, result.n)
end

RegisterNetEvent('joqer:core:clientCallbackResult', function(requestId, ...)
    local entry = pending[requestId]
    if not entry or entry.source ~= source then return end
    pending[requestId] = nil
    entry.promise:resolve(table.pack(...))
end)

exports('GetCore', function()
    local resource = GetInvokingResource()
    if resource and not CORE_RESOURCES[resource] then
        Joqer.Log('core', 'accès au framework refusé à la ressource %s', resource)
        return nil
    end
    return Joqer
end)

RegisterCommand('joqer:perm', function(_, args)
    local ref, rank = args[1], args[2]
    if not ref or not rank then
        local ordered = {}
        for name, value in pairs(Joqer.Groups) do ordered[#ordered + 1] = { name = name, value = value } end
        table.sort(ordered, function(a, b) return a.value > b.value end)
        local line = {}
        for _, entry in ipairs(ordered) do line[#line + 1] = ('%s(%d)'):format(entry.name, entry.value) end
        print('^3usage:^0 joqer:perm <id perso|licence> <rang>')
        print('  rangs : ' .. table.concat(line, ' '))
        return
    end
    if not Joqer.Groups[rank] then
        return print(('^1joqer:perm : rang inconnu : %s^0'):format(rank))
    end
    local license, label
    local charId = math.tointeger(tonumber(ref))
    if charId then
        local row = MySQL.single.await('SELECT `license`, `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { charId })
        if row then license, label = row.license, ('personnage #%d (%s %s)'):format(charId, row.firstname, row.lastname) end
    elseif ref:find('^license:') then
        license, label = ref, ref
    end
    if not license then
        return print(('^1joqer:perm : aucun compte pour %s (id de personnage ou licence)^0'):format(ref))
    end
    local updated = MySQL.update.await('UPDATE `joqer_users` SET `grp` = ? WHERE `license` = ?', { rank, license })
    if not updated or updated == 0 then
        return print('^1joqer:perm : écriture échouée^0')
    end
    Joqer.Log('admin', '%s : rang %s donné à %s', 0, rank, label)
    for src, player in pairs(Joqer.Players) do
        if player.license == license then
            Joqer.SetGroup(src, rank)
            Joqer.Notify(src, ('votre rang est désormais %s'):format(rank))
            return print(('^2joqer:perm : %s : rang %s^0'):format(label, rank))
        end
    end
    print(('^2joqer:perm : %s : rang %s (hors ligne, appliqué à la prochaine connexion)^0'):format(label, rank))
end, true)
