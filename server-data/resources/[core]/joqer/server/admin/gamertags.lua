local shownSince = {}

local function groupTags(charId)
    local tags = {}
    for _, g in pairs(Joqer.Groupes.All()) do
        if type(g.tag) == 'string' and g.tag ~= '' and g.members[charId] then
            tags[#tags + 1] = g.tag:match('^%[.*%]$') and g.tag or '[' .. g.tag .. ']'
        end
    end
    table.sort(tags)
    return #tags > 0 and table.concat(tags, ' ') or nil
end

Joqer.RegisterCallback('joqer:admin:gamerTags', function(src)
    local list = Joqer.Admin.GetPlayers(src)
    if not list then return nil end
    local out = {}
    for _, info in ipairs(list) do
        local player = Joqer.GetPlayer(info.id)
        if player then
            out[#out + 1] = { id = info.id, charId = info.charId, rpname = info.name, name = info.pseudo, permission = player.group, tag = groupTags(info.charId) }
        end
    end
    return out
end)

RegisterNetEvent('joqer:hud:gamerTagsShown', function()
    local src = source
    if shownSince[src] or not Joqer.Admin.IsStaffMode(src) or not Joqer.HasGroup(src, 'admin') then return end
    shownSince[src] = os.time()
    Joqer.Log('admin', '%s : affichage des noms au-dessus des joueurs', src)
end)

RegisterNetEvent('joqer:hud:hideGamerTags', function()
    local src = source
    if not shownSince[src] then return end
    Joqer.Log('admin', "%s : fin de l'affichage des noms (%d s)", src, os.time() - shownSince[src])
    shownSince[src] = nil
end)

local function stateEvent(event, key)
    RegisterNetEvent(event, function(value)
        if type(value) ~= 'boolean' or not Joqer.GetPlayer(source) then return end
        Player(source).state:set(key, value, true)
    end)
end

stateEvent('joqer:player:setInMenu', 'inMenu')
stateEvent('joqer:player:setInInventory', 'inInventory')
stateEvent('joqer:player:setInPauseMenu', 'inPauseMenu')
stateEvent('joqer:player:setInChat', 'inChat')

AddEventHandler('joqer:core:playerDropped', function(src)
    shownSince[src] = nil
end)
