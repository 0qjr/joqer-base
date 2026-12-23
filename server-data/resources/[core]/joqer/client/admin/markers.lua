Joqer.Admin = Joqer.Admin or {}

local TITLE = 'Admin'
local ARROW = '→→→'
local SORT_KVP = 'joqer:markerSort'
local ZONE_BELOW, ZONE_ABOVE = 0.8, 0.4
local TOO_FAR = 10.0
local TARGET_RADIUS = 20.0
local NEAR_RADIUS = 15.0
local CONTEXT_RADIUS = 10.0
local SPRINT = 21
local ZONE_COLOR = { 107, 52, 254 }

local STYLES = {
    'Cone', 'Cylindre vertical', 'Chevron Epais', 'Chevron fin', 'Course Rect', 'Course Rond', 'Cercle verticale', 'Avion 3D', 'Lost Trans', 'Lost',
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9',
    'Chevron x1', 'Chevron x2', 'Chevron x3', 'Cercle plat', 'Replay', 'Cercle fin', 'Cercle flèche', 'Cercle split', 'Sphere', 'Dollars',
    'Bar Horizontal', 'Loup', '?', 'Avion', 'Hélico', 'Bateau', 'Voiture', 'Moto', 'Vélo', 'Camion',
    'Parachute', 'Jetpack', 'Tornade', 'Dégradé'
}
local TRANSPARENCIES = { '0%', '4%', '8%', '12%', '16%', '20%', '23%', '27%', '31%', '35%', '39%', '43%', '47%', '51%', '55%', '59%', '63%', '67%', '71%', '75%', '79%', '83%', '87%', '91%', '95%', '100%' }
local SIZES = {}
for index = 1, 25 do SIZES[index] = ('%d%%'):format(index * 10) end
local COLORS = {
    { name = 'Violet', r = 107, g = 52, b = 254 },
    { name = 'Rouge', r = 255, g = 0, b = 0 },
    { name = 'Bleu', r = 0, g = 0, b = 255 },
    { name = 'Blanc', r = 255, g = 255, b = 255 },
    { name = 'Noir', r = 0, g = 0, b = 0 },
    { name = 'Gris', r = 127, g = 127, b = 127 },
    { name = 'Vert', r = 127, g = 255, b = 0 },
    { name = 'Jaune', r = 255, g = 255, b = 0 },
    { name = 'Orange', r = 255, g = 127, b = 0 },
    { name = 'Rose', r = 255, g = 0, b = 151 }
}
local COLOR_NAMES = {}
for index, color in ipairs(COLORS) do COLOR_NAMES[index] = color.name end
local ZONE_TYPES = { 'Aucune', 'CircleZone', 'BoxZone' }

local sort = GetResourceKvpInt(SORT_KVP)
if sort == 0 then sort = 1 end

local rootMenu, listMenu, manageMenu
local fillRoot, fillList, fillManage, quickMenu

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function warning(name)
    return { type = 'button', name = name, locked = true }
end

local function confirm(text)
    return Joqer.Prompt({ title = '', description = text }) == 2
end

local function round(value)
    return math.floor(value + 0.5)
end

local function inputNumber(title)
    return tonumber(Joqer.Input(title))
end

local function refresh()
    if rootMenu then fillRoot(rootMenu) end
    if listMenu then fillList(listMenu) end
    if manageMenu then fillManage(manageMenu) end
    if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
end

local function termLabel(term)
    if not term then return '🔎' end
    if term.coords then return ('%.0f, %.0f, %.0f'):format(term.coords.x, term.coords.y, term.coords.z) end
    if term.markerId then return tostring(term.markerId) end
    return tostring(term.action or term.name)
end

local function matches(marker, term)
    if not term then return true end
    if term.name then return tostring(marker.name or ''):lower():find(term.name:lower(), 1, true) ~= nil end
    if term.markerId then return term.markerId == marker.markerId end
    if term.action then return term.action == marker.action end
    if term.coords then return #(vector3(marker.position.x, marker.position.y, marker.position.z) - term.coords) < NEAR_RADIUS end
    return false
end

local function buildManage(markerId, parent)
    local menu = { title = TITLE, subtitle = 'Gestion de marker', parent = parent, markerId = markerId }
    menu.onClose = function() if manageMenu == menu then manageMenu = nil end end
    manageMenu = menu
    fillManage(menu)
    return menu
end

local function buildList(term, parent)
    local menu = { title = TITLE, subtitle = 'Liste des markers', parent = parent, term = term }
    menu.onClose = function() if listMenu == menu then listMenu = nil end end
    listMenu = menu
    fillList(menu)
    return menu
end

fillList = function(menu)
    local entries = {}
    for _, marker in pairs(Joqer.Markers.All()) do
        if matches(marker, menu.term) then entries[#entries + 1] = marker end
    end
    table.sort(entries, function(a, b)
        if sort == 1 then return tostring(a.name):lower() < tostring(b.name):lower() end
        return a.markerId < b.markerId
    end)
    local items = {
        { type = 'button', name = menu.term and '~r~Supprimer la recherche en cours' or '~b~Rechercher', rightLabel = termLabel(menu.term), onSelect = async(function()
            if menu.term then
                menu.term = nil
            else
                local name = Joqer.Input('Entrez un nom')
                if name == nil then return end
                menu.term = { name = name }
            end
            fillList(menu)
            Joqer.RefreshMenu()
        end) },
        { type = 'list', name = 'Trier par', description = 'Trier l\'affichage', options = { 'Nom', 'Id' }, index = sort, onChange = function(_, index)
            sort = index
            SetResourceKvpInt(SORT_KVP, sort)
            fillList(menu)
        end }
    }
    for _, marker in ipairs(entries) do
        local id = marker.markerId
        items[#items + 1] = { type = 'button', name = ('(%d) %s'):format(id, marker.name or '???'), description = 'Maj + Entrée : se téléporter au marker', rightLabel = ARROW, submenu = function()
            if IsControlPressed(0, SPRINT) or IsDisabledControlPressed(0, SPRINT) then
                TriggerServerEvent('joqer:markers:teleport', id)
                return nil
            end
            return buildManage(id)
        end }
    end
    menu.items = items
end

local function sendDisplay(marker)
    TriggerServerEvent('joqer:markers:setDisplay', marker.markerId, marker.displayedMarker)
end

local function displayItems(marker, items)
    local display = type(marker.displayedMarker) == 'table' and marker.displayedMarker or {}
    items[#items + 1] = { type = 'checkbox', name = 'Rendre visible', checked = (tonumber(display.type) or -1) ~= -1, onChange = function(_, checked)
        marker.displayedMarker = display
        display.type = checked and 0 or -1
        if display.alpha == nil then
            display.alpha, display.red, display.green, display.blue = 127, 127, 127, 127
            display.scaleX, display.scaleY, display.scaleZ, display.globalSize = 1.0, 1.0, 1.0, 1.0
        end
        sendDisplay(marker)
    end }
    if (tonumber(display.type) or -1) < 0 then return end
    local colorIndex = 1
    for index, color in ipairs(COLORS) do
        if display.red == color.r and display.green == color.g and display.blue == color.b then colorIndex = index end
    end
    local function sizeIndex(value)
        return math.max(1, math.min(#SIZES, round((value or 1.0) * 10)))
    end
    local function setSize(field)
        return function(_, index)
            display[field] = index / 10
            sendDisplay(marker)
        end
    end
    items[#items + 1] = { type = 'list', name = 'Style de marker', options = STYLES, index = display.type + 1, onChange = function(_, index)
        display.type = index - 1
        sendDisplay(marker)
    end }
    items[#items + 1] = { type = 'checkbox', name = 'Faire face au joueur', checked = display.faceCamera == true, onChange = function(_, checked)
        display.faceCamera = checked
        sendDisplay(marker)
    end }
    items[#items + 1] = { type = 'checkbox', name = 'Marker qui bouge', checked = display.bobUpAndDown == true, onChange = function(_, checked)
        display.bobUpAndDown = checked
        sendDisplay(marker)
    end }
    items[#items + 1] = { type = 'list', name = 'Transparence', options = TRANSPARENCIES, index = math.min(#TRANSPARENCIES, round((display.alpha or 0) / 10) + 1), onChange = function(_, index)
        display.alpha = (index - 1) * 10
        sendDisplay(marker)
    end }
    items[#items + 1] = { type = 'list', name = 'Taille Globale', options = SIZES, index = sizeIndex(display.globalSize), onChange = function(_, index)
        local size = index / 10
        display.globalSize, display.scaleX, display.scaleY, display.scaleZ = size, size, size, size
        sendDisplay(marker)
    end }
    items[#items + 1] = { type = 'list', name = 'Taille X', options = SIZES, index = sizeIndex(display.scaleX), onChange = setSize('scaleX') }
    items[#items + 1] = { type = 'list', name = 'Taille Y', options = SIZES, index = sizeIndex(display.scaleY), onChange = setSize('scaleY') }
    items[#items + 1] = { type = 'list', name = 'Taille Z', options = SIZES, index = sizeIndex(display.scaleZ), onChange = setSize('scaleZ') }
    items[#items + 1] = { type = 'list', name = 'Couleur', options = COLOR_NAMES, index = colorIndex, onChange = function(_, index)
        display.red, display.green, display.blue = COLORS[index].r, COLORS[index].g, COLORS[index].b
        sendDisplay(marker)
    end }
end

local function targetReach(zone, position)
    if not zone.coord then return nil end
    local offset = #(vector2(zone.coord.x, zone.coord.y) - vector2(position.x, position.y))
    if zone.type == 'CircleZone' then return offset + (zone.radiusX or 0) end
    return offset + math.sqrt(((zone.radiusX or 0) / 2) ^ 2 + ((zone.radiusY or 0) / 2) ^ 2)
end

local function zoneItems(marker, key, items)
    local zone = type(marker[key]) == 'table' and marker[key] or {}
    local position = marker.position
    local function edit(apply)
        return function()
            apply()
            TriggerServerEvent('joqer:markers:setZone', marker.markerId, key, zone)
        end
    end
    local function askRadius(field)
        return async(function()
            local value = inputNumber('Rayon')
            if not value or value < 0 then
                Joqer.Notify('Donnée invalide')
                return
            end
            edit(function() zone[field] = value end)()
        end)
    end
    local here = function() return GetEntityCoords(PlayerPedId()) end
    local typeIndex = zone.type == 'CircleZone' and 2 or zone.type == 'BoxZone' and 3 or 1
    items[#items + 1] = { type = 'list', name = 'Type de zone active', options = ZONE_TYPES, index = typeIndex, onChange = function(_, index)
        if index == 1 then
            TriggerServerEvent('joqer:markers:setZone', marker.markerId, key, nil)
            return
        end
        zone = {
            type = ZONE_TYPES[index],
            coord = { x = position.x, y = position.y, z = position.z },
            radiusX = 1.0,
            radiusY = index == 3 and 1.0 or nil,
            minZ = position.z - ZONE_BELOW,
            maxZ = position.z + ZONE_ABOVE
        }
        TriggerServerEvent('joqer:markers:setZone', marker.markerId, key, zone)
    end }
    if not zone.type then return end
    local setCenter = edit(function()
        local coords = here()
        zone.coord = { x = coords.x, y = coords.y, z = coords.z }
    end)
    if zone.type == 'CircleZone' then
        local distance = zone.coord and #(vector3(zone.coord.x, zone.coord.y, zone.coord.z) - vector3(position.x, position.y, position.z)) or 0
        items[#items + 1] = { type = 'button', name = ('Point central%s (%dm)'):format(distance > TOO_FAR and ' ⚠️TROP LOIN' or '', round(distance)), onSelect = setCenter }
        items[#items + 1] = { type = 'button', name = 'Rayon', rightLabel = tostring(zone.radiusX or '?') .. 'm', onSelect = askRadius('radiusX') }
    else
        items[#items + 1] = { type = 'button', name = 'Point central', onSelect = setCenter }
        items[#items + 1] = { type = 'button', name = 'Rayon X', rightLabel = tostring(zone.radiusX or '?') .. 'm', onSelect = askRadius('radiusX') }
        items[#items + 1] = { type = 'button', name = 'Rayon Y', rightLabel = tostring(zone.radiusY or '?') .. 'm', onSelect = askRadius('radiusY') }
        items[#items + 1] = { type = 'button', name = 'Rotation', onSelect = edit(function() zone.heading = GetEntityHeading(PlayerPedId()) end) }
    end
    if key == 'polyzoneTarget' then
        local reach = targetReach(zone, position)
        if reach and reach > TARGET_RADIUS then
            items[#items + 1] = warning(('⚠️ Zone ALT+Clic hors du rayon de 20m (%dm)'):format(round(reach)))
        end
    end
    local minZ, maxZ = zone.minZ or 0, zone.maxZ or 256
    if minZ > maxZ then items[#items + 1] = warning('⚠️ Hauteur minimum > Hauteur maximum') end
    if maxZ - minZ < 1 then items[#items + 1] = warning('⚠️ Distance entre les deux hauteurs < 1m') end
    if zone.coord and (maxZ < zone.coord.z or minZ > zone.coord.z) then items[#items + 1] = warning('⚠️ En dehors (1) de la hauteur min/max') end
    if maxZ < position.z or minZ > position.z then items[#items + 1] = warning('⚠️ En dehors (2) de la hauteur min/max') end
    items[#items + 1] = { type = 'button', name = 'Hauteur minimum', onSelect = edit(function() zone.minZ = here().z - ZONE_BELOW end) }
    items[#items + 1] = { type = 'button', name = 'Hauteur maximum', onSelect = edit(function() zone.maxZ = here().z + ZONE_ABOVE end) }
end

function Joqer.Admin.MarkersWithAction(action, parent)
    return buildList({ action = action }, parent)
end

local function actionMenu(id, parent)
    local menu = { title = TITLE, subtitle = 'Action du marker', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local items = {}
        for _, action in ipairs(Joqer.TriggerCallback('joqer:markers:actions') or {}) do
            local marker = Joqer.Markers.Get(id)
            local current = marker and marker.action == action.nom
            items[#items + 1] = { type = 'button', name = action.nom, rightLabel = current and '✅' or ARROW, onSelect = function()
                TriggerServerEvent('joqer:markers:setAction', id, action.nom)
                Joqer.MenuBack()
            end }
        end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

local function detailsMenu(marker, parent)
    local id = marker.markerId
    local menu = { title = TITLE, subtitle = 'Réglages de l\'action', parent = parent, items = {} }
    local function change(key, value)
        TriggerServerEvent('joqer:markers:setDetail', id, key, value)
        Wait(400)
        local current = Joqer.Markers.Get(id)
        if current then menu.items = detailsMenu(current, parent).items end
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end
    local keys = {}
    for key, value in pairs(type(marker.actionDetails) == 'table' and marker.actionDetails or {}) do
        if type(value) ~= 'table' then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local value = tostring(marker.actionDetails[key])
        menu.items[#menu.items + 1] = { type = 'button', name = key, rightLabel = value, description = 'Vide = retirer ce réglage', onSelect = async(function()
            local answer = Joqer.Input(key, nil, value)
            if answer ~= nil then change(key, answer) end
        end) }
    end
    menu.items[#menu.items + 1] = { type = 'button', name = '~g~Ajouter un réglage', description = 'Exemples : slots et poids pour un coffre, vehicleClass pour un garage, groupId pour un coffre de groupe', rightLabel = ARROW, onSelect = async(function()
        local key = Joqer.Input('Nom du réglage')
        if not key or key == '' then return end
        local value = Joqer.Input('Valeur de ' .. key)
        if value ~= nil then change(key, value) end
    end) }
    return menu
end

local function askPed(marker)
    return async(function()
        local current = type(marker.actionDetails) == 'table' and marker.actionDetails.ped or {}
        local model = Joqer.Input('Modèle du personnage (vide = retirer)', nil, current.modele or 's_m_m_highsec_01')
        if model == nil then return end
        if model ~= '' and not IsModelInCdimage(GetHashKey(model)) then return Joqer.Notify('~r~Modèle inconnu.') end
        TriggerServerEvent('joqer:markers:setPed', marker.markerId, model)
    end)
end

fillManage = function(menu)
    local marker = Joqer.Markers.Get(menu.markerId)
    local items = {}
    menu.items = items
    if not marker then return end
    local id = marker.markerId
    local groups = type(marker.allowedGroups) == 'table' and #marker.allowedGroups > 0 and table.concat(marker.allowedGroups, ', ') or nil
    items[#items + 1] = { type = 'subtitle', name = 'Informations' }
    items[#items + 1] = { type = 'button', name = 'Id du marker', rightLabel = tostring(id) }
    items[#items + 1] = { type = 'button', name = 'Nom du marker', rightLabel = marker.name or '???', onSelect = async(function()
        local name = Joqer.Input('Entrez le nom du marker', nil, marker.name)
        if name == nil then return end
        TriggerServerEvent('joqer:markers:rename', id, name)
    end) }
    items[#items + 1] = { type = 'button', name = 'Reserve au groupe', description = 'Nom ou tag du groupe, plusieurs separes par des virgules. Laisser vide pour ouvrir a tous.', rightLabel = groups or 'Tous', onSelect = async(function()
        local text = Joqer.Input('Nom ou tag du groupe (vide = tous)', nil, groups or '')
        if text == nil then return end
        TriggerServerEvent('joqer:markers:setGroups', id, text)
    end) }
    local routing = marker.position.routing
    local instance = { type = 'list', name = 'Instance', options = { 'N° ' .. tostring(routing or '?'), 'Inter-instance' }, index = routing == nil and 2 or 1 }
    instance.onChange = function(_, index)
        CreateThread(function()
            if not confirm('Voulez-vous vraiment changer l\'instanciation de ce marker ?') then
                Joqer.Notify('~o~Suppression annulée')
                instance.index = routing == nil and 2 or 1
                Joqer.RefreshMenu()
                return
            end
            TriggerServerEvent('joqer:markers:setRouting', id, index == 1 and Joqer.Markers.Routing() or nil)
        end)
    end
    instance.onSelect = async(function()
        if instance.index ~= 1 then return end
        local value = inputNumber('Entrez le n° de l\'inst')
        if value == nil then return end
        TriggerServerEvent('joqer:markers:setRouting', id, value)
    end)
    items[#items + 1] = instance
    items[#items + 1] = Joqer.Admin.WebhookItem('markers')
    local ped = type(marker.actionDetails) == 'table' and marker.actionDetails.ped
    items[#items + 1] = { type = 'button', name = ped and 'Personnage' or 'Créer un ped', description = 'Un personnage immobile à votre place, tourné comme vous', rightLabel = ped and ped.modele or ARROW, onSelect = askPed(marker) }
    items[#items + 1] = { type = 'subtitle', name = 'Propriétés du marker' }
    displayItems(marker, items)
    items[#items + 1] = { type = 'subtitle', name = 'Zone d\'interaction touche E' }
    zoneItems(marker, 'polyzone', items)
    items[#items + 1] = { type = 'subtitle', name = 'Zone d\'interaction ALT+Clic droit' }
    zoneItems(marker, 'polyzoneTarget', items)
    items[#items + 1] = { type = 'subtitle', name = 'Action du marker' }
    items[#items + 1] = { type = 'button', name = 'Id de l\'action', description = 'Ce que fait le marker. Entrée pour choisir.', rightLabel = marker.action or '-', submenu = function() return actionMenu(id, menu) end }
    items[#items + 1] = { type = 'button', name = 'Réglages de l\'action', rightLabel = ARROW, submenu = function() return detailsMenu(marker, menu) end }
    items[#items + 1] = { type = 'subtitle', name = 'Actions' }
    items[#items + 1] = { type = 'button', name = 'Se téléporter au marker', description = 'Se téléporter au marker', onSelect = function()
        TriggerServerEvent('joqer:markers:teleport', id)
    end }
    items[#items + 1] = { type = 'button', name = 'Téléporter le marker ici', description = 'Téléporter le marker sur soi', onSelect = function()
        TriggerServerEvent('joqer:markers:moveHere', id)
    end }
    items[#items + 1] = { type = 'button', name = 'Dupliquer le marker', onSelect = function()
        TriggerServerEvent('joqer:markers:duplicate', id)
    end }
    items[#items + 1] = { type = 'button', name = 'Dupliquer le marker et l\'action', onSelect = function()
        TriggerServerEvent('joqer:markers:duplicate', id)
    end }
    items[#items + 1] = { type = 'button', name = 'Supprimer (avec son contenu)', description = 'Supprime aussi le coffre du marker', onSelect = async(function()
        if not confirm('Supprimer le marker et tout ce qu\'il contient (IRREVERSIBLE) ?') then return Joqer.Notify('~o~Suppression annulée') end
        TriggerServerEvent('joqer:markers:deleteAll', id)
        Joqer.CloseMenu()
    end) }
    items[#items + 1] = { type = 'button', name = 'Supprimer (uniquement le marker)', onSelect = async(function()
        if not confirm('Voulez-vous supprimer ceci (IRREVERSIBLE) ?') then
            Joqer.Notify('~o~Suppression annulée')
            return
        end
        TriggerServerEvent('joqer:markers:delete', id)
        Joqer.CloseMenu()
    end) }
end

local QUICK_TYPES = {
    { name = 'Coffre', kind = 'chest', hint = 'Coffre partage' },
    { name = 'Coffre rapide', kind = 'fastchest', hint = 'Coffre ouvert d\'une touche' },
    { name = 'Casier personnel', kind = 'personal_chest', hint = 'Coffre propre à chaque personnage' },
    { name = 'Casiers individuels', kind = 'multi_chest', hint = 'Un casier par joueur' },
    { name = 'Frigo / nourriture', kind = 'foodchest', hint = 'Coffre a nourriture' },
    { name = 'Coffre a vêtements', kind = 'clotheschest', hint = 'Coffre pour les tenues' },
    { name = 'Vestiaire (tenues de service)', kind = 'set_clothes', hint = 'Ajoutez ensuite les tenues dans Gestion de l\'action' },
    { name = 'Magasin de vêtements', kind = 'buy_clothes', hint = 'Boutique de vêtements' },
    { name = 'Magasin d\'accessoires', kind = 'buy_accessories', hint = 'Chapeaux, lunettes, bijoux' },
    { name = 'Coiffeur', kind = 'hairdresser', hint = 'Coupe, barbe, maquillage' },
    { name = 'Tatoueur', kind = 'tattoos', hint = 'Salon de tatouage' },
    { name = 'Garage', kind = 'garage', hint = 'Le nom du marker sert de nom de garage' },
    { name = 'Réparation véhicule', kind = 'repair_vehicle', hint = 'Répare le véhicule' },
    { name = 'Customisation véhicule', kind = 'customize_vehicle', hint = 'Benny\'s / LS Customs' },
    { name = 'Banque (guichet)', kind = 'bank', hint = 'Guichet bancaire' },
    { name = 'Distributeur (ATM)', kind = 'atm', hint = 'Retrait au distributeur' },
    { name = 'Poubelle', kind = 'trash', hint = 'Détruit les objets deposes' }
}
local QUICK_SIZES = { { name = 'Petite (1 m)', radius = 1.0 }, { name = 'Normale (1.5 m)', radius = 1.5 }, { name = 'Grande (3 m)', radius = 3.0 }, { name = 'Très grande (6 m)', radius = 6.0 } }
local QUICK_GARAGE_CLASSES = { { name = 'Tous les véhicules' }, { name = 'Voitures', value = 'ground' }, { name = 'Avions et hélicoptères', value = 'air' }, { name = 'Bateaux', value = 'boat' } }
local quickForm = { type = 1, size = 2, groups = '', garageClass = 1 }

quickMenu = function(parent)
    local menu = { title = TITLE, subtitle = 'Assistant marker', parent = parent }
    local function build()
        local chosen = QUICK_TYPES[quickForm.type]
        local names, sizes, classes = {}, {}, {}
        for index, entry in ipairs(QUICK_TYPES) do names[index] = entry.name end
        for index, entry in ipairs(QUICK_SIZES) do sizes[index] = entry.name end
        for index, entry in ipairs(QUICK_GARAGE_CLASSES) do classes[index] = entry.name end
        local items = {
            { type = 'subtitle', name = '1. Que doit faire le marker ?' },
            { type = 'list', name = 'Type', description = chosen.hint, options = names, index = quickForm.type, onChange = function(_, index)
                quickForm.type = index
                menu.items = build()
                Joqer.RefreshMenu()
            end }
        }
        if chosen.kind == 'garage' then
            items[#items + 1] = { type = 'list', name = 'Parking réservé aux', description = 'Véhicules qu\'on peut sortir et ranger ici', options = classes, index = quickForm.garageClass, onChange = function(_, index)
                quickForm.garageClass = index
            end }
        end
        items[#items + 1] = { type = 'subtitle', name = '2. Nom affiche' }
        items[#items + 1] = { type = 'button', name = 'Nom', description = 'Exemple : SASP - Casiers', rightLabel = quickForm.name or chosen.name, onSelect = async(function()
            local text = Joqer.Input('Nom du marker', nil, quickForm.name or chosen.name)
            if text ~= nil and text ~= '' then quickForm.name = text end
            menu.items = build()
            Joqer.RefreshMenu()
        end) }
        items[#items + 1] = { type = 'subtitle', name = '3. Qui peut l\'utiliser ?' }
        items[#items + 1] = { type = 'button', name = 'Réservé au groupe', description = 'Nom ou tag du groupe (ex : SASP). Plusieurs : separes par des virgules. Vide = tout le monde.', rightLabel = quickForm.groups ~= '' and quickForm.groups or 'Tout le monde', onSelect = async(function()
            local text = Joqer.Input('Nom ou tag du groupe (vide = tout le monde)', nil, quickForm.groups)
            if text ~= nil then quickForm.groups = text end
            menu.items = build()
            Joqer.RefreshMenu()
        end) }
        items[#items + 1] = { type = 'subtitle', name = '4. Taille de la zone' }
        items[#items + 1] = { type = 'list', name = 'Taille', description = 'Distance a laquelle on peut l\'utiliser', options = sizes, index = quickForm.size, onChange = function(_, index)
            quickForm.size = index
        end }
        items[#items + 1] = { type = 'subtitle', name = '5. Création' }
        items[#items + 1] = { type = 'button', name = '~g~Créer le marker ici', description = 'Le marker est posé à votre position', rightLabel = ARROW, onSelect = function()
            TriggerServerEvent('joqer:markers:quick', {
                kind = chosen.kind,
                name = quickForm.name or chosen.name,
                groups = quickForm.groups,
                radius = QUICK_SIZES[quickForm.size].radius,
                vehicleClass = chosen.kind == 'garage' and QUICK_GARAGE_CLASSES[quickForm.garageClass].value or nil
            })
            quickForm.name = nil
            menu.items = build()
            Joqer.RefreshMenu()
        end }
        return items
    end
    menu.items = build()
    return menu
end

fillRoot = function(menu)
    local count = 0
    for _ in pairs(Joqer.Markers.All()) do count = count + 1 end
    local function search(title, field, parse)
        return async(function()
            local value = parse(Joqer.Input(title) or '')
            if value == nil then return end
            Joqer.OpenMenu(buildList({ [field] = value }, menu))
        end)
    end
    menu.items = {
        { type = 'button', name = 'Liste des markers', rightLabel = ARROW, submenu = function() return buildList(nil) end },
        { type = 'button', name = 'Recherche marker proches', description = 'Chercher un marker proches', rightLabel = '-', submenu = function()
            return buildList({ coords = GetEntityCoords(PlayerPedId()) })
        end },
        { type = 'button', name = 'Recherche marker par id', description = 'Chercher un marker à partir de son markerId', rightLabel = '-', onSelect = search('Entrez un id', 'markerId', tonumber) },
        { type = 'button', name = 'Recherche marker par nom', description = 'Chercher un marker à partir de son nom', rightLabel = '-', onSelect = search('Entrez un nom', 'name', function(value)
            return value ~= '' and value or nil
        end) },
        { type = 'subtitle', name = 'Création' },
        { type = 'button', name = '~g~Assistant : creer un marker simplement', description = 'Type, nom, groupe, taille : le reste est automatique', rightLabel = ARROW, submenu = function()
            return quickMenu(menu)
        end },
        { type = 'button', name = 'Créer un marker', rightLabel = ARROW, onSelect = async(function()
            local name = Joqer.Input('Entrez le nom du marker')
            if name == nil then return end
            TriggerServerEvent('joqer:markers:create', name)
        end) },
        { type = 'button', name = 'Créer un coffre', description = 'Coffre partagé, à votre position', rightLabel = ARROW, submenu = function()
            quickForm.type, quickForm.name = 1, nil
            return quickMenu(menu)
        end },
        { type = 'button', name = 'Créer un multi-coffre', description = 'Un casier par joueur, à votre position', rightLabel = ARROW, submenu = function()
            quickForm.type, quickForm.name = 4, nil
            return quickMenu(menu)
        end },
        { type = 'button', name = 'Créer une animation', rightLabel = ARROW, onSelect = async(function()
            local emote = Joqer.Input('Entrez le nom de l\'emote')
            if emote == nil then return end
            TriggerServerEvent('joqer:markers:createEmote', emote)
        end) },
        { type = 'subtitle', name = 'Infos générales' },
        { type = 'button', name = 'Nombre total de markers', description = 'Nombre de markers existant sur le serveur entier', rightLabel = tostring(count) }
    }
end

function Joqer.Admin.MarkersMenu(parent)
    local menu = { title = TITLE, subtitle = 'Markers', parent = parent }
    menu.onClose = function() if rootMenu == menu then rootMenu = nil end end
    rootMenu = menu
    fillRoot(menu)
    return menu
end

function Joqer.Admin.MarkerContext(ctx, list)
    if not ctx.hit or (ctx.entity and ctx.entity ~= 0) then return end
    local marker = Joqer.Markers.Nearest(ctx.coords, CONTEXT_RADIUS)
    if not marker then return end
    local id = marker.markerId
    local sameInstance = marker.position.routing == nil or marker.position.routing == Joqer.Markers.Routing()
    local items = {
        { type = 'button', text = 'Id : ' .. id, icon = 'id' },
        { type = 'button', text = 'Voir la page du marker' .. (sameInstance and '' or ' (Instance diff!)'), icon = 'page', onClick = function()
            Joqer.OpenMenu(buildManage(id))
        end }
    }
    if marker.action then
        items[#items + 1] = { type = 'button', text = 'Régler l\'action', icon = 'page', onClick = function() Joqer.OpenMenu(detailsMenu(marker, buildManage(id))) end }
        items[#items + 1] = { type = 'button', text = 'Markers avec la même action', icon = 'marker', onClick = function() Joqer.OpenMenu(Joqer.Admin.MarkersWithAction(marker.action)) end }
    end
    list[#list + 1] = { type = 'submenu', text = 'Marker', icon = 'marker', submenu = { items = items } }
end

AddEventHandler('joqer:markers:changed', refresh)

local function drawZone(zone)
    if type(zone) ~= 'table' or not zone.coord or not zone.type then return end
    local minZ, maxZ = zone.minZ or zone.coord.z - 1.0, zone.maxZ or zone.coord.z + 1.0
    local r, g, b = ZONE_COLOR[1], ZONE_COLOR[2], ZONE_COLOR[3]
    if zone.type == 'CircleZone' then
        local size = (zone.radiusX or 0.0) * 2
        DrawMarker(1, zone.coord.x, zone.coord.y, minZ, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, maxZ - minZ, r, g, b, 100, false, false, 2, false, nil, nil, false)
        return
    end
    local angle = math.rad(zone.heading or 0.0)
    local forward = vector2(-math.sin(angle), math.cos(angle)) * ((zone.radiusX or 0.0) / 2)
    local right = vector2(math.cos(angle), math.sin(angle)) * ((zone.radiusY or 0.0) / 2)
    local center = vector2(zone.coord.x, zone.coord.y)
    local corners = { center + forward + right, center + forward - right, center - forward - right, center - forward + right }
    for index, corner in ipairs(corners) do
        local nextCorner = corners[index % 4 + 1]
        DrawLine(corner.x, corner.y, minZ, nextCorner.x, nextCorner.y, minZ, r, g, b, 255)
        DrawLine(corner.x, corner.y, maxZ, nextCorner.x, nextCorner.y, maxZ, r, g, b, 255)
        DrawLine(corner.x, corner.y, minZ, corner.x, corner.y, maxZ, r, g, b, 255)
    end
end

CreateThread(function()
    while true do
        local marker = manageMenu and Joqer.IsMenuOpen() and Joqer.Markers.Get(manageMenu.markerId)
        if marker then
            drawZone(marker.polyzone)
            drawZone(marker.polyzoneTarget)
            Wait(0)
        else
            Wait(500)
        end
    end
end)
