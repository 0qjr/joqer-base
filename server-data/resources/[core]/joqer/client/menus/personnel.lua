local Config = JoqerConfig.Menus
local ARROW = '→→→'

local isOpen = false

local function isStaff()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.helper
end

local function closeAndRun(command)
    return function()
        Joqer.CloseMenu()
        ExecuteCommand(command)
    end
end

local function buildItems(entries)
    local items = {}
    for _, entry in ipairs(entries) do
        if not Config.Masquer[entry.id] and (not entry.visible or entry.visible()) then
            items[#items + 1] = { type = 'button', name = entry.name, rightLabel = ARROW, onSelect = entry.onSelect, submenu = entry.submenu }
        end
    end
    return items
end

local function buildVehiclesMenu()
    return {
        title = JoqerConfig.ServerName,
        subtitle = 'Véhicules',
        items = buildItems({
            { id = 'races', name = '🚘 Courses', submenu = Joqer.Vehicules.RaceMenu },
            { id = 'stopwatch', name = '⏱️ Chrono', submenu = Joqer.Vehicules.StopwatchMenu },
            { id = 'vehicle_objects', name = '🚙 Objets de véhicule', submenu = Joqer.Vehicules.PropSetsMenu }
        })
    }
end

local MAIN_ENTRIES = {
    { id = 'groups', name = '👪 Groupes', submenu = function() return Joqer.Groupes.BuildMenu() end },
    { id = 'bills', name = '🧾 Factures', submenu = function() return Joqer.Jobs.BillsMenu() end },
    { id = 'animations', name = '🚶‍♀️ Animations', submenu = function() return Joqer.Animations.BuildMenu() end },
    { id = 'animations_beta', name = 'BETA - 🚶‍♀️ Animations', onSelect = closeAndRun('animations') },
    { id = 'props', name = '🏈 Props', submenu = function() return Joqer.Objets.Menu() end },
    { id = 'business_ads', name = '📒 Annonces d\'entreprises', visible = function() return Joqer.Jobs.HasPermission('knowledge.displayads') ~= nil end, submenu = function() return Joqer.Jobs.AdsMenu() end },
    { id = 'service_take', name = '🚪 Prise de service', visible = function() return Joqer.Jobs.HasPermission('knowledge.duty') ~= nil end, submenu = function() return Joqer.Jobs.DutyMenu() end },
    { id = 'estate_agency', name = '🏘️ Propriétés', submenu = function() return Joqer.Proprietes.Menu() end },
    { id = 'police', name = '👮‍♂️ Police', visible = function() return Joqer.Jobs.HasPermission('knowledge.police') ~= nil end, submenu = function() return Joqer.Police.Menu() end },
    { id = 'medic', name = '🚑 Secours', visible = function() return Joqer.Jobs.HasPermission('knowledge.medic') ~= nil end, submenu = function() return Joqer.Medecins.Menu() end },
    { id = 'territories', name = '🏴 Territoires', visible = function() return Joqer.Territoires.Known() end, submenu = function() return Joqer.Territoires.Menu() end },
    { id = 'stop_zone', name = '🛑 Zone d\'arrêt', visible = function() return Joqer.Objets.CanStopTraffic() end, submenu = function() return Joqer.Objets.StopMenu() end },
    { id = 'vehicles', name = '🚘 Véhicule', submenu = buildVehiclesMenu },
    { id = 'vip', name = '⭐ VIP', submenu = function() return Joqer.VipMenu() end },
    { id = 'admin', name = '✨ ~h~Administration', visible = isStaff, submenu = function() return Joqer.Admin.BuildMenu() end }
}

local function openMainMenu()
    isOpen = true
    Joqer.OpenMenu({
        title = JoqerConfig.ServerName,
        subtitle = 'Menu Principal',
        items = buildItems(MAIN_ENTRIES),
        onClose = function() isOpen = false end
    })
end

RegisterCommand('menu', function()
    Joqer.Inventaire.Close()
    if Joqer.HasFocus() then return end
    if isOpen and Joqer.IsMenuOpen() then
        Joqer.CloseMenu()
        return
    end
    if not Joqer.IsLoaded() or Joqer.IsMenuOpen() then return end
    openMainMenu()
end, false)

RegisterKeyMapping('menu', 'Ouvrir le menu principal', 'keyboard', Config.MenuKey)
