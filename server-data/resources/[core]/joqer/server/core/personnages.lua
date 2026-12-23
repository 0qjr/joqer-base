Joqer.Personnages = {}

local Config = JoqerConfig.Personnages
local DROP_TIMEOUT_MS = 5000

local lastSwitch = {}

function Joqer.Personnages.Slots(license)
    local slots = tonumber(MySQL.scalar.await('SELECT `char_slots` FROM `joqer_users` WHERE `license` = ?', { license })) or Config.Emplacements
    for _, entry in ipairs(Joqer.Vip.Of(license)) do slots = math.max(slots, tonumber(entry.offer.personnages) or 0) end
    return math.max(1, math.min(Config.Maximum, slots))
end

function Joqer.Personnages.SetSlots(license, slots)
    MySQL.update.await('UPDATE `joqer_users` SET `char_slots` = ? WHERE `license` = ?', { math.max(1, math.min(Config.Maximum, slots)), license })
end

function Joqer.Personnages.List(license)
    local slots, list, open = Joqer.Personnages.Slots(license), {}, 0
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `firstname`, `lastname`, `meta`, `locked`, `playtime` FROM `joqer_characters` WHERE `license` = ? ORDER BY `id`', { license }) or {}) do
        local ok, meta = pcall(json.decode, row.meta or '{}')
        local joueur = ok and type(meta) == 'table' and meta.joueur
        local staffLocked = row.locked == 1 or row.locked == true
        if not staffLocked then open = open + 1 end
        list[#list + 1] = {
            id = row.id, firstname = row.firstname, lastname = row.lastname, mugshot = type(joueur) == 'table' and joueur.mugshot or nil,
            playtime = tonumber(row.playtime) or 0, staffLocked = staffLocked, locked = staffLocked or open > slots
        }
    end
    return list, slots
end

function Joqer.Personnages.CanCreate(list, slots)
    return #list < slots
end

function Joqer.Personnages.SetLocked(charId, locked)
    MySQL.update.await('UPDATE `joqer_characters` SET `locked` = ? WHERE `id` = ?', { locked and 1 or 0, charId })
    local player = locked and Joqer.GetPlayerByCharId(charId)
    if player then
        Joqer.Personnages.Unload(player.source)
        Joqer.Notify(player.source, '~r~Ce personnage a été verrouillé par le staff.', nil, 8000)
    end
end

function Joqer.Personnages.Unload(src, silent)
    local player = Joqer.Players[src]
    if not player or not player.character then return false end
    Joqer.SaveCharacter(src)
    TriggerEvent('joqer:core:playerDropped', src, player, 'changement de personnage')
    Joqer.SaveCharacter(src)
    Joqer.Players[src] = { source = src, license = player.license, name = player.name, group = player.group, character = nil }
    TriggerClientEvent('joqer:core:characterUnloaded', src)
    TriggerEvent('joqer:core:playerJoined', src, Joqer.Players[src])
    TriggerClientEvent('joqer:core:groupChanged', src, player.group)
    if not silent then TriggerClientEvent('joqer:joueur:choose', src) end
    return true
end

function Joqer.Personnages.SwitchRefusal(src)
    local wait = (lastSwitch[src] or 0) + Config.DelaiChangementSec - os.time()
    if wait > 0 then return ('Attendez encore %d s avant de changer de personnage.'):format(wait) end
    if Joqer.Joueur.IsDead(src) then return 'Impossible dans le coma.' end
    if Player(src).state.menotte or Player(src).state.porte then return 'Impossible tant que vous êtes attaché ou porté.' end
    return nil
end

function Joqer.Personnages.MarkSwitch(src)
    lastSwitch[src] = os.time()
end

function Joqer.Personnages.Delete(charId, author)
    local row = MySQL.single.await('SELECT `firstname`, `lastname` FROM `joqer_characters` WHERE `id` = ?', { charId })
    if not row then return false end
    local player = Joqer.GetPlayerByCharId(charId)
    if player then
        Joqer.Personnages.Unload(player.source)
        local deadline = GetGameTimer() + DROP_TIMEOUT_MS
        while Joqer.GetPlayerByCharId(charId) and GetGameTimer() < deadline do Wait(100) end
    end
    MySQL.query.await('DELETE FROM `joqer_characters` WHERE `id` = ?', { charId })
    Joqer.IdCard.DeletePhotos(charId)
    for _, group in pairs(Joqer.Groupes.All()) do
        if group.members[charId] then
            group.members[charId] = nil
            Joqer.Groupes.Refresh(group)
        end
    end
    Joqer.Log('personnages', '%s : personnage #%d (%s %s) supprimé', author or 'console', charId, row.firstname, row.lastname)
    return true
end

function Joqer.Personnages.Transfer(from, to)
    if from == to or not MySQL.scalar.await('SELECT 1 FROM `joqer_users` WHERE `license` = ?', { to }) then return 0 end
    for src, player in pairs(Joqer.Players) do
        if player.license == from and player.character then Joqer.Personnages.Unload(src) end
    end
    local moved = MySQL.update.await('UPDATE `joqer_characters` SET `license` = ? WHERE `license` = ?', { to, from })
    local count = MySQL.scalar.await('SELECT COUNT(*) FROM `joqer_characters` WHERE `license` = ?', { to })
    if count > Joqer.Personnages.Slots(to) then Joqer.Personnages.SetSlots(to, count) end
    return moved
end

function Joqer.Personnages.LoadOnSelf(src, charId)
    if Joqer.GetPlayerByCharId(charId) then return false, 'Ce personnage est déjà en jeu.' end
    Joqer.Personnages.Unload(src, true)
    return Joqer.Joueur.Enter(src, charId, true) ~= nil
end

CreateThread(function()
    while true do
        Wait(60000)
        for _, player in pairs(Joqer.Players) do
            if player.character then MySQL.update('UPDATE `joqer_characters` SET `playtime` = `playtime` + 1 WHERE `id` = ?', { player.character.id }) end
        end
    end
end)

AddEventHandler('playerDropped', function() lastSwitch[source] = nil end)
