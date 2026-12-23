Joqer.Pont = {}

local BRIDGE = 'Joqer_bridge'
local LINES_MAX = 300
local PERMANENT = 3650

local lines = {}
local count = 0

function Joqer.Pont.Push(module, actor, message)
    count = count + 1
    lines[#lines + 1] = { n = count, t = os.time(), module = module, acteur = actor, texte = message }
    if #lines > LINES_MAX then table.remove(lines, 1) end
end

local function clean(text, maximum)
    if type(text) ~= 'string' then return nil end
    text = text:gsub('[%c|]', ' '):gsub('~', ''):gsub('%^%d', ''):match('^%s*(.-)%s*$')
    if text == '' or not utf8.len(text) or utf8.len(text) > maximum then return nil end
    return text
end

local function licenseOf(account)
    if type(account) ~= 'string' or not account:match('^license:%x+$') or #account > 64 then return nil end
    return MySQL.scalar.await('SELECT `license` FROM `joqer_users` WHERE `license` = ?', { account })
end

local function sourceOf(license)
    for src, player in pairs(Joqer.GetPlayers()) do
        if player.license == license then return src end
    end
    return nil
end

local function authorOf(data)
    return ('panel, %s'):format(clean(data.auteur, 60) or 'inconnu')
end

local function state()
    local players = {}
    for src, player in pairs(Joqer.GetPlayers()) do
        local character = player.character
        players[#players + 1] = {
            id = src, compte = player.license, nom = player.name, rang = player.group, ping = GetPlayerPing(tostring(src)),
            personnage = character and ('%s %s'):format(character.firstname, character.lastname) or nil, numero = character and character.id or nil
        }
    end
    table.sort(players, function(a, b) return a.id < b.id end)
    return { joueurs = players, max = GetConvarInt('sv_maxclients', 32), reglages = Joqer.Reglages.Version, refus = Joqer.Reglages.Refus }
end

local function accounts(rows)
    local list = {}
    for index, row in ipairs(rows or {}) do
        list[index] = {
            compte = row.license, nom = row.name, rang = row.grp, vu = row.seen, enligne = sourceOf(row.license) ~= nil,
            motif = row.ban_reason, fin = row.ban_end, definitif = (row.permanent == 1 or row.permanent == true) or nil
        }
    end
    return list
end

local COLUMNS = '`license`, `name`, `grp`, UNIX_TIMESTAMP(`last_seen`) AS `seen`'

local ACTIONS = {}

function ACTIONS.membres()
    return true, accounts(MySQL.query.await(('SELECT %s FROM `joqer_users` WHERE `grp` <> ? ORDER BY `name` LIMIT 500'):format(COLUMNS), { 'user' }))
end

function ACTIONS.bans()
    return true, accounts(MySQL.query.await(('SELECT %s, `ban_reason`, UNIX_TIMESTAMP(`ban_until`) AS `ban_end`, `ban_until` > DATE_ADD(NOW(), INTERVAL 50 YEAR) AS `permanent` FROM `joqer_users` WHERE `ban_until` > NOW() ORDER BY `name` LIMIT 500'):format(COLUMNS)))
end

function ACTIONS.rechercher(data)
    local text = clean(data.texte, 40)
    if not text then return false, 'Tapez un nom.' end
    local like = '%' .. text:gsub('[\\%%_]', '\\%0') .. '%'
    return true, accounts(MySQL.query.await(('SELECT %s FROM `joqer_users` WHERE `name` LIKE ? OR `license` = ? ORDER BY `last_seen` DESC LIMIT 25'):format(COLUMNS), { like, text }))
end

function ACTIONS.annonce(data)
    local text = clean(data.texte, 300)
    if not text then return false, 'Le message est vide ou trop long.' end
    TriggerClientEvent('chatMessage', -1, 'ANNONCE', { 255, 200, 0 }, text)
    Joqer.Log('admin', '%s : annonce « %s »', authorOf(data), text)
    return true
end

function ACTIONS.expulser(data)
    local license = licenseOf(data.compte)
    local src = license and sourceOf(license)
    if not src then return false, 'Ce joueur n\'est plus en ligne.' end
    local reason = clean(data.motif, 200) or 'Expulsé par le staff.'
    local name = Joqer.GetPlayer(src).name
    Joqer.Sanctions.Add(license, 'kick', { reason = reason, authorName = authorOf(data) })
    Joqer.Kick(src, reason)
    Joqer.Log('admin', '%s : %s expulsé, motif : %s', authorOf(data), name, reason)
    return true
end

function ACTIONS.bannir(data)
    local license = licenseOf(data.compte)
    if not license then return false, 'Joueur introuvable.' end
    local reason = clean(data.motif, 200)
    if not reason then return false, 'Écrivez un motif.' end
    local hours = math.tointeger(tonumber(data.heures))
    if not hours or hours < 0 or hours > PERMANENT * 24 then return false, 'Durée incorrecte.' end
    if not Joqer.Ban(license, hours * 3600, reason) then return false, 'Le bannissement a échoué.' end
    Joqer.Sanctions.Add(license, 'ban', { reason = reason, seconds = hours * 3600, authorName = authorOf(data) })
    Joqer.Log('admin', '%s : %s banni (%s), motif : %s', authorOf(data), license, hours == 0 and 'définitif' or hours .. ' h', reason)
    return true
end

function ACTIONS.debannir(data)
    local license = licenseOf(data.compte)
    if not license or not Joqer.Unban(license) then return false, 'Joueur introuvable.' end
    Joqer.Log('admin', '%s : %s débanni', authorOf(data), license)
    return true
end

function ACTIONS.rang(data)
    local license = licenseOf(data.compte)
    if not license then return false, 'Joueur introuvable.' end
    if type(data.rang) ~= 'string' or not Joqer.Groups[data.rang] then return false, 'Rang inconnu.' end
    if data.rang ~= 'owner' and Joqer.IsOwnerLicense(license) then return false, 'Ce propriétaire est fixé dans la configuration du serveur.' end
    local src = sourceOf(license)
    if src then
        Joqer.SetGroup(src, data.rang)
    else
        MySQL.update.await('UPDATE `joqer_users` SET `grp` = ? WHERE `license` = ?', { data.rang, license })
    end
    Joqer.Log('admin', '%s : rang %s donné à %s', authorOf(data), data.rang, license)
    return true
end

function ACTIONS.sauvegarder(data)
    Joqer.SaveAll()
    Joqer.Coffres.SaveAll()
    Joqer.Log('admin', '%s : sauvegarde des personnages et des coffres', authorOf(data))
    return true
end

local function allowed()
    return GetInvokingResource() == BRIDGE
end

exports('PontEtat', function()
    return allowed() and state() or nil
end)

exports('PontJournal', function(after)
    if not allowed() then return nil end
    local list = {}
    for _, line in ipairs(lines) do
        if line.n > (tonumber(after) or 0) then list[#list + 1] = line end
    end
    return list
end)

exports('PontAction', function(name, data)
    if not allowed() then return false, 'refusé' end
    local fn = type(name) == 'string' and ACTIONS[name]
    if not fn then return false, 'Action inconnue.' end
    local fine, ok, result = pcall(fn, type(data) == 'table' and data or {})
    if not fine then
        Joqer.Log('core', 'action %s du panel en échec : %s', name, tostring(ok))
        return false, 'Erreur pendant l\'action.'
    end
    return ok, result
end)
