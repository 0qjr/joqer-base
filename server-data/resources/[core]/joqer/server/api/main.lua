local Config = JoqerConfig.Api

local usable = {}

local function positive(value, maximum)
    value = tonumber(value)
    if not value or value ~= value or value < 1 or value > maximum then return nil end
    return math.floor(value)
end

local function playerOf(src)
    src = math.tointeger(tonumber(src))
    return src and Joqer.GetCharacter(src) and src or nil
end

local function reasonOf(text)
    return type(text) == 'string' and text:gsub('[%c|]', ' '):sub(1, 80) or 'sans motif'
end

local function open(name, fn)
    exports(name, function(...)
        local resource = GetInvokingResource() or 'joqer'
        if not Config.Actif then return nil end
        for _, refused in ipairs(Config.RessourcesRefusees) do
            if refused == resource then return nil end
        end
        return fn(resource, ...)
    end)
end

local function groupsOf(charId)
    local list = {}
    for id, g in pairs(Joqer.Groupes.All()) do
        local member = g.members[charId]
        if member then
            local rank = member.rankId and g.ranks[member.rankId]
            list[#list + 1] = {
                id = id, nom = g.name, tag = g.tag, type = g.type, service = member.duty == true, patron = g.ownerCharId == charId,
                grade = rank and rank.name or nil, niveau = rank and rank.rank or nil
            }
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function groupOf(charId, ref)
    for _, group in ipairs(groupsOf(charId)) do
        if group.id == ref or (type(ref) == 'string' and group.tag and group.tag:lower() == ref:lower()) then return group end
    end
    return nil
end

open('EstCharge', function(_, src)
    return playerOf(src) ~= nil
end)

open('Joueurs', function()
    local list = {}
    for src, player in pairs(Joqer.GetPlayers()) do
        if player.character then list[#list + 1] = src end
    end
    table.sort(list)
    return list
end)

open('Joueur', function(_, src)
    src = playerOf(src)
    if not src then return nil end
    local character = Joqer.GetCharacter(src)
    return {
        source = src, personnage = character.id, prenom = character.firstname, nom = character.lastname,
        rang = Joqer.GetPlayer(src).group or 'user', especes = character.cash, banque = character.bank,
        mort = Joqer.Joueur.IsDead(src) == true, groupes = groupsOf(character.id)
    }
end)

open('ARang', function(_, src, rank)
    src = playerOf(src)
    return src ~= nil and type(rank) == 'string' and Joqer.Groups[rank] ~= nil and Joqer.HasGroup(src, rank)
end)

open('Groupe', function(_, src, ref)
    src = playerOf(src)
    return src and groupOf(Joqer.GetCharacter(src).id, ref) or nil
end)

open('EnService', function(_, src, ref)
    src = playerOf(src)
    local group = src and groupOf(Joqer.GetCharacter(src).id, ref)
    return group ~= nil and group ~= false and group.service
end)

open('APermission', function(_, src, permission, service)
    src = playerOf(src)
    return src ~= nil and type(permission) == 'string' and Joqer.Jobs.Can(src, permission, service == true) ~= nil
end)

open('EstVip', function(_, src, offer)
    src = playerOf(src)
    if not src then return false end
    for _, grant in ipairs(Joqer.Vip.Of(Joqer.GetPlayer(src).license)) do
        if offer == nil or grant.offer.id == offer then return true end
    end
    return false
end)

open('Argent', function(_, src, account)
    src = playerOf(src)
    return src and Joqer.GetMoney(src, account) or 0
end)

open('DonnerArgent', function(resource, src, account, amount, reason)
    src, amount = playerOf(src), positive(amount, Config.MontantMax)
    if not src or not amount or not Joqer.AddMoney(src, account, amount) then return false end
    Joqer.Log('api', '%s : %s donne %d $ (%s), motif : %s', src, resource, amount, account, reasonOf(reason))
    return true
end)

open('RetirerArgent', function(resource, src, account, amount, reason)
    src, amount = playerOf(src), positive(amount, Config.MontantMax)
    if not src or not amount or not Joqer.RemoveMoney(src, account, amount) then return false end
    Joqer.Log('api', '%s : %s retire %d $ (%s), motif : %s', src, resource, amount, account, reasonOf(reason))
    return true
end)

open('ObjetExiste', function(_, name)
    return type(name) == 'string' and JoqerConfig.Items[name] ~= nil
end)

open('NombreObjet', function(_, src, name)
    src = playerOf(src)
    return src and type(name) == 'string' and Joqer.Inventaire.GetCount(src, name) or 0
end)

open('DonnerObjet', function(resource, src, name, count, reason)
    src, count = playerOf(src), positive(count, Config.QuantiteMax)
    if not src or not count or type(name) ~= 'string' or not JoqerConfig.Items[name] then return false end
    if not Joqer.Inventaire.AddItem(src, name, count, Joqer.Inventaire.Prepare(name)) then return false end
    Joqer.Log('api', '%s : %s donne %dx %s, motif : %s', src, resource, count, name, reasonOf(reason))
    return true
end)

open('RetirerObjet', function(resource, src, name, count, reason)
    src, count = playerOf(src), positive(count, Config.QuantiteMax)
    if not src or not count or type(name) ~= 'string' or not Joqer.Inventaire.RemoveItem(src, name, count) then return false end
    Joqer.Log('api', '%s : %s retire %dx %s, motif : %s', src, resource, count, name, reasonOf(reason))
    return true
end)

open('ObjetUtilisable', function(resource, name, fn)
    local def = type(name) == 'string' and JoqerConfig.Items[name]
    local callable = type(fn) == 'function' or (type(fn) == 'table' and fn.__cfx_functionReference ~= nil)
    if not def or not callable or def.action or def.weapon or (usable[name] and usable[name].resource ~= resource) then return false end
    usable[name] = { fn = fn, resource = resource }
    return true
end)

open('Notifier', function(_, src, message, kind)
    src = math.tointeger(tonumber(src))
    if not src or not Joqer.GetPlayer(src) or type(message) ~= 'string' then return false end
    Joqer.Notify(src, message:sub(1, 300), type(kind) == 'string' and kind or 'info')
    return true
end)

AddEventHandler('joqer:inventaire:used', function(src, name)
    if GetInvokingResource() and GetInvokingResource() ~= GetCurrentResourceName() then return end
    local entry = Config.Actif and usable[name]
    if not entry then return end
    local ok, problem = pcall(entry.fn, src, name)
    if not ok then Joqer.Log('api', 'erreur de %s sur l\'objet %s : %s', entry.resource, name, tostring(problem)) end
end)

AddEventHandler('onResourceStop', function(resource)
    for name, entry in pairs(usable) do
        if entry.resource == resource then usable[name] = nil end
    end
end)

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    if Config.Actif then TriggerEvent('joqer:api:personnageCharge', src, character.id) end
end)

AddEventHandler('joqer:core:playerDropped', function(src, player)
    if Config.Actif and player.character then TriggerEvent('joqer:api:personnageQuitte', src, player.character.id) end
end)
