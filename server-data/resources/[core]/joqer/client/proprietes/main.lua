Joqer.Proprietes = Joqer.Proprietes or {}

local Config = JoqerConfig.Proprietes
local TITLE = JoqerConfig.ServerName
local ARROW = '→→→'
local USE_CONTROL = 38
local DRAW_DISTANCE = 18.0
local GARAGE_DISTANCE = 4.0
local INSIDE_DISTANCE = 1.8
local COLORS = { mine = { 255, 46, 126 }, free = { 120, 220, 150 }, other = { 200, 200, 200 } }
local BLIP_HOME, BLIP_FREE = 40, 374

local properties = {}
local blips = {}
local inside

local function async(fn)
    return function(item) CreateThread(function() fn(item) end) end
end

local function confirm(text)
    return Joqer.Prompt({ title = 'Propriétés', description = text }) == 2
end

local function door(id, action, value)
    Joqer.CloseMenu()
    TriggerServerEvent('joqer:proprietes:door', id, action, value)
end

local function clearBlip(id)
    if blips[id] then RemoveBlip(blips[id]) end
    blips[id] = nil
end

local function setBlip(property)
    clearBlip(property.id)
    local shown = property.key or (property.free and Config.BlipsLibres)
    if not shown then return end
    local blip = AddBlipForCoord(property.entrance.x, property.entrance.y, property.entrance.z)
    SetBlipSprite(blip, property.key and BLIP_HOME or BLIP_FREE)
    SetBlipColour(blip, property.key and 8 or 2)
    SetBlipScale(blip, 0.7)
    SetBlipAsShortRange(blip, true)
    Joqer.SetBlipName(blip, property.key and property.name or 'Propriété libre')
    blips[property.id] = blip
end

RegisterNetEvent('joqer:proprietes:all', function(list)
    for id in pairs(blips) do clearBlip(id) end
    properties = {}
    for _, property in ipairs(list) do
        properties[property.id] = property
        setBlip(property)
    end
end)

RegisterNetEvent('joqer:proprietes:set', function(id, property)
    properties[id] = property
    if property then setBlip(property) else clearBlip(id) end
end)

function Joqer.Proprietes.All()
    return properties
end

function Joqer.Proprietes.Inside()
    return inside
end

RegisterNetEvent('joqer:proprietes:enter', function(id, interiorId, visit)
    local interior = Joqer.Interieurs.Get(interiorId)
    if not interior then return end
    Joqer.CloseMenu()
    Joqer.Interieurs.Teleport(interior.x, interior.y, interior.z, interior.h)
    inside = { id = id, interior = interior, visit = visit }
    if visit then Joqer.Notify('Vous visitez. La porte pour sortir est là où vous êtes entré.', nil, 6000) end
end)

RegisterNetEvent('joqer:proprietes:leave', function(at)
    inside = nil
    Joqer.CloseMenu()
    if at then Joqer.Interieurs.Teleport(at.x, at.y, at.z, at.h or 0.0) end
end)

RegisterNetEvent('joqer:proprietes:bell', function()
    PlaySoundFrontend(-1, 'DOOR_BUZZ', 'MP_PLAYER_APARTMENT', true)
end)

Joqer.RegisterClientCallback('joqer:proprietes:confirm', function(text)
    return confirm(text)
end)

local function keysMenu(property, parent)
    local menu = { title = TITLE, subtitle = 'Clés - ' .. property.name, parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    local function load()
        local items = { { type = 'button', name = '~g~Donner un double à la personne proche', rightLabel = ARROW, onSelect = async(function()
            TriggerServerEvent('joqer:proprietes:manage', property.id, 'giveKey')
            Wait(600)
            menu.load()
        end) } }
        for _, key in ipairs(Joqer.TriggerCallback('joqer:proprietes:keys', property.id) or {}) do
            items[#items + 1] = { type = 'button', name = key.name, rightLabel = '~r~Retirer', onSelect = async(function()
                TriggerServerEvent('joqer:proprietes:manage', property.id, 'takeKey', key.charId)
                Wait(600)
                menu.load()
            end) }
        end
        menu.items = items
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end
    menu.load = load
    CreateThread(load)
    return menu
end

local function manageMenu(property, parent)
    local menu = { title = TITLE, subtitle = property.name, parent = parent }
    local interior = Joqer.Interieurs.Get(property.interior)
    menu.items = {
        { type = 'button', name = 'Type', rightLabel = interior and interior.nom or '?' },
        { type = 'button', name = property.rented and 'Location' or 'Propriétaire', rightLabel = property.rented and ('%d$ / %d j'):format(property.rent, Config.LoyerJours) or 'Oui' },
        { type = 'button', name = 'Mettre le point GPS', rightLabel = ARROW, onSelect = function()
            SetNewWaypoint(property.entrance.x, property.entrance.y)
            Joqer.Notify('Point GPS placé.')
        end }
    }
    if property.owner then
        menu.items[#menu.items + 1] = { type = 'button', name = 'Clés', rightLabel = ARROW, submenu = function() return keysMenu(property, menu) end }
        if not property.rented then
            menu.items[#menu.items + 1] = { type = 'button', name = 'Céder à la personne proche', description = 'Elle doit accepter. La propriété change de propriétaire, sans paiement.', onSelect = async(function()
                if confirm(('Céder « %s » à la personne proche ?'):format(property.name)) then TriggerServerEvent('joqer:proprietes:manage', property.id, 'transfer') end
            end) }
        end
        menu.items[#menu.items + 1] = { type = 'button', name = property.rented and '~r~Arrêter la location' or '~r~Revendre', description = property.rented and 'Videz le coffre avant de partir' or ('Vous récupérez %d$. Videz le coffre avant.'):format(property.back or 0), onSelect = async(function()
            if not confirm(property.rented and 'Arrêter la location ? Le coffre ne sera plus accessible.' or 'Revendre cette propriété ? Le coffre ne sera plus accessible.') then return end
            TriggerServerEvent('joqer:proprietes:manage', property.id, 'sell')
            Joqer.CloseMenu()
        end) }
    end
    return menu
end

local function groupMenu(mode, property, groups, parent)
    local menu = { title = TITLE, subtitle = 'Pour quel groupe ?', parent = parent, items = {} }
    for index, group in ipairs(groups) do
        menu.items[index] = { type = 'button', name = group.name, rightLabel = ARROW, onSelect = async(function()
            if confirm(('Payer avec le compte de %s ?'):format(group.name)) then door(property.id, mode, group.id) end
        end) }
    end
    return menu
end

local function openDoor(id)
    local property = properties[id]
    if not property then return end
    local menu = { title = TITLE, subtitle = property.name, items = {} }
    local function add(item) menu.items[#menu.items + 1] = item end
    if property.free then
        add({ type = 'button', name = 'Visiter', rightLabel = ARROW, onSelect = function() door(id, 'visit') end })
        if property.price > 0 then
            add({ type = 'button', name = 'Acheter', description = 'Payé par votre compte bancaire principal', rightLabel = ('%d$'):format(property.price), onSelect = async(function()
                if confirm(('Acheter « %s » pour %d$ ?'):format(property.name, property.price)) then door(id, 'buy') end
            end) })
        end
        if property.rent > 0 then
            add({ type = 'button', name = 'Louer', description = ('Payé tous les %d jours par votre compte bancaire principal'):format(Config.LoyerJours), rightLabel = ('%d$ / %d j'):format(property.rent, Config.LoyerJours), onSelect = async(function()
                if confirm(('Louer « %s » pour %d$ tous les %d jours ?'):format(property.name, property.rent, Config.LoyerJours)) then door(id, 'rent') end
            end) })
        end
        local groups = Joqer.TriggerCallback('joqer:proprietes:groups') or {}
        if #groups > 0 and property.price > 0 then add({ type = 'button', name = 'Acheter pour mon groupe', rightLabel = ARROW, submenu = function() return groupMenu('buyGroup', property, groups, menu) end }) end
        if #groups > 0 and property.rent > 0 then add({ type = 'button', name = 'Louer pour mon groupe', rightLabel = ARROW, submenu = function() return groupMenu('rentGroup', property, groups, menu) end }) end
    else
        add({ type = 'button', name = 'Entrer', rightLabel = property.locked and not property.key and '🔒' or ARROW, onSelect = function() door(id, 'enter') end })
        if property.key then add({ type = 'button', name = property.locked and 'Déverrouiller la porte' or 'Verrouiller la porte', rightLabel = property.locked and '🔒' or '🔓', onSelect = function() door(id, 'lock') end }) end
        if not property.key then add({ type = 'button', name = 'Sonner', rightLabel = '🔔', onSelect = function() door(id, 'bell') end }) end
        if property.owner then add({ type = 'button', name = 'Gérer', rightLabel = ARROW, submenu = function() return manageMenu(properties[id] or property, menu) end }) end
        if not property.key and Joqer.Jobs.HasPermission('knowledge.police') then add({ type = 'button', name = '👮 Forcer la porte', description = 'Pouvoir de police, noté dans le journal', onSelect = function() door(id, 'force') end }) end
    end
    Joqer.OpenMenu(menu)
end

local function openInside()
    if not inside then return end
    local property = properties[inside.id]
    local menu = { title = TITLE, subtitle = property and property.name or 'Propriété', items = {
        { type = 'button', name = 'Sortir', rightLabel = ARROW, onSelect = function()
            Joqer.CloseMenu()
            TriggerServerEvent('joqer:proprietes:exit')
        end }
    } }
    for _, visitor in ipairs(not inside.visit and Joqer.TriggerCallback('joqer:proprietes:visitors') or {}) do
        menu.items[#menu.items + 1] = { type = 'button', name = ('Faire entrer %s'):format(visitor.name), rightLabel = '🔔', onSelect = function()
            Joqer.CloseMenu()
            TriggerServerEvent('joqer:proprietes:answer', visitor.id)
        end }
    end
    Joqer.OpenMenu(menu)
end

local function openWardrobe()
    local outfits = Joqer.TriggerCallback('joqer:proprietes:outfits')
    if not outfits then return Joqer.Notify('~r~Cette garde-robe n\'est pas à vous.') end
    local menu = { title = TITLE, subtitle = 'Garde-robe', items = {
        { type = 'button', name = '~g~Ranger la tenue portée', description = 'Enregistre une copie de ce que vous portez', rightLabel = ARROW, onSelect = async(function()
            local name = Joqer.Input('Nom de la tenue')
            if not name or name == '' then return end
            TriggerServerEvent('joqer:proprietes:outfit', 'save', name)
            Wait(500)
            openWardrobe()
        end) }
    } }
    for _, outfit in ipairs(outfits) do
        menu.items[#menu.items + 1] = { type = 'list', name = outfit.name, options = { 'Enfiler', '~r~Supprimer' }, index = 1, description = 'Vos vêtements actuels passent dans votre sac', onSelect = async(function(item)
            TriggerServerEvent('joqer:proprietes:outfit', item.index == 2 and 'delete' or 'wear', outfit.id)
            if item.index ~= 2 then return end
            Wait(500)
            openWardrobe()
        end) }
    end
    Joqer.OpenMenu(menu)
end

local function marker(coords, color)
    DrawMarker(27, coords.x, coords.y, coords.z - 0.96, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9, 0.9, 0.9, color[1], color[2], color[3], 150, false, false, 2, false, nil, nil, false)
end

local function prompt(text, run)
    if Joqer.HasFocus() or Joqer.IsMenuOpen() or Joqer.Joueur.IsDead() then return end
    Joqer.Hud.ShowHelp('~38~ ' .. text)
    if IsControlJustPressed(0, USE_CONTROL) then CreateThread(run) end
end

local function tickInside(here)
    local interior, busy = inside.interior, false
    local points = { { { interior.x, interior.y, interior.z }, 'Porte', openInside } }
    if not inside.visit then
        if interior.coffre then points[2] = { interior.coffre, 'Coffre', function() TriggerServerEvent('joqer:proprietes:chest') end } end
        if interior.garderobe then points[#points + 1] = { interior.garderobe, 'Garde-robe', openWardrobe } end
    end
    for _, point in ipairs(points) do
        local coords = vector3(point[1][1], point[1][2], point[1][3])
        local distance = #(here - coords)
        if distance < DRAW_DISTANCE then
            busy = true
            marker(coords, COLORS.mine)
            if distance < INSIDE_DISTANCE then prompt(point[2], point[3]) end
        end
    end
    return busy
end

CreateThread(function()
    while true do
        local wait = 500
        if Joqer.IsLoaded() then
            local ped = PlayerPedId()
            local here = GetEntityCoords(ped)
            if inside then
                wait = tickInside(here) and 0 or 300
            elseif Joqer.Markers.Routing() == 0 then
                local vehicle = GetVehiclePedIsIn(ped, false)
                for id, property in pairs(properties) do
                    local at = property.entrance
                    local coords = vector3(at.x, at.y, at.z)
                    local distance = #(here - coords)
                    if distance < DRAW_DISTANCE then
                        wait = 0
                        marker(coords, property.key and COLORS.mine or property.free and COLORS.free or COLORS.other)
                        if distance < Config.Distance and vehicle == 0 then prompt(property.name, function() openDoor(id) end) end
                    end
                    if property.garage and property.key then
                        local garage = vector3(property.garage.x, property.garage.y, property.garage.z)
                        local away = #(here - garage)
                        if away < DRAW_DISTANCE then
                            wait = 0
                            marker(garage, COLORS.mine)
                            if away < GARAGE_DISTANCE then prompt(vehicle ~= 0 and 'Ranger le véhicule' or 'Garage', function() TriggerServerEvent('joqer:proprietes:garage', id) end) end
                        end
                    end
                end
            end
        end
        Wait(wait)
    end
end)

local function listMenu(parent, title, filter)
    local menu = { title = TITLE, subtitle = title, parent = parent, items = {} }
    local here = GetEntityCoords(PlayerPedId())
    for _, property in pairs(properties) do
        if filter(property) then
            local distance = #(here - vector3(property.entrance.x, property.entrance.y, property.entrance.z))
            local prices = {}
            if property.free and property.price > 0 then prices[#prices + 1] = ('Achat : %d$'):format(property.price) end
            if property.free and property.rent > 0 then prices[#prices + 1] = ('Location : %d$ / %d j'):format(property.rent, Config.LoyerJours) end
            menu.items[#menu.items + 1] = {
                type = 'button', name = property.name, distance = distance, rightLabel = ('%.1f km'):format(distance / 1000), description = property.free and table.concat(prices, '\n') .. '\n\nEntrée : point GPS' or nil,
                submenu = property.key and function() return manageMenu(property, menu) end or nil,
                onSelect = not property.key and function()
                    SetNewWaypoint(property.entrance.x, property.entrance.y)
                    Joqer.Notify('Point GPS placé.')
                end or nil
            }
        end
    end
    table.sort(menu.items, function(a, b) return a.distance < b.distance end)
    if #menu.items == 0 then menu.items[1] = { type = 'button', name = 'Aucune propriété...', locked = true } end
    return menu
end

function Joqer.Proprietes.Menu()
    local menu = { title = TITLE, subtitle = 'Propriétés' }
    menu.items = {
        { type = 'button', name = 'Mes propriétés', rightLabel = ARROW, submenu = function() return listMenu(menu, 'Mes propriétés', function(property) return property.key == true end) end },
        { type = 'button', name = 'À vendre ou à louer', rightLabel = ARROW, submenu = function() return listMenu(menu, 'À vendre ou à louer', function(property) return property.free == true and (property.price > 0 or property.rent > 0) end) end }
    }
    if Joqer.Jobs.HasPermission('knowledge.estate') then
        menu.items[#menu.items + 1] = { type = 'button', name = '🏘️ Agence immobilière', description = 'Créer et gérer les propriétés de votre agence', rightLabel = ARROW, submenu = function() return Joqer.Admin.PropertiesMenu(menu, true) end }
    end
    return menu
end
