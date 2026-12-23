Joqer.Admin = Joqer.Admin or {}

local ARROW = '→→→'
local TITLE = 'Admin'
local ADMIN_OWNER = 'admin'
local LIST_LIMIT = 50
local REFRESH_MS = 1000
local CATEGORIES = { { 'clothes', 'Vêtement' }, { 'consumable', 'Consommable' }, { 'misc', 'Autre' } }

local search = nil
local viewing = nil
local mark = nil

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function staffCheck()
    if Joqer.Admin.IsStaffMode() then return true end
    Joqer.Notify('~r~Vous devez activer le mode staff')
    return false
end

local function action(name, ...)
    return Joqer.TriggerCallback('joqer:admin:inventaires:action', name, ...)
end

local function myOwner()
    local character = Joqer.PlayerData.character
    return 'character-' .. tostring(character and character.id or 0)
end

local function categoryOf(def)
    if def.clothes then return 'clothes' end
    if def.hunger or def.thirst then return 'consumable' end
    return 'misc'
end

local function slotOf(index)
    return (math.tointeger(tonumber(index)) or -1) + 1
end

local function showInventory()
    if not Joqer.Inventaire.IsOpen() then ExecuteCommand('inventaire') end
end

local function targetLayout(data)
    local items = {}
    for slot = 1, data.slots do items[slot] = 'empty' end
    for _, entry in ipairs(data.items) do
        items[entry.slot] = { item = entry.name, quantity = entry.count, vars = entry.vars }
    end
    return { type = 'inventory', owner = data.owner, title = data.owner, size = 'full', items = items, maxWeight = data.maxWeight, readOnly = data.readOnly }
end

local targetMove

local function refreshTarget(owner)
    local data = Joqer.TriggerCallback('joqer:admin:inventaires:get', owner)
    if not data or viewing ~= owner or not Joqer.Inventaire.IsOpen() then return false end
    Joqer.Inventaire.SetPanel(targetLayout(data), targetMove)
    return true
end

targetMove = function(data)
    local owner = viewing
    local moved, target = data.movedItem, data.droppedTo
    if not owner or type(moved) ~= 'table' or type(target) ~= 'table' then return false end
    local fromTarget, toTarget = moved.owner == owner, target.owner == owner
    if not fromTarget and not toTarget then return false end
    local quantity = tonumber(data.quantity)
    CreateThread(function()
        if fromTarget and target.dropType == 'case' and target.owner == myOwner() then
            action('take', owner, slotOf(moved.index), quantity)
        elseif fromTarget and target.dropType == 'drop' then
            action('remove', owner, slotOf(moved.index), quantity)
        elseif toTarget and not fromTarget and moved.owner == myOwner() then
            action('put', owner, slotOf(moved.index), quantity)
        end
        refreshTarget(owner)
    end)
    return true
end

function Joqer.Admin.OpenInventory(owner)
    if not staffCheck() then return end
    local data = Joqer.TriggerCallback('joqer:admin:inventaires:get', owner)
    if not data or data.self then return end
    viewing = owner
    Joqer.CloseMenu()
    Joqer.Inventaire.SetPanel(targetLayout(data), targetMove)
    showInventory()
    while viewing == owner do
        Wait(REFRESH_MS)
        if viewing ~= owner then break end
        if not refreshTarget(owner) then
            if viewing == owner then viewing = nil end
            break
        end
    end
end

local function openItems(filter)
    local names = {}
    for name, def in pairs(JoqerConfig.Items or {}) do
        if filter(name, def) then names[#names + 1] = name end
    end
    table.sort(names)
    local items = {}
    for index, name in ipairs(names) do items[index] = { item = name, quantity = 1 } end
    local layout = { type = 'inventory', owner = ADMIN_OWNER, title = 'Items', size = 'full', items = items }
    local function onMove(data)
        local moved, target = data.movedItem, data.droppedTo
        if type(moved) ~= 'table' or moved.owner ~= ADMIN_OWNER then return false end
        if type(target) == 'table' and target.dropType == 'case' and target.owner == myOwner() then
            local name, quantity = moved.item, tonumber(data.quantity) or 1
            CreateThread(function() action('give', name, quantity, mark) end)
        end
        Joqer.Inventaire.SetPanel(layout, onMove)
        return true
    end
    viewing = nil
    Joqer.CloseMenu()
    Joqer.Inventaire.SetPanel(layout, onMove)
    showInventory()
end

local function buildItemsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Liste des items', parent = parent }
    menu.items = {
        { type = 'button', name = 'Recherche', rightLabel = ARROW, onSelect = async(function()
            if not staffCheck() then return end
            local term = Joqer.Input('Entrez un item')
            if term == nil then return end
            term = term:lower()
            openItems(function(name, def)
                return name:find(term, 1, true) ~= nil or (def.label or ''):lower():find(term, 1, true) ~= nil
            end)
        end) },
        { type = 'checkbox', name = 'Item police', description = 'Les objets pris sont marqués matériel de police : numéro de série POL, invendables aux receleurs', checked = mark == 'police', onChange = function(_, checked)
            mark = checked and 'police' or nil
            menu.items[3].checked = false
            Joqer.RefreshMenu()
        end },
        { type = 'checkbox', name = 'Item event', description = 'Les objets pris disparaissent quand le personnage se reconnecte', checked = mark == 'event', onChange = function(_, checked)
            mark = checked and 'event' or nil
            menu.items[2].checked = false
            Joqer.RefreshMenu()
        end },
        { type = 'button', name = 'Poubelle', description = 'Ce que vous y déposez est détruit à la fermeture', rightLabel = ARROW, onSelect = async(function()
            if not staffCheck() then return end
            Joqer.CloseMenu()
            action('trash')
        end) },
        { type = 'subtitle', name = 'Catégories' }
    }
    for _, category in ipairs(CATEGORIES) do
        local key = category[1]
        menu.items[#menu.items + 1] = { type = 'button', name = category[2], onSelect = async(function()
            if not staffCheck() then return end
            openItems(function(_, def) return categoryOf(def) == key end)
        end) }
    end
    return menu
end

local function openManage(parent, entry)
    if entry.inventoryType == 'coffre' then
        Joqer.CloseMenu()
        return action('openStash', entry.owner)
    end
    Joqer.OpenMenu({ title = TITLE, subtitle = 'Gestion d\'un inventaire', parent = parent, items = {
        { type = 'subtitle', name = 'Informations' },
        { type = 'button', name = 'Type', rightLabel = entry.inventoryType },
        { type = 'button', name = 'Id', rightLabel = entry.owner },
        { type = 'button', name = 'Slot', rightLabel = tostring(entry.slots) },
        { type = 'button', name = 'Poids', rightLabel = tostring(entry.maxWeight) },
        { type = 'subtitle', name = 'Actions' },
        Joqer.Admin.WebhookItem('inventaire'),
        { type = 'button', name = 'Se téléporter à l\'inventaire', rightLabel = ARROW, onSelect = async(function()
            if staffCheck() then action('teleport', entry.owner) end
        end) },
        { type = 'button', name = 'Ouvrir l\'inventaire', rightLabel = ARROW, onSelect = async(function()
            Joqer.Admin.OpenInventory(entry.owner)
        end) }
    } })
end

local function openList(parent)
    if not staffCheck() then return end
    local list = Joqer.TriggerCallback('joqer:admin:inventaires:list', search)
    if not list then return end
    local menu = { title = TITLE, subtitle = 'Liste des inventaires', parent = parent, items = {} }
    for _, entry in ipairs(list) do
        local keep = type(search) ~= 'string' or (entry.owner:lower() .. ' ' .. entry.inventoryType:lower()):find(search:lower(), 1, true)
        if keep then
            menu.items[#menu.items + 1] = { type = 'button', name = entry.owner, description = entry.label, rightLabel = ARROW, onSelect = async(function()
                openManage(menu, entry)
            end) }
        end
    end
    if #list >= LIST_LIMIT then
        menu.items[#menu.items + 1] = { type = 'button', name = 'Et plus ...', description = 'Impossible d\'afficher plus de 50 inventaires à la fois pour l\'opti', locked = true }
    end
    Joqer.OpenMenu(menu)
end

local function itemMenu(parent, name, def)
    local menu = { title = TITLE, subtitle = 'Gestion d\'item', parent = parent }
    local function build(data)
        menu.items = {
            { type = 'subtitle', name = 'Informations' },
            { type = 'button', name = 'Nom', rightLabel = def.label or name },
            { type = 'button', name = 'Référence', rightLabel = name },
            { type = 'button', name = 'Poids', rightLabel = ('%s kg'):format(def.weight or 0) },
            { type = 'button', name = 'Illégal', rightLabel = def.illegal and 'Oui' or 'Non' },
            { type = 'button', name = 'En circulation', rightLabel = data and tostring(data.total) or '...' },
            { type = 'button', name = 'Sacs et coffres', description = 'Nombre de sacs et de coffres qui en contiennent', rightLabel = data and ('%d / %d'):format(data.bags, data.stashes) or '...' },
            { type = 'subtitle', name = 'Actions' },
            { type = 'button', name = 'Obtenir', rightLabel = ARROW, onSelect = async(function()
                if not staffCheck() then return end
                local count = tonumber(Joqer.Input('Quantité', nil, '1'))
                if count then action('give', name, math.floor(count), mark) end
            end) },
            { type = 'button', name = 'Voir où il se trouve', rightLabel = ARROW, onSelect = async(function()
                search = { item = name }
                openList(menu)
            end) },
            { type = 'button', name = '~r~Supprimer de tous les inventaires', onSelect = async(function()
                if staffCheck() and Joqer.Prompt({ title = 'Suppression d\'item', description = ('Supprimer %s de tous les inventaires ?'):format(name) }) == 2 then action('requestPurge', name) end
            end) }
        }
    end
    build()
    CreateThread(function()
        build(Joqer.TriggerCallback('joqer:admin:inventaires:item', name))
        if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end)
    return menu
end

local function itemsManageMenu(parent, term)
    local menu = { title = TITLE, subtitle = 'Gestion d\'item', parent = parent, items = {
        { type = 'button', name = 'Recherche', rightLabel = term or '🔎', onSelect = async(function()
            local value = Joqer.Input('Entrez un item')
            if value then Joqer.OpenMenu(itemsManageMenu(parent, value ~= '' and value:lower() or nil)) end
        end) }
    } }
    local names = {}
    for name, def in pairs(JoqerConfig.Items or {}) do
        if not term or name:find(term, 1, true) or (def.label or ''):lower():find(term, 1, true) then names[#names + 1] = name end
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local def = JoqerConfig.Items[name]
        menu.items[#menu.items + 1] = { type = 'button', name = def.label or name, description = name, rightLabel = ARROW, submenu = function() return itemMenu(menu, name, def) end }
    end
    return menu
end

function Joqer.Admin.BuildInventoriesMenu(parent)
    local menu = { title = TITLE, subtitle = 'Inventaire', parent = parent }
    menu.items = {
        { type = 'subtitle', name = 'Items' },
        { type = 'button', name = 'Give d\'item', rightLabel = ARROW, submenu = function() return buildItemsMenu(menu) end },
        { type = 'button', name = 'Gestion d\'item', description = 'Fiche de chaque objet, quantité en circulation', rightLabel = ARROW, submenu = function() return itemsManageMenu(menu) end },
        { type = 'subtitle', name = 'Inventaire' },
        { type = 'button', name = 'Liste des inventaires', rightLabel = ARROW, onSelect = async(function()
            search = nil
            openList(menu)
        end) },
        { type = 'button', name = 'Liste des coffres', description = 'Coffres de véhicule, de groupe, de propriété et points de coffre', rightLabel = '-', onSelect = async(function()
            local term = Joqer.Input('Plaque, groupe, marker... (vide = tous)')
            if term == nil then return end
            search = { stash = term ~= '' and term or '-' }
            openList(menu)
        end) },
        { type = 'button', name = 'Recherche inventaire par id', rightLabel = '-', onSelect = async(function()
            local owner = Joqer.Input('Entrez un nom')
            if owner == nil then return end
            search = owner
            openList(menu)
        end) },
        { type = 'button', name = 'Recherche inventaire par item', rightLabel = '-', onSelect = async(function()
            local item = Joqer.Input('Entrez un nom')
            if item == nil then return end
            search = { item = item }
            openList(menu)
        end) },
        { type = 'button', name = 'Recherche inventaire par item id', description = 'Retrouve une arme par son numéro de série', rightLabel = '-', onSelect = async(function()
            local serial = Joqer.Input('Entrez un numéro de série')
            if serial == nil or serial == '' then return end
            search = { serial = serial }
            openList(menu)
        end) },
        { type = 'button', name = 'Supprimer un item de tous les inventaires', rightLabel = '-', onSelect = async(function()
            if not staffCheck() then return end
            local item = Joqer.Input('Entrez un item')
            if item == nil then return end
            action('requestPurge', item:lower())
        end) }
    }
    return menu
end

RegisterNetEvent('joqer:admin:requestItemPurgeApproval', function(requester, item)
    local accepted = Joqer.Prompt({
        title = 'Suppression d\'item',
        description = ('%s souhaite supprimer l\'item %s de tout les inventaires'):format(requester, item)
    }) == 2
    if not accepted then return Joqer.Notify('~r~Action refusée') end
    Joqer.Notify('~g~Action acceptée')
    if Joqer.Prompt({ title = 'Confirmation suppression', description = 'Sûr de supprimer l\'item de tout les inventaires ?' }) ~= 2 then
        return Joqer.Notify('~o~Action annulée')
    end
    TriggerServerEvent('joqer:admin:inventaires:purge', item)
end)
