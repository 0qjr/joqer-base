Joqer.Admin = {}

local Config = JoqerConfig.Admin

local onDuty = {}
local noclipping = {}
local vanished = {}
local bypassing = {}
local frozen = {}
local backPositions = {}
local Commands = {}

local DURATION_UNITS = { s = 1, m = 60, h = 3600, d = 86400, j = 86400, w = 604800, sem = 604800, mois = 2592000, y = 31536000, an = 31536000 }
local RADIUS_DEFAULT, RADIUS_MAX = 15.0, 100.0

local function say(src, text, duration)
    if src == 0 then
        Joqer.Log('admin', '%s', text)
    else
        Joqer.Notify(src, text, nil, duration or 8000)
    end
end

local function onDutyOrOwner(src)
    return onDuty[src] == true or Joqer.HasGroup(src, 'owner')
end

local function isStaff(src)
    return Joqer.HasGroup(src, 'helper') and onDutyOrOwner(src)
end

local function allowed(src, group)
    if src == 0 then return true end
    group = group or 'admin'
    if not Joqer.HasGroup(src, group) then
        say(src, ('~r~Rang %s requis.'):format(group), 6000)
        return false
    end
    if onDutyOrOwner(src) then return true end
    say(src, '~r~Activez le mode staff pour utiliser vos permissions.', 6000)
    return false
end

local function fullName(character)
    return ('%s %s'):format(character.firstname or '?', character.lastname or '?')
end

local function characterTarget(src, arg)
    if arg == nil or arg == '' or arg == 'me' then
        local player = Joqer.GetPlayer(src)
        local character = player and player.character
        if not character then return nil end
        return character.id, src, fullName(character), player.license, player.group
    end
    local charId = tonumber(arg)
    if not charId then return nil end
    charId = math.floor(charId)
    local player = Joqer.GetPlayerByCharId(charId)
    if player and player.character then
        return charId, player.source, fullName(player.character), player.license, player.group
    end
    local row = MySQL.single.await('SELECT c.`firstname`, c.`lastname`, c.`license`, u.`grp` FROM `joqer_characters` c LEFT JOIN `joqer_users` u ON u.`license` = c.`license` WHERE c.`id` = ?', { charId })
    if not row then return nil end
    return charId, nil, fullName(row), row.license, row.grp
end

local function onlineTarget(src, arg)
    local charId, target, name = characterTarget(src, arg)
    if not charId then
        say(src, ('~r~Personnage %s introuvable.'):format(tostring(arg)))
        return nil
    end
    if not target then
        say(src, ('~r~%s (#%d) n\'est pas connecté.'):format(name, charId))
        return nil
    end
    return target, charId, name
end

local function who(target)
    local character = Joqer.GetCharacter(target)
    return character and ('%s (#%d)'):format(fullName(character), character.id) or ('#%d'):format(target)
end

local function outranks(src, group)
    if src == 0 then return true end
    return Joqer.GroupRank(Joqer.GetPlayer(src).group) > Joqer.GroupRank(group or 'user')
end

local function parseDuration(text)
    if text == '-1' then return 0 end
    local amount, unit = (text or ''):match('^(%d+)(%a*)$')
    amount = tonumber(amount)
    if not amount or amount <= 0 then return nil end
    if unit == '' then return math.max(1, amount // 1000) end
    local factor = DURATION_UNITS[unit:lower()]
    return factor and amount * factor or nil
end

local function durationLabel(seconds)
    for _, unit in ipairs({ { 86400, 'jour' }, { 3600, 'heure' }, { 60, 'minute' } }) do
        if seconds >= unit[1] and seconds % unit[1] == 0 then
            local count = seconds // unit[1]
            return ('%d %s%s'):format(count, unit[2], count > 1 and 's' or '')
        end
    end
    return ('%d s'):format(seconds)
end

local function coordsOf(args)
    local text = table.concat(args, ' '):gsub('vector3', ''):gsub('vec3', '')
    local values = {}
    for value in text:gmatch('-?%d+%.?%d*') do
        values[#values + 1] = tonumber(value)
    end
    if #values ~= 3 then return nil end
    return values[1], values[2], values[3]
end

local function radiusOf(arg)
    return math.min(math.max(tonumber(arg) or RADIUS_DEFAULT, 1.0), RADIUS_MAX)
end

local function teleport(src, x, y, z)
    backPositions[src] = GetEntityCoords(GetPlayerPed(src))
    TriggerClientEvent('joqer:admin:teleport', src, x, y, z)
end

local function teleportGround(src, x, y)
    backPositions[src] = GetEntityCoords(GetPlayerPed(src))
    TriggerClientEvent('joqer:admin:teleportGround', src, x, y)
end

local function playersAround(src, arg)
    local radius = radiusOf(arg)
    local here = GetEntityCoords(GetPlayerPed(src))
    local bucket = GetPlayerRoutingBucket(src)
    local list = {}
    for id, player in pairs(Joqer.GetPlayers()) do
        if player.character and GetPlayerRoutingBucket(id) == bucket and #(GetEntityCoords(GetPlayerPed(id)) - here) <= radius then
            list[#list + 1] = id
        end
    end
    return list
end

local function everyone(skipSrc)
    local list = {}
    for id, player in pairs(Joqer.GetPlayers()) do
        if player.character and id ~= skipSrc then list[#list + 1] = id end
    end
    return list
end

local ranked = {}

function Joqer.Admin.CommandList()
    return ranked
end

local function command(name, fn, options)
    options = options or {}
    if not options.group then ranked[name] = true end
    Commands[name] = function(src, args)
        if src == 0 and not options.console then return end
        if not allowed(src, options.group or Joqer.CommandGroup(name)) then return end
        Joqer.Log('admin', '%s : /%s %s', src, name, table.concat(args, ' ', 1, math.min(#args, 8)):sub(1, 200))
        CreateThread(function() fn(src, args) end)
    end
    if not options.hidden then
        RegisterCommand(name, function(src, args) Commands[name](src, args) end, false)
    end
end

local function commands(names, fn, options)
    for _, name in ipairs(names) do
        command(name, function(src, args) fn(src, args, name) end, options)
    end
end

Joqer.Admin.ParseDuration = parseDuration
Joqer.Admin.DurationLabel = durationLabel
Joqer.Admin.Outranks = outranks
Joqer.Admin.Command = command
Joqer.Admin.Commands = commands
Joqer.Admin.Say = say
Joqer.Admin.OnlineTarget = onlineTarget
Joqer.Admin.CharacterTarget = characterTarget
Joqer.Admin.Teleport = teleport
Joqer.Admin.Who = who
Joqer.Admin.RadiusOf = radiusOf
Joqer.Admin.PlayersAround = playersAround

command('kick', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /kick <id perso> [raison]') end
    local target, charId, name = onlineTarget(src, args[1])
    if not target then return end
    if target ~= src and not outranks(src, Joqer.GetPlayer(target).group) then
        return say(src, '~r~Impossible d\'expulser un staff de rang egal ou supérieur.')
    end
    local reason = table.concat(args, ' ', 2)
    if reason == '' then reason = 'aucune raison' end
    Joqer.Log('admin', '%s : kick de %s #%d (%s)', src, name, charId, reason)
    Joqer.Sanctions.Add(Joqer.GetPlayer(target).license, 'kick', { reason = reason, author = src, charId = charId })
    DropPlayer(tostring(target), 'Expulsé : ' .. reason)
end, { console = true })

command('ban', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /ban <id perso> <temps> [raison]   ex: /ban 3 7d triche') end
    local charId, target, name, license, group = characterTarget(src, args[1])
    if not charId then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
    if not license then return say(src, ('~r~Compte du personnage #%d introuvable.'):format(charId)) end
    if not outranks(src, group) then
        return say(src, '~r~Impossible de bannir un staff de rang egal ou supérieur.')
    end
    local seconds = parseDuration(args[2])
    if not seconds then
        return say(src, '~r~Temps invalide. Usage : /ban <id perso> <temps> [raison]   ex: 5m, 2h, 5d, 1w, 1mois, 5y ou -1 (définitif)')
    end
    local reason = table.concat(args, ' ', 3)
    if reason == '' then reason = 'aucune raison' end
    local when = seconds == 0 and 'définitivement' or ('pendant ' .. durationLabel(seconds))
    if target then
        DropPlayer(tostring(target), ('Ban\nVous avez été banni %s pour : %s'):format(when, reason))
    end
    if not Joqer.Ban(license, seconds, reason) then
        return say(src, ('~r~Compte du personnage #%d introuvable.'):format(charId))
    end
    Joqer.Sanctions.Add(license, 'ban', { reason = reason, seconds = seconds, author = src, charId = charId })
    Joqer.Log('admin', '%s : BAN de %s #%d%s (%s) - %s', src, name, charId, target and '' or ' hors ligne', args[2], reason)
    if not target then say(src, ('~g~%s (#%d) banni hors ligne.'):format(name, charId)) end
end, { console = true })

command('tp', function(src, args)
    local x, y, z = coordsOf(args)
    if not x then return say(src, '~r~Usage : /tp <x> <y> <z>') end
    teleport(src, x, y, z)
end)

commands({ 'tpm', 'tpw' }, function(src, args)
    local x, y = tonumber(args[1]), tonumber(args[2])
    if not x or not y then return end
    teleportGround(src, x, y)
end, { hidden = true })

commands({ 'playertotpw', 'playertotpm', 'tpplayertotpw', 'tpplayertotpm' }, function(src, args, name)
    if not args[1] then return say(src, ('~r~Usage : /%s <id perso>'):format(name)) end
    local x, y = tonumber(args[2]), tonumber(args[3])
    if not x or not y then return end
    local target = onlineTarget(src, args[1])
    if not target then return end
    teleportGround(target, x, y)
    if target ~= src then say(target, '~b~Un membre du staff t\'a téléporté.') end
end, { hidden = true })

command('go0', function(src, args)
    local target = args[1] and onlineTarget(src, args[1]) or src
    if not target then return end
    SetPlayerRoutingBucket(target, 0)
    if target ~= src then say(target, '~b~Un membre du staff t\'a remis dans l\'instance principale.') end
    say(src, ('~g~%s remis dans l\'instance 0.'):format(who(target)))
end)

command('back', function(src, args)
    local target = args[1] and onlineTarget(src, args[1]) or src
    if not target then return end
    local position = backPositions[target]
    if not position then return say(src, '~o~Aucune position de départ connue.') end
    teleport(target, position.x, position.y, position.z)
end)

command('bring', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /bring <id perso>') end
    local target = onlineTarget(src, args[1])
    if not target or target == src then return end
    local coords = GetEntityCoords(GetPlayerPed(src))
    teleport(target, coords.x, coords.y, coords.z)
    say(target, '~b~Un membre du staff t\'a amené a lui.')
end)

command('goto', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /goto <id perso>') end
    local target = onlineTarget(src, args[1])
    if not target or target == src then return end
    local coords = GetEntityCoords(GetPlayerPed(target))
    teleport(src, coords.x, coords.y, coords.z)
end)

command('bringall', function(src)
    local coords = GetEntityCoords(GetPlayerPed(src))
    local targets = everyone(src)
    for _, target in ipairs(targets) do
        teleport(target, coords.x, coords.y, coords.z)
        say(target, '~b~Un membre du staff t\'a amené à lui.')
    end
    say(src, ('~g~%d joueur(s) amené(s).'):format(#targets))
end)

command('stuck', function(src, args)
    local target = args[1] and onlineTarget(src, args[1]) or src
    if not target then return end
    frozen[target] = nil
    TriggerClientEvent('joqer:admin:unstuck', target)
    if target ~= src then say(target, '~g~Le staff vous a débloqué.') end
    say(src, ('~g~%s débloqué.'):format(who(target)))
end)

command('gotoxcharacter', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /gotoxcharacter <id perso>') end
    local charId, target, name = characterTarget(src, args[1])
    if not charId then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
    if target == src then return end
    if target then
        local coords = GetEntityCoords(GetPlayerPed(target))
        return teleport(src, coords.x, coords.y, coords.z)
    end
    local position = json.decode(MySQL.scalar.await('SELECT `position` FROM `joqer_characters` WHERE `id` = ?', { charId }) or 'null')
    if type(position) ~= 'table' or not tonumber(position.x) then
        return say(src, ('~r~%s (#%d) : aucune position connue.'):format(name, charId))
    end
    teleport(src, position.x, position.y, position.z)
    say(src, ('~o~%s (#%d) est hors ligne : dernière position.'):format(name, charId))
end)

command('bringxcharacter', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /bringxcharacter <id perso>') end
    local charId, target, name = characterTarget(src, args[1])
    if not charId then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
    if target == src then return end
    local ped = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    if target then
        teleport(target, coords.x, coords.y, coords.z)
        return say(target, '~b~Un membre du staff t\'a amené a lui.')
    end
    MySQL.update.await('UPDATE `joqer_characters` SET `position` = ? WHERE `id` = ?', {
        json.encode({ x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(ped) }), charId
    })
    say(src, ('~o~%s (#%d) est hors ligne : il reapparaitra ici a sa prochaine connexion.'):format(name, charId))
end)

command('suicide', function(src)
    TriggerClientEvent('joqer:admin:setHealth', src, 0)
end)

command('kill', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /kill <id perso>') end
    local target = onlineTarget(src, args[1])
    if not target then return end
    TriggerClientEvent('joqer:admin:setHealth', target, 0)
    Joqer.Log('admin', '%s : kill de %s', src, who(target))
end)

command('revive', function(src, args)
    local target = onlineTarget(src, args[1])
    if not target then return end
    Joqer.Joueur.Revive(target)
    if target ~= src then say(target, '~g~Un membre du staff t\'a reanime.') end
end)

command('armor', function(src, args)
    local target = args[1] and onlineTarget(src, args[1]) or src
    if not target then return end
    local value = math.floor(math.min(math.max(tonumber(args[2]) or 100, 0), 100))
    TriggerClientEvent('joqer:admin:setArmor', target, value)
    say(src, ('~g~Armure de %s réglée à %d.'):format(who(target), value))
end)

command('feed', function(src, args)
    local target, charId, name = onlineTarget(src, args[1])
    if not target then return end
    Joqer.Joueur.SetNeed(target, 'hunger', 100)
    Joqer.Joueur.SetNeed(target, 'thirst', 100)
    if target == src then return say(src, '~g~Faim et soif remplies.') end
    say(target, '~g~Un membre du staff t\'a nourri et desaltere.')
    say(src, ('~g~Faim et soif remplies pour %s (#%d).'):format(name, charId))
end)

command('unfeed', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /unfeed <id perso>') end
    local target, charId, name = onlineTarget(src, args[1])
    if not target then return end
    Joqer.Joueur.SetNeed(target, 'hunger', 0)
    Joqer.Joueur.SetNeed(target, 'thirst', 0)
    if target ~= src then say(target, '~o~Un membre du staff t\'a affamé.') end
    say(src, ('~g~Faim et soif vidées pour %s (#%d).'):format(name, charId))
end)

local MASS_EFFECTS = {
    revive = { verb = 'réanimé', apply = function(target) return Joqer.Joueur.Revive(target) end },
    heal = { verb = 'soigné', apply = function(target) return Joqer.Joueur.Heal(target) end },
    feed = { verb = 'nourri', apply = function(target)
        Joqer.Joueur.SetNeed(target, 'hunger', 100)
        return Joqer.Joueur.SetNeed(target, 'thirst', 100)
    end },
    kill = { verb = 'tué', apply = function(target) TriggerClientEvent('joqer:admin:setHealth', target, 0) end }
}

local function applyToAll(src, targets, effect)
    local cmd = MASS_EFFECTS[effect]
    local count = 0
    for _, target in ipairs(targets) do
        if cmd.apply(target) ~= false then
            count = count + 1
            if target ~= src then say(target, ('~b~Un membre du staff t\'a %s.'):format(cmd.verb)) end
        end
    end
    say(src, ('~g~%d joueur(s) %s(s).'):format(count, cmd.verb))
end

for name, effect in pairs({ revivezone = 'revive', healradius = 'heal', feedzone = 'feed' }) do
    command(name, function(src, args) applyToAll(src, playersAround(src, args[1]), effect) end)
end

for name, effect in pairs({ reviveeveryone = 'revive', healall = 'heal', feedall = 'feed' }) do
    command(name, function(src) applyToAll(src, everyone(), effect) end)
end

command('killall', function(src) applyToAll(src, everyone(src), 'kill') end)

command('giveitem', function(src, args)
    local whom, item = args[1], args[2]
    if not whom or not item then return say(src, '~r~Usage : /giveitem <me|id perso> <item> [qte]') end
    local quantity = math.max(1, math.min(Config.MaxGiveItem, math.floor(tonumber(args[3]) or 1)))
    local target, charId, name = onlineTarget(src, whom)
    if not target then return end
    if Joqer.Inventaire.AddItem(target, item:lower(), quantity) then
        say(src, ('~g~%dx %s donné a %s (#%d).'):format(quantity, item, name, charId))
    else
        say(src, ('~r~Échec : objet \'%s\' inconnu ou sac plein.'):format(item))
    end
end, { console = true })

command('giveitemoffline', function(src, args)
    local item = tostring(args[2] or ''):lower()
    if not args[1] or item == '' then return say(src, '~r~Usage : /giveitemoffline <id perso> <objet> [quantité]') end
    local charId, _, name = characterTarget(src, args[1])
    if not charId then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
    local quantity = math.max(1, math.min(Config.MaxGiveItem, math.floor(tonumber(args[3]) or 1)))
    if not Joqer.Inventaire.AddItemToCharacter(charId, item, quantity) then
        return say(src, ('~r~Échec : objet \'%s\' inconnu ou sac plein.'):format(item))
    end
    say(src, ('~g~%d x %s donné(s) à %s (#%d).'):format(quantity, item, name, charId))
end, { console = true })

command('givemoney', function(src, args)
    local amount = math.floor(tonumber(args[2]) or 0)
    if not args[1] or amount <= 0 then return say(src, '~r~Usage : /givemoney <id perso> <montant>') end
    local charId, target, name = characterTarget(src, args[1])
    if not charId then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
    if target then
        Joqer.AddMoney(target, 'cash', amount)
        if target ~= src then say(target, ('~g~Un membre du staff t\'a donné %d $.'):format(amount)) end
    else
        MySQL.update.await('UPDATE `joqer_characters` SET `cash` = `cash` + ? WHERE `id` = ?', { amount, charId })
    end
    say(src, ('~g~%d $ donnés à %s (#%d).'):format(amount, name, charId))
    Joqer.Log('admin', '%s : /givemoney %d $ au personnage #%d', src, amount, charId)
end, { console = true })

local function deleteAround(src, arg, entities, keep)
    local radius = radiusOf(arg)
    local here = GetEntityCoords(GetPlayerPed(src))
    local bucket = GetPlayerRoutingBucket(src)
    local count = 0
    for _, entity in ipairs(entities) do
        if DoesEntityExist(entity) and GetEntityRoutingBucket(entity) == bucket and #(GetEntityCoords(entity) - here) <= radius and not keep(entity) then
            DeleteEntity(entity)
            count = count + 1
        end
    end
    return count, radius
end

command('dvped', function(src, args)
    local count, radius = deleteAround(src, args[1], GetAllPeds(), IsPedAPlayer)
    say(src, ('~g~%d PNJ supprimé(s) dans un rayon de %d m.'):format(count, math.floor(radius)))
end)

command('dvprop', function(src, args)
    local count, radius = deleteAround(src, args[1], GetAllObjects(), function() return false end)
    say(src, ('~g~%d prop(s) supprimé(s) dans un rayon de %d m.'):format(count, math.floor(radius)))
end)

command('freeze', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /freeze <id perso>') end
    local target = onlineTarget(src, args[1])
    if not target then return end
    frozen[target] = not frozen[target] or nil
    TriggerClientEvent('joqer:admin:freeze', target, frozen[target] == true)
    say(src, ('~g~%s %s.'):format(who(target), frozen[target] and 'immobilisé' or 'libéré'))
end)

command('bypass', function(src, args)
    local target = args[1] and onlineTarget(src, args[1]) or src
    if not target then return end
    bypassing[target] = not bypassing[target] or nil
    say(src, ('~g~Bypass %s pour %s.'):format(bypassing[target] and 'activé' or 'désactivé', who(target)))
end)

command('setname', function(src, args)
    local name = table.concat(args, ' ', 2):gsub('%c', ''):match('^%s*(.-)%s*$'):sub(1, 32)
    if not args[1] or name == '' then return say(src, '~r~Usage : /setname <id perso> <nom>') end
    local charId, target, character, license = characterTarget(src, args[1])
    if not charId then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
    if target then Joqer.GetPlayer(target).name = name end
    MySQL.update.await('UPDATE `joqer_users` SET `name` = ? WHERE `license` = ?', { name, license })
    say(src, ('~g~Nom de %s (#%d) changé en %s.'):format(character, charId, name))
end)

command('vanish', function(src)
    vanished[src] = not vanished[src] or nil
    say(src, vanished[src] and '~g~Invisible pour le staff.' or '~o~De nouveau visible.')
end, { group = 'owner' })

command('setpermission', function(src, args)
    local group = tostring(args[2] or ''):lower()
    if not args[1] or group == '' then return say(src, '~r~Usage : /setpermission <id perso> <user|helper|moderator|admin|owner>') end
    local target = onlineTarget(src, args[1])
    if not target then return end
    if not Joqer.Groups[group] then return say(src, '~r~Rang inconnu.') end
    if src ~= 0 and not outranks(src, Joqer.GetPlayer(target).group) and target ~= src then
        return say(src, '~r~Rang supérieur au votre.')
    end
    if not Joqer.SetGroup(target, group) then return say(src, '~r~Échec du changement de rang.') end
    say(src, ('~g~%s est maintenant %s.'):format(who(target), group))
    Joqer.Log('admin', '%s : /setpermission %s -> %s', src, who(target), group)
end, { group = 'owner', console = true })

command('cod', function(src, args)
    if not args[1] then return say(src, '~r~Usage : /cod <id perso>') end
    local target = onlineTarget(src, args[1])
    if not target then return end
    local death = Joqer.Joueur.GetLastDeath(target)
    if not death then return say(src, ('~o~Aucune mort enregistrée pour %s.'):format(who(target))) end
    local killer = death.killer and Joqer.GetPlayer(death.killer) and who(death.killer) or 'personne'
    local ago = math.max(0, os.time() - death.at)
    say(src, ('~b~%s~s~ : arme %d, tué par %s, il y a %d min.'):format(who(target), death.weapon, killer, ago // 60))
end)

command('skin', function(src, args)
    local target = args[1] and onlineTarget(src, args[1]) or src
    if not target then return end
    if not Joqer.Joueur.OpenEditor(target) then return say(src, '~r~Cible sans personnage chargé.') end
end)

command('skinsearch', function(src, args)
    local target = args[1] and onlineTarget(src, args[1]) or src
    if not target then return end
    local character = Joqer.GetCharacter(target)
    local appearance = character and character.appearance or {}
    TriggerClientEvent('joqer:admin:console', src, ('skin de %s (modele %s) : %s'):format(who(target), tostring(appearance.model), json.encode(appearance.skin or {})))
    say(src, '~b~Skin envoyé dans la console (F8).')
end)

commands({ 'setdefped', 'settmpped' }, function(src, args, name)
    local model = args[1]
    if not model or not model:match('^[%w_]+$') then return say(src, ('~r~Usage : /%s <modèle> [id perso]'):format(name)) end
    local target = args[2] and onlineTarget(src, args[2]) or src
    if not target then return end
    if not Joqer.Joueur.SetPed(target, model, name == 'setdefped') then return say(src, ('~r~Modèle %s invalide.'):format(model)) end
    say(src, ('~g~Ped %s appliqué à %s.'):format(model, who(target)))
end)

command('heal', function(src, args)
    local target, charId, name = onlineTarget(src, args[1])
    if not target then return end
    Joqer.Joueur.Heal(target)
    if target == src then return say(src, '~g~Vie remplie.') end
    say(target, '~g~Un membre du staff t\'a soigne.')
    say(src, ('~g~%s (#%d) soigne.'):format(name, charId))
end, { hidden = true })

command('spectate', function(src, args)
    local target = onlineTarget(src, args[1])
    if not target or target == src then return end
    TriggerClientEvent('joqer:admin:spectate', src, target, GetEntityCoords(GetPlayerPed(target)))
end, { hidden = true })

function Joqer.Admin.IsStaffMode(src)
    return onDutyOrOwner(src)
end

function Joqer.Admin.IsNoclip(src)
    return noclipping[src] == true
end

function Joqer.Admin.HasBypass(src)
    return bypassing[src] == true
end

function Joqer.Admin.GetPlayers(src)
    if not isStaff(src) then return nil end
    local seeVanished = Joqer.HasGroup(src, 'owner')
    local list = {}
    for id, player in pairs(Joqer.GetPlayers()) do
        local character = player.character
        if character and (id == src or seeVanished or not vanished[id]) then
            list[#list + 1] = { id = id, charId = character.id, name = fullName(character), pseudo = player.name, back = backPositions[id] ~= nil }
        end
    end
    table.sort(list, function(a, b) return a.charId < b.charId end)
    return list
end

Joqer.RegisterCallback('joqer:admin:players', Joqer.Admin.GetPlayers)

local ZONE_RADIUS = 424.0
local NEWBIE_AGE = 7 * 86400
local OFFLINE_LIMIT = 25
local ZONE_DISTANCES = { [10] = true, [50] = true, [100] = true, [200] = true }

local function tagOf(charId)
    local tags = {}
    for _, g in pairs(Joqer.Groupes.All()) do
        if g.tag and g.members[charId] then tags[#tags + 1] = g.tag end
    end
    table.sort(tags)
    return table.concat(tags, ' ')
end

local function discordOf(id)
    local identifier = GetPlayerIdentifierByType(tostring(id), 'discord')
    return identifier and identifier:gsub('^discord:', '') or nil
end

local function onlineEntry(id, player, routing)
    local character = player.character
    local ped = GetPlayerPed(id)
    local vehicle = GetVehiclePedIsIn(ped, false)
    local bucket = GetPlayerRoutingBucket(id)
    return {
        source = id,
        license = player.license,
        discord = discordOf(id),
        name = player.name,
        permission = player.group,
        offline = false,
        inInstance = bucket == routing,
        routing = bucket,
        back = backPositions[id] ~= nil,
        bypass = bypassing[id] == true,
        vehicle = vehicle ~= 0 and NetworkGetNetworkIdFromEntity(vehicle) or nil,
        character = { id = character.id, firstname = character.firstname, lastname = character.lastname, tag = tagOf(character.id) }
    }
end

local function offlineEntry(row)
    return {
        license = row.license,
        name = row.name or row.license,
        permission = row.grp or 'user',
        offline = true,
        character = row.id and { id = row.id, firstname = row.firstname, lastname = row.lastname, tag = tagOf(row.id) } or nil
    }
end

local function matches(entry, term)
    if tostring(entry.source) == term or entry.discord == term or entry.license == term then return true end
    if (entry.name or ''):lower():find(term, 1, true) then return true end
    local character = entry.character
    return character ~= nil and ('%s %s'):format(character.firstname or '', character.lastname or ''):lower():find(term, 1, true) ~= nil
end

local function inGroup(charId, term)
    for _, g in pairs(Joqer.Groupes.All()) do
        if g.members[charId] and (tostring(g.id) == term or (g.name or ''):lower():find(term, 1, true)) then return true end
    end
    return false
end

local function playersInZone(src)
    local here = GetEntityCoords(GetPlayerPed(src))
    local bucket = GetPlayerRoutingBucket(src)
    local count = 0
    for id in pairs(Joqer.GetPlayers()) do
        if GetPlayerRoutingBucket(id) == bucket and #(GetEntityCoords(GetPlayerPed(id)) - here) <= ZONE_RADIUS then
            count = count + 1
        end
    end
    return count
end

Joqer.RegisterCallback('joqer:admin:search', function(src, searchedTerm, offline, mode)
    if not isStaff(src) then return nil end
    local term = type(searchedTerm) == 'string' and searchedTerm ~= '' and searchedTerm:lower():sub(1, 32) or nil
    if term == '<noobs>' or term == '<instance>' then term = nil end
    local routing = GetPlayerRoutingBucket(src)
    local newbies = {}
    if mode == 'newbie' then
        for _, row in ipairs(MySQL.query.await('SELECT `license` FROM `joqer_users` WHERE `created_at` > FROM_UNIXTIME(?)', { os.time() - NEWBIE_AGE }) or {}) do
            newbies[row.license] = true
        end
    end
    local seeVanished = Joqer.HasGroup(src, 'owner')
    local players, online = {}, {}
    for id, player in pairs(Joqer.GetPlayers()) do
        if player.character and (id == src or seeVanished or not vanished[id]) then
            local entry = onlineEntry(id, player, routing)
            online[player.license] = true
            local keep
            if mode == 'instance' then
                keep = entry.inInstance and (not term or matches(entry, term))
            elseif mode == 'group' then
                keep = term ~= nil and inGroup(entry.character.id, term)
            elseif mode == 'newbie' then
                keep = newbies[player.license] == true and (not term or matches(entry, term))
            else
                keep = not term or matches(entry, term)
            end
            if keep then players[#players + 1] = entry end
        end
    end
    if offline == true and (mode == nil or mode == 'default') then
        local query = 'SELECT u.`license`, u.`name`, u.`grp`, c.`id`, c.`firstname`, c.`lastname` FROM `joqer_users` u LEFT JOIN `joqer_characters` c ON c.`license` = u.`license`'
        local rows
        if term then
            local like = '%' .. term:gsub('[%%_\\]', '') .. '%'
            rows = MySQL.query.await(query .. ' WHERE u.`license` = ? OR u.`name` LIKE ? OR c.`id` = ? OR CONCAT(c.`firstname`, \' \', c.`lastname`) LIKE ? LIMIT ' .. OFFLINE_LIMIT,
                { term, like, tonumber(term) or -1, like })
        else
            rows = MySQL.query.await(query .. ' ORDER BY u.`last_seen` DESC LIMIT ' .. OFFLINE_LIMIT)
        end
        for _, row in ipairs(rows or {}) do
            if not online[row.license] then players[#players + 1] = offlineEntry(row) end
        end
    end
    return { players = players, inZone = playersInZone(src), total = #GetPlayers() }
end)

Joqer.RegisterCallback('joqer:admin:playerInfo', function(src, target, license, charId)
    if not isStaff(src) then return nil end
    target = tonumber(target)
    local player = target and Joqer.GetPlayer(target)
    local entry
    if player and player.character then
        entry = onlineEntry(target, player, GetPlayerRoutingBucket(src))
    elseif type(license) == 'string' then
        for id, other in pairs(Joqer.GetPlayers()) do
            if other.license == license and other.character then
                entry = onlineEntry(id, other, GetPlayerRoutingBucket(src))
            end
        end
        if not entry then
            local row = MySQL.single.await('SELECT u.`license`, u.`name`, u.`grp`, c.`id`, c.`firstname`, c.`lastname` FROM `joqer_users` u LEFT JOIN `joqer_characters` c ON c.`license` = u.`license` WHERE u.`license` = ? ORDER BY c.`id` = ? DESC, c.`id` LIMIT 1', { license, tonumber(charId) or 0 })
            if not row then return nil end
            entry = offlineEntry(row)
        end
    else
        return nil
    end
    local times = MySQL.single.await('SELECT UNIX_TIMESTAMP(`created_at`) AS `created`, UNIX_TIMESTAMP(`last_seen`) AS `seen` FROM `joqer_users` WHERE `license` = ?', { entry.license })
    if times then
        entry.created = math.floor(tonumber(times.created) or 0)
        entry.lastSeen = math.floor(tonumber(times.seen) or 0)
        entry.createdLabel = os.date('%d/%m/%Y %H:%M', entry.created)
        entry.lastSeenLabel = os.date('%d/%m/%Y %H:%M', entry.lastSeen)
    end
    local snowflake = entry.discord and math.tointeger(tonumber(entry.discord))
    if snowflake then
        entry.discordRegistration = os.date('%d/%m/%Y %H:%M', ((snowflake >> 22) + 1420070400000) // 1000)
    end
    entry.reportAccess = Joqer.Reports.HasAccess(entry.license, entry.permission)
    entry.sanctions = Joqer.Sanctions.Summary(entry.license)
    entry.options = target and Joqer.Admin.PlayerOptions and Joqer.Admin.PlayerOptions(target) or {}
    entry.reports = Joqer.Reports.Of(entry.license)
    entry.characters, entry.slots = Joqer.Personnages.List(entry.license)
    local vip = Joqer.Vip.Of(entry.license)[1]
    entry.vip = vip and ('%s (%s)'):format(vip.offer.nom, vip.untilAt == 0 and 'sans limite' or os.date('jusqu\'au %d/%m/%Y', vip.untilAt)) or nil
    entry.social = Joqer.KV.Get('social-' .. entry.license, {})
    local place = MySQL.single.await('SELECT COUNT(*) AS `total`, SUM(`playtime` > (SELECT `playtime` FROM `joqer_users` WHERE `license` = ?)) AS `before` FROM `joqer_users`', { entry.license })
    entry.rank = place and { place = math.floor(tonumber(place.before) or 0) + 1, total = place.total } or nil
    entry.now = os.time()
    return entry
end)

Joqer.RegisterCallback('joqer:admin:groupCounts', function(src)
    if not isStaff(src) then return nil end
    local counts = {}
    for _, player in pairs(Joqer.GetPlayers()) do
        if player.character then
            for _, g in pairs(Joqer.Groupes.All()) do
                if g.members[player.character.id] then counts[g.name] = (counts[g.name] or 0) + 1 end
            end
        end
    end
    return counts
end)

Joqer.RegisterCallback('joqer:admin:coords', function(src, target)
    if not isStaff(src) then return nil end
    target = tonumber(target)
    if not target or not Joqer.GetPlayer(target) then return nil end
    local coords = GetEntityCoords(GetPlayerPed(target))
    return { x = coords.x, y = coords.y, z = coords.z }
end)

local EFFECTS = {
    bring = function(src, target)
        if target == src then return end
        local coords = GetEntityCoords(GetPlayerPed(src))
        teleport(target, coords.x, coords.y, coords.z)
        say(target, '~b~Un membre du staff t\'a amené a lui.')
    end,
    heal = function(_, target) Joqer.Joueur.Heal(target) end,
    armor = function(_, target) TriggerClientEvent('joqer:admin:setArmor', target, 100) end,
    removearmor = function(_, target) TriggerClientEvent('joqer:admin:setArmor', target, 0) end,
    feed = function(_, target)
        Joqer.Joueur.SetNeed(target, 'hunger', 100)
        Joqer.Joueur.SetNeed(target, 'thirst', 100)
    end,
    kill = function(_, target) TriggerClientEvent('joqer:admin:setHealth', target, 0) end,
    revive = function(_, target) Joqer.Joueur.Revive(target) end,
    launch = function(_, target, extra) TriggerClientEvent('joqer:admin:launch', target, extra == 'mega' and 100.0 or 10.0) end,
    shockwave = function(_, target) TriggerClientEvent('joqer:admin:shockwave', target) end,
    ragdoll = function(_, target, extra) TriggerClientEvent('joqer:admin:ragdoll', target, math.floor(tonumber(extra) or 10)) end,
    fire = function(_, target, extra) TriggerClientEvent('joqer:admin:fire', target, extra == '1') end,
    emote = function(_, target, extra) TriggerClientEvent('joqer:admin:emote', target, extra) end,
    stopemote = function(_, target) TriggerClientEvent('joqer:admin:emote', target, nil) end,
    skin = function(_, target) Joqer.Joueur.OpenEditor(target) end,
    breakvehicle = function(_, target) TriggerClientEvent('joqer:admin:breakVehicle', target) end,
    deletevehicle = function(_, target)
        local vehicle = GetVehiclePedIsIn(GetPlayerPed(target), false)
        if vehicle ~= 0 then DeleteEntity(vehicle) end
    end,
    eject = function(_, target) TriggerClientEvent('joqer:admin:eject', target) end
}

function Joqer.Admin.RegisterEffect(name, fn)
    EFFECTS[name] = fn
end

command('effect', function(src, args)
    local effect = EFFECTS[args[2] or '']
    if not effect then return end
    local target = onlineTarget(src, args[1])
    if not target then return end
    effect(src, target, args[3] and table.concat(args, ' ', 3) or nil)
    Joqer.Log('admin', '%s : %s sur %s', src, args[2], who(target))
end, { hidden = true })

command('zone', function(src, args)
    local effect = EFFECTS[args[1] or '']
    local distance = tonumber(args[2])
    if not effect or not ZONE_DISTANCES[distance] then return end
    local includeSelf = args[3] == '1'
    local here = GetEntityCoords(GetPlayerPed(src))
    local bucket = GetPlayerRoutingBucket(src)
    for id, player in pairs(Joqer.GetPlayers()) do
        if player.character and (id ~= src or includeSelf) and GetPlayerRoutingBucket(id) == bucket and #(GetEntityCoords(GetPlayerPed(id)) - here) < distance then
            effect(src, id, args[4] and table.concat(args, ' ', 4) or nil)
        end
    end
    Joqer.Log('admin', '%s : %s en zone (%d m)', src, args[1], distance)
end, { hidden = true })

command('randomtp', function(src, args)
    local bucket = GetPlayerRoutingBucket(src)
    local candidates = {}
    for id, player in pairs(Joqer.GetPlayers()) do
        if id ~= src and player.character and (args[1] ~= '1' or GetPlayerRoutingBucket(id) == bucket) then
            candidates[#candidates + 1] = id
        end
    end
    if #candidates == 0 then return say(src, '~o~Aucun joueur à rejoindre.') end
    local coords = GetEntityCoords(GetPlayerPed(candidates[math.random(#candidates)]))
    teleport(src, coords.x, coords.y, coords.z)
end, { hidden = true })

command('entervehicle', function(src, args)
    local target = onlineTarget(src, args[1])
    if not target or target == src then return end
    local vehicle = GetVehiclePedIsIn(GetPlayerPed(target), false)
    if vehicle == 0 then return end
    local coords = GetEntityCoords(vehicle)
    backPositions[src] = GetEntityCoords(GetPlayerPed(src))
    TriggerClientEvent('joqer:admin:enterVehicle', src, NetworkGetNetworkIdFromEntity(vehicle), coords)
end, { hidden = true })

command('unbanid', function(src, args)
    local identifier = tostring(args[1] or ''):gsub('%s', '')
    if identifier == '' then return end
    if not Joqer.Unban(identifier) then return say(src, ('~r~Aucun compte trouvé pour %s.'):format(identifier)) end
    say(src, ('~g~Bans levés pour %s.'):format(identifier))
    Joqer.Log('admin', '%s : unban %s', src, identifier)
end, { hidden = true, console = true })

Joqer.RegisterCallback('joqer:admin:run', function(src, name, args)
    local run = type(name) == 'string' and Commands[name]
    if not run or type(args) ~= 'table' then return false end
    local clean = {}
    for index = 1, math.min(#args, 8) do
        clean[index] = tostring(args[index]):sub(1, 200)
    end
    run(src, clean)
    return true
end)

RegisterNetEvent('joqer:admin:staffMode', function(enabled)
    local src = source
    onDuty[src] = (enabled == true and Joqer.HasGroup(src, 'helper')) or nil
    TriggerClientEvent('joqer:admin:staffMode', src, onDuty[src] == true)
end)

RegisterNetEvent('joqer:admin:noclip', function(state)
    noclipping[source] = state == true or nil
end)

AddEventHandler('joqer:core:groupChanged', function(src)
    if Joqer.HasGroup(src, 'helper') or not onDuty[src] then return end
    onDuty[src] = nil
    TriggerClientEvent('joqer:admin:staffMode', src, false)
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    onDuty[src] = nil
    noclipping[src] = nil
    vanished[src] = nil
    bypassing[src] = nil
    frozen[src] = nil
    backPositions[src] = nil
end)
