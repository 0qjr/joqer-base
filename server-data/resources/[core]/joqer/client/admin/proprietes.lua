Joqer.Admin = Joqer.Admin or {}

local TITLE, ARROW = 'Admin', '→→→'
local form = { interior = 1, price = 100000, rent = 0 }

local function async(fn)
    return function(item) CreateThread(function() fn(item) end) end
end

local function confirm(text)
    return Joqer.Prompt({ title = 'Propriétés', description = text }) == 2
end

local function interiors(agency)
    local list = {}
    for _, interior in ipairs(JoqerConfig.Interieurs) do
        if interior.type ~= 'service' and not (agency and interior.type == 'illegal') then list[#list + 1] = interior end
    end
    return list
end

local function interiorName(id)
    local interior = Joqer.Interieurs.Get(id)
    return interior and interior.nom or id
end

local function propertyMenu(parent, id, agency)
    local menu = { title = TITLE, subtitle = 'Propriété n°' .. id, parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    local data
    local build
    local function edit(field, value)
        data = Joqer.TriggerCallback('joqer:proprietes:edit', id, field, value) or data
        build()
        Joqer.RefreshMenu()
    end
    local function ask(name, field, question, right, number)
        return { type = 'button', name = name, rightLabel = right, onSelect = async(function()
            local value = Joqer.Input(question)
            if value == nil or value == '' then return end
            edit(field, number and tonumber(value) or value)
        end) }
    end
    build = function()
        if not data then
            menu.items = { { type = 'button', name = 'Propriété introuvable...', locked = true } }
            return
        end
        local list, names, index = interiors(agency), {}, 1
        for position, interior in ipairs(list) do
            names[position] = interior.nom
            if interior.id == data.interior then index = position end
        end
        local items = {
            { type = 'subtitle', name = 'Informations' },
            ask('Nom', 'name', 'Nom de la propriété', data.name, false),
            { type = 'list', name = 'Intérieur', description = 'Entrée pour valider', options = names, index = index, onSelect = async(function(item) edit('interior', list[item.index or 1].id) end) },
            ask('Prix d\'achat', 'price', 'Prix d\'achat (0 = pas à vendre)', ('%d$'):format(data.price), true),
            ask('Loyer', 'rent', ('Loyer pour %d jours (0 = pas à louer)'):format(JoqerConfig.Proprietes.LoyerJours), ('%d$'):format(data.rent), true),
            { type = 'button', name = 'Occupant', rightLabel = data.ownerName or data.groupName or 'Aucun', description = data.rented and ('Location payée jusqu\'au %s'):format(data.paidUntil or '?') or nil },
            { type = 'subtitle', name = 'Emplacement' },
            { type = 'button', name = 'Placer l\'entrée ici', onSelect = async(function() edit('entrance') end) },
            { type = 'button', name = data.garage and 'Déplacer le garage ici' or 'Placer un garage ici', description = 'Tournez-vous dans le sens de sortie des véhicules', onSelect = async(function() edit('garage', true) end) }
        }
        local function add(item) items[#items + 1] = item end
        if data.garage then add({ type = 'button', name = 'Retirer le garage', onSelect = async(function() edit('garage', false) end) }) end
        add({ type = 'button', name = 'Mettre le point GPS', onSelect = function() SetNewWaypoint(data.entrance.x, data.entrance.y) end })
        if agency then
            menu.items = items
            return
        end
        add({ type = 'subtitle', name = 'Staff' })
        add(ask('Donner à un personnage', 'owner', 'Id du personnage', ARROW, true))
        add(ask('Donner à un groupe', 'group', 'Id du groupe', ARROW, true))
        add({ type = 'button', name = 'Taille du coffre', rightLabel = ('%d cases / %d kg'):format(data.slots, math.floor(data.weight)), onSelect = async(function()
            local slots, weight = tonumber(Joqer.Input('Nombre de cases', nil, tostring(data.slots))), tonumber(Joqer.Input('Poids maximum (kg)', nil, tostring(math.floor(data.weight))))
            if slots and weight then edit('chest', { slots, weight }) end
        end) })
        for _, entry in ipairs({ { 'goto', 'Se téléporter devant' }, { 'enter', 'Entrer' }, { 'chest', 'Ouvrir le coffre' } }) do
            add({ type = 'button', name = entry[2], rightLabel = ARROW, onSelect = function()
                Joqer.CloseMenu()
                TriggerServerEvent('joqer:proprietes:staff', id, entry[1])
            end })
        end
        add({ type = 'button', name = '~o~Libérer', description = 'Retire l\'occupant et les clés. Le contenu du coffre est mis de côté.', onSelect = async(function()
            if not confirm('Libérer cette propriété ?') then return end
            TriggerServerEvent('joqer:proprietes:staff', id, 'release')
            Wait(600)
            data = Joqer.TriggerCallback('joqer:proprietes:managed', id)
            build()
            Joqer.RefreshMenu()
        end) })
        add({ type = 'button', name = '~r~Supprimer', onSelect = async(function()
            if not confirm('Supprimer définitivement cette propriété ?') then return end
            TriggerServerEvent('joqer:proprietes:staff', id, 'delete')
            Joqer.MenuBack()
        end) })
        menu.items = items
    end
    CreateThread(function()
        data = Joqer.TriggerCallback('joqer:proprietes:managed', id)
        build()
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

local function listMenu(parent, agency, term)
    local menu = { title = TITLE, subtitle = 'Liste des propriétés', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local items = {}
        for _, property in ipairs(Joqer.TriggerCallback('joqer:proprietes:managed') or {}) do
            if not term or property.name:lower():find(term, 1, true) or tostring(property.id) == term then
                items[#items + 1] = { type = 'button', name = ('N°%d | %s'):format(property.id, property.name), description = interiorName(property.interior), rightLabel = property.ownerName or property.groupName or '~g~Libre', submenu = function() return propertyMenu(menu, property.id, agency) end }
            end
        end
        if #items == 0 then items[1] = { type = 'button', name = 'Aucune propriété...', locked = true } end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

local function createMenu(parent, agency)
    local menu = { title = TITLE, subtitle = 'Créer une propriété', parent = parent }
    local list, names = interiors(agency), {}
    for position, interior in ipairs(list) do names[position] = interior.nom end
    local function build()
        local function number(name, key, question)
            return { type = 'button', name = name, rightLabel = ('%d$'):format(form[key]), onSelect = async(function()
                local value = tonumber(Joqer.Input(question))
                if not value then return end
                form[key] = math.max(0, math.floor(value))
                build()
                Joqer.RefreshMenu()
            end) }
        end
        menu.items = {
            { type = 'button', name = 'Nom', rightLabel = form.name or 'À choisir', onSelect = async(function()
                local value = Joqer.Input('Nom ou adresse')
                if value and value ~= '' then form.name = value end
                build()
                Joqer.RefreshMenu()
            end) },
            { type = 'list', name = 'Intérieur', options = names, index = math.min(form.interior, #names), onChange = function(_, index) form.interior = index end },
            number('Prix d\'achat', 'price', 'Prix d\'achat (0 = pas à vendre)'),
            number('Loyer', 'rent', 'Loyer (0 = pas à louer)'),
            { type = 'button', name = '~g~Créer ici', description = 'L\'entrée est placée là où vous êtes', rightLabel = ARROW, onSelect = async(function()
                if not form.name then return Joqer.Notify('~r~Choisissez d\'abord un nom.') end
                local id = Joqer.TriggerCallback('joqer:proprietes:create', { name = form.name, interior = list[math.min(form.interior, #list)].id, price = form.price, rent = form.rent })
                if not id then return Joqer.Notify('~r~Création refusée (êtes-vous dans la rue ?).') end
                form.name = nil
                Joqer.Notify(('~g~Propriété n°%d créée.'):format(id))
                Joqer.OpenMenu(propertyMenu(parent, id, agency))
            end) }
        }
    end
    build()
    return menu
end

function Joqer.Admin.PropertiesMenu(parent, agency)
    agency = agency == true
    local menu = { title = agency and JoqerConfig.ServerName or TITLE, subtitle = agency and 'Agence immobilière' or 'Propriétés', parent = parent }
    menu.items = {
        { type = 'button', name = 'Liste des propriétés', rightLabel = ARROW, submenu = function() return listMenu(menu, agency) end },
        { type = 'button', name = 'Rechercher', description = 'Par nom ou par numéro', rightLabel = '🔎', onSelect = async(function()
            local term = Joqer.Input('Nom ou numéro')
            if term and term ~= '' then Joqer.OpenMenu(listMenu(menu, agency, term:lower())) end
        end) },
        { type = 'button', name = '~g~Créer une propriété ici', rightLabel = ARROW, submenu = function() return createMenu(menu, agency) end }
    }
    return menu
end
