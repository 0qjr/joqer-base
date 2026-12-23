local PRICE_MAX = 100000000

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src)
end

local function agencyOf(src)
    return Joqer.Jobs.Can(src, 'knowledge.estate', true)
end

local function manages(src, property)
    if isStaff(src) then return true end
    local agency = agencyOf(src)
    return agency ~= nil and property.agency == agency
end

local function placeOf(src)
    local ped = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    return { x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(ped) }
end

local function money(value)
    return math.max(0, math.min(PRICE_MAX, math.floor(tonumber(value) or 0)))
end

local function view(property)
    local group = property.group and Joqer.Groupes.Get(property.group)
    return {
        id = property.id, name = property.name, interior = property.interior, price = property.price, rent = property.rent, rented = property.rented, locked = property.locked,
        owner = property.owner, ownerName = property.owner and Joqer.Jobs.CharacterName(property.owner), group = property.group, groupName = group and group.name,
        paidUntil = property.paidUntil > 0 and os.date('%d/%m/%Y', property.paidUntil) or nil, garage = property.garage ~= nil, entrance = property.entrance,
        slots = property.slots or JoqerConfig.Coffres.Propriete.slots, weight = property.weight or JoqerConfig.Coffres.Propriete.poids
    }
end

Joqer.RegisterCallback('joqer:proprietes:managed', function(src, id)
    if id ~= nil then
        local property = Joqer.Proprietes.Get(id)
        return property and manages(src, property) and view(property) or nil
    end
    if not isStaff(src) and not agencyOf(src) then return nil end
    local list = {}
    for _, property in pairs(Joqer.Proprietes.All()) do
        if manages(src, property) then list[#list + 1] = view(property) end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end)

Joqer.RegisterCallback('joqer:proprietes:create', function(src, data)
    local staff, agency = isStaff(src), agencyOf(src)
    if not (staff or agency) or type(data) ~= 'table' or GetPlayerRoutingBucket(src) ~= 0 then return nil end
    local name = Joqer.CleanText(data.name, 60)
    if not name or type(data.interior) ~= 'string' then return nil end
    for _, interior in ipairs(JoqerConfig.Interieurs) do
        if interior.id == data.interior and interior.type == 'illegal' and not staff then return nil end
    end
    local property = Joqer.Proprietes.Create({ name = name, interior = data.interior, entrance = placeOf(src), price = money(data.price), rent = money(data.rent), agency = agency, author = Joqer.GetCharacter(src).id })
    if not property then return nil end
    Joqer.Log('proprietes', '%s : crée la propriété #%d \'%s\' (%s, %d$, loyer %d$)', src, property.id, property.name, property.interior, property.price, property.rent)
    return property.id
end)

local FIELDS = {
    name = { run = function(_, property, value) property.name = Joqer.CleanText(value, 60) or property.name end },
    price = { free = true, run = function(_, property, value) property.price = money(value) end },
    rent = { free = true, run = function(_, property, value) property.rent = money(value) end },
    interior = { free = true, run = function(src, property, value)
        for _, interior in ipairs(JoqerConfig.Interieurs) do
            if interior.id == value and (interior.type ~= 'illegal' or isStaff(src)) then property.interior = value end
        end
    end },
    entrance = { free = true, run = function(src, property)
        if GetPlayerRoutingBucket(src) ~= 0 then return '~r~Sortez d\'abord dans la rue.' end
        property.entrance = placeOf(src)
    end },
    garage = { run = function(src, property, value)
        if value == false then property.garage = nil return end
        if GetPlayerRoutingBucket(src) ~= 0 then return '~r~Sortez d\'abord dans la rue.' end
        property.garage = placeOf(src)
    end },
    chest = { staff = true, run = function(_, property, value)
        if type(value) ~= 'table' then return end
        property.slots = math.max(1, math.min(100, math.floor(tonumber(value[1]) or 40)))
        property.weight = math.max(1, math.min(5000, tonumber(value[2]) or 150))
    end },
    owner = { staff = true, run = function(_, property, value)
        value = math.tointeger(tonumber(value))
        if not value or not MySQL.scalar.await('SELECT 1 FROM `joqer_characters` WHERE `id` = ?', { value }) then return '~r~Personnage introuvable.' end
        property.owner, property.group, property.rented, property.paidUntil, property.paid = value, nil, false, 0, 0
    end },
    group = { staff = true, run = function(_, property, value)
        local group = Joqer.Groupes.Get(value)
        if not group then return '~r~Groupe introuvable.' end
        property.owner, property.group, property.rented, property.paidUntil, property.paid = nil, group.id, false, 0, 0
    end }
}

Joqer.RegisterCallback('joqer:proprietes:edit', function(src, id, field, value)
    local property = Joqer.Proprietes.Get(id)
    local edit = type(field) == 'string' and FIELDS[field]
    if not property or property.busy or not edit or not manages(src, property) or (edit.staff and not isStaff(src)) then return nil end
    if edit.free and (property.owner or property.group) and not isStaff(src) then
        Joqer.Notify(src, '~r~La propriété est occupée : ce réglage est bloqué.')
        return nil
    end
    local message = edit.run(src, property, value)
    if message then
        Joqer.Notify(src, message)
        return nil
    end
    Joqer.Proprietes.Save(property)
    Joqer.Log('proprietes', '%s : propriété #%d, %s modifié', src, property.id, field)
    return view(property)
end)

RegisterNetEvent('joqer:proprietes:staff', function(id, action)
    local src = source
    local property = Joqer.Proprietes.Get(id)
    if not property or not isStaff(src) or not Joqer.GetCharacter(src) then return end
    if action == 'enter' then
        Joqer.Proprietes.StaffEnter(src, property)
    elseif action == 'chest' then
        local size = JoqerConfig.Coffres.Propriete
        Joqer.Coffres.Open(src, 'property-' .. property.id, { kind = 'property', label = property.name, slots = property.slots or size.slots, poids = property.weight or size.poids, check = isStaff })
    elseif action == 'goto' then
        if GetPlayerRoutingBucket(src) ~= 0 then SetPlayerRoutingBucket(src, 0) end
        Joqer.Admin.Teleport(src, property.entrance.x, property.entrance.y, property.entrance.z)
    elseif action == 'release' then
        Joqer.Proprietes.Release(property)
        Joqer.Notify(src, '~g~Propriété libérée. L\'ancien coffre reste visible dans la liste des coffres (archive).', nil, 8000)
        Joqer.Log('proprietes', '%s : libère la propriété #%d', src, property.id)
    elseif action == 'delete' then
        Joqer.Log('proprietes', '%s : supprime la propriété #%d \'%s\'', src, property.id, property.name)
        Joqer.Proprietes.Delete(property)
    end
end)
