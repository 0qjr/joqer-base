Joqer.Territoires = {}

local Config = JoqerConfig.Activites.Territoires
local ILLEGAL = 4

local territories = {}
for _, zone in ipairs(Config.Zones) do territories[zone.id] = { zone = zone, points = 0 } end

local function gangOf(charId)
    for _, group in pairs(Joqer.Groupes.All()) do
        if group.type == ILLEGAL and group.members[charId] then return group end
    end
end

local function save(id)
    local territory = territories[id]
    MySQL.update('INSERT INTO `joqer_territories` (`zone`, `group_id`, `points`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `group_id` = VALUES(`group_id`), `points` = VALUES(`points`)', { id, territory.group, territory.points })
end

local function ownerOf(territory)
    return territory.group and Joqer.Groupes.Get(territory.group) or nil
end

local function tell(group, text)
    for charId in pairs(group.members) do
        local player = Joqer.GetPlayerByCharId(charId)
        if player then Joqer.Notify(player.source, text, nil, 9000) end
    end
end

local function refreshAll()
    TriggerClientEvent('joqer:territoires:refresh', -1)
end

function Joqer.Territoires.At(coords)
    for _, territory in pairs(territories) do
        local zone = territory.zone
        if #(vector2(coords.x, coords.y) - vector2(zone.x, zone.y)) <= zone.rayon then return territory end
    end
end

function Joqer.Territoires.Sale(src, coords, total)
    local territory = Config.Actif and Joqer.Territoires.At(coords)
    if not territory then return total end
    local gang, owner = gangOf(Joqer.GetCharacter(src).id), ownerOf(territory)
    if owner and gang and owner.id == gang.id then
        territory.points = math.min(100, territory.points + Config.PointsParVente)
        save(territory.zone.id)
        return math.floor(total * (100 + Config.BonusPourcent) / 100)
    end
    if gang then
        territory.points = territory.points - Config.PointsParVente
        if not owner or territory.points <= 0 then
            if owner then tell(owner, ('~r~Vous perdez le quartier %s.'):format(territory.zone.nom)) end
            territory.group, territory.points = gang.id, Config.PointsParVente
            tell(gang, ('~g~Votre groupe prend le quartier %s.'):format(territory.zone.nom))
            Joqer.Log('illegal', 'territoire %s : pris par %s', territory.zone.nom, gang.name)
            save(territory.zone.id)
            refreshAll()
            return total
        end
        save(territory.zone.id)
    end
    if not owner then return total end
    local tax = math.floor(total * Config.TaxePourcent / 100)
    if tax < 1 then return total end
    local size = JoqerConfig.Coffres.Groupe
    if not Joqer.Coffres.AddItem('group-' .. owner.id, { kind = 'group', label = 'Coffre ' .. owner.name, slots = size.slots, poids = size.poids }, 'argent_sale', tax) then return total end
    Joqer.Notify(src, ('~o~Ce quartier est tenu : %d $ partent au groupe %s.'):format(tax, owner.name))
    return total - tax
end

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

Joqer.RegisterCallback('joqer:territoires:list', function(src)
    local character = Joqer.GetCharacter(src)
    local gang = character and gangOf(character.id)
    if not Config.Actif or (not gang and not isStaff(src)) then return nil end
    local list = {}
    for _, zone in ipairs(Config.Zones) do
        local territory = territories[zone.id]
        local owner = ownerOf(territory)
        list[#list + 1] = {
            id = zone.id, nom = zone.nom, x = zone.x, y = zone.y, z = zone.z, rayon = zone.rayon,
            points = owner and territory.points or 0, groupe = owner and owner.name or nil, couleur = owner and owner.color or nil, amoi = owner ~= nil and gang ~= nil and owner.id == gang.id
        }
    end
    return { zones = list, staff = isStaff(src), groupe = gang and gang.name or nil }
end)

Joqer.RegisterCallback('joqer:territoires:free', function(src, id)
    local territory = type(id) == 'string' and territories[id]
    if not territory or not isStaff(src) then return false end
    territory.group, territory.points = nil, 0
    save(id)
    refreshAll()
    Joqer.Log('illegal', '%s : libère le quartier %s', src, territory.zone.nom)
    return true
end)

AddEventHandler('joqer:groupes:refreshed', function(groupId)
    local group = Joqer.Groupes.Get(groupId)
    if not group or group.type == ILLEGAL then refreshAll() end
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_territories` (
        `zone` VARCHAR(32) NOT NULL,
        `group_id` INT UNSIGNED NULL DEFAULT NULL,
        `points` TINYINT UNSIGNED NOT NULL DEFAULT 0,
        PRIMARY KEY (`zone`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT `zone`, `group_id`, `points` FROM `joqer_territories`') or {}) do
        local territory = territories[row.zone]
        if territory then territory.group, territory.points = row.group_id, row.points end
    end
end)

CreateThread(function()
    while true do
        Wait(3600000)
        local freed = false
        for id, territory in pairs(territories) do
            if territory.group then
                territory.points = territory.points - Config.BaisseParHeure
                if territory.points <= 0 or not ownerOf(territory) then territory.group, territory.points, freed = nil, 0, true end
                save(id)
            end
        end
        if freed then refreshAll() end
    end
end)
