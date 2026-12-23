Joqer.Animations = Joqer.Animations or {}

local Config = JoqerConfig.Animations

local emotes = {}
local emoteList = {}
local menus = {}
local requests = {}
local sharedPairs = {}

local validWalks = {}
for _, clipset in pairs(Config.Walks) do
    validWalks[clipset] = true
end

local validExpressions = {}
for _, expression in pairs(Config.Expressions) do
    validExpressions[expression] = true
end

local function decode(value)
    if type(value) ~= 'string' or value == '' then return nil end
    local ok, result = pcall(json.decode, value)
    return ok and result or nil
end

local function loadEmotes()
    emotes, emoteList, menus = {}, {}, {}
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_animations` ORDER BY `emote_id`') or {}) do
        local emote = {
            emoteId = row.emote_id,
            ref = row.ref,
            name = row.name,
            menu = row.menu,
            animDict = row.anim_dict,
            animName = row.anim_name,
            animFlags = row.anim_flags,
            scenario = row.scenario,
            image = row.image,
            allowedInVehicle = row.allowed_in_vehicle == 1 or row.allowed_in_vehicle == true or nil,
            duration = row.duration,
            blend = row.blend,
            props = decode(row.props),
            sharedAnim = decode(row.shared_anim)
        }
        emotes[emote.emoteId] = emote
        emoteList[#emoteList + 1] = emote
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM `joqer_animation_menus` ORDER BY `position`') or {}) do
        menus[#menus + 1] = { ref = row.ref, name = row.name }
    end
    Joqer.Log('animations', '%d animation(s), %d menu(s)', #emoteList, #menus)
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_animation_menus` (
        `ref` VARCHAR(32) NOT NULL,
        `position` INT NOT NULL DEFAULT 0,
        `name` VARCHAR(64) NOT NULL,
        PRIMARY KEY (`ref`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_animations` (
        `emote_id` INT NOT NULL,
        `ref` VARCHAR(64) NOT NULL,
        `name` VARCHAR(128) NOT NULL,
        `menu` VARCHAR(32) NULL DEFAULT NULL,
        `anim_dict` VARCHAR(128) NULL DEFAULT NULL,
        `anim_name` VARCHAR(128) NULL DEFAULT NULL,
        `anim_flags` INT NULL DEFAULT NULL,
        `scenario` VARCHAR(128) NULL DEFAULT NULL,
        `image` VARCHAR(255) NULL DEFAULT NULL,
        `allowed_in_vehicle` TINYINT(1) NULL DEFAULT NULL,
        `duration` INT NULL DEFAULT NULL,
        `blend` INT NULL DEFAULT NULL,
        `props` LONGTEXT NULL DEFAULT NULL,
        `shared_anim` LONGTEXT NULL DEFAULT NULL,
        PRIMARY KEY (`emote_id`),
        UNIQUE KEY `ref` (`ref`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    loadEmotes()
end)

Joqer.RegisterCallback('joqer:animations:getAll', function()
    return { emotes = emoteList, menus = menus }
end)

local function getOptions(src)
    local character = Joqer.GetCharacter(src)
    if not character then return nil end
    character.meta = character.meta or {}
    character.meta.animations = character.meta.animations or {}
    return character.meta.animations
end

RegisterNetEvent('joqer:animations:setOption', function(key, value)
    local src = source
    local options = getOptions(src)
    if not options then return end
    if key == 'walks' then
        if type(value) ~= 'table' then return end
        local walks = {}
        for definition, clipset in pairs(value) do
            if Config.ClipsetDefinition[definition] and (clipset == 'default' or validWalks[clipset]) then
                walks[definition] = clipset
            end
        end
        options.walks = walks
    elseif key == 'expression' then
        if not validExpressions[value] then return end
        options.expression = value
    else
        return
    end
    TriggerClientEvent('joqer:animations:syncOptions', src, options)
end)

local function areClose(first, second)
    local firstPed, secondPed = GetPlayerPed(first), GetPlayerPed(second)
    if firstPed == 0 or secondPed == 0 then return false end
    return #(GetEntityCoords(firstPed) - GetEntityCoords(secondPed)) <= Config.ServerSharedDistance
end

local function playShared(src, target, emoteId)
    local chosen = emotes[emoteId]
    local partner = chosen and chosen.sharedAnim and emotes[tonumber(chosen.sharedAnim.emoteId) or -1]
    if not partner or not areClose(src, target) then return end
    local mover, moverEmote, anchor, anchorEmote = target, partner, src, chosen
    if chosen.sharedAnim.offset or chosen.sharedAnim.attach then
        mover, moverEmote, anchor, anchorEmote = src, chosen, target, partner
    end
    local anchorPed = GetPlayerPed(anchor)
    sharedPairs[anchor] = { partner = mover, emoteId = moverEmote.emoteId }
    sharedPairs[mover] = { partner = anchor, emoteId = anchorEmote.emoteId }
    TriggerClientEvent('joqer:animations:play', anchor, anchorEmote.emoteId)
    TriggerClientEvent('joqer:animations:syncEmote', mover, moverEmote.emoteId, anchor, GetEntityCoords(anchorPed), GetEntityRotation(anchorPed))
end

RegisterNetEvent('joqer:animations:syncRequest', function(target, emoteId)
    local src = source
    target = tonumber(target)
    emoteId = tonumber(emoteId)
    local emote = emoteId and emotes[emoteId]
    if not target or target == src or not emote or not emote.sharedAnim or emote.sharedAnim.carry then return end
    local character = Joqer.GetCharacter(src)
    if not character or not Joqer.GetCharacter(target) or not areClose(src, target) then return end
    requests[target] = { from = src, emoteId = emoteId, at = os.time() }
    TriggerClientEvent('joqer:animations:showRequest', target, emoteId, ('%s %s'):format(character.firstname, character.lastname))
end)

RegisterNetEvent('joqer:animations:acceptRequest', function()
    local src = source
    local request = requests[src]
    requests[src] = nil
    if not request or os.time() - request.at > Config.RequestTimeout or not Joqer.GetPlayer(request.from) then return end
    playShared(request.from, src, request.emoteId)
end)

RegisterNetEvent('joqer:animations:refuseRequest', function()
    local src = source
    local request = requests[src]
    requests[src] = nil
    if request and Joqer.GetPlayer(request.from) then
        Joqer.Notify(request.from, "~r~La personne a refusé l'emote.")
    end
end)

RegisterNetEvent('joqer:animations:cancelShared', function()
    local src = source
    local pair = sharedPairs[src]
    sharedPairs[src] = nil
    if not pair then return end
    local back = sharedPairs[pair.partner]
    sharedPairs[pair.partner] = nil
    if back and back.partner == src then
        TriggerClientEvent('joqer:animations:stopShared', pair.partner, pair.emoteId)
    end
end)

AddEventHandler('playerDropped', function()
    requests[source] = nil
    sharedPairs[source] = nil
end)
