Joqer.Admin = Joqer.Admin or {}

local ARROW = '→→→'
local TITLE = 'Admin'
local NEARBY_DISTANCE = 10.0

local function closestVehicle()
    local here = GetEntityCoords(PlayerPedId())
    local closest, best = 0, NEARBY_DISTANCE
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        local distance = #(GetEntityCoords(vehicle) - here)
        if distance < best then closest, best = vehicle, distance end
    end
    return closest
end

local function buildManageItems(entry, menu)
    local items = {
        { type = 'subtitle', name = 'Informations' },
        { type = 'button', name = 'Id', rightLabel = tostring(entry.id) },
        { type = 'button', name = 'License', rightLabel = entry.owner },
        { type = 'button', name = 'Nom', rightLabel = entry.name, onSelect = function()
            CreateThread(function()
                local name = Joqer.Input('Entrez un nom')
                if name == nil then return end
                TriggerServerEvent('joqer:vehicules:renamePropSet', entry.id, name)
                entry.name = name
                buildManageItems(entry, menu)
                Joqer.RefreshMenu()
            end)
        end },
        { type = 'button', name = 'Modèle', rightLabel = entry.modelName },
        { type = 'subtitle', name = 'Props' }
    }
    for _, prop in ipairs(entry.props or {}) do
        items[#items + 1] = { type = 'button', name = prop.model }
    end
    local actions = {
        { type = 'subtitle', name = 'Actions' },
        { type = 'checkbox', name = 'Valider', checked = entry.validated, onChange = function(_, checked)
            entry.validated = checked == true
            TriggerServerEvent('joqer:vehicules:validatePropSet', entry.id, entry.validated)
        end },
        { type = 'button', name = 'Copier vers un autre modèle', rightLabel = ARROW, onSelect = function()
            CreateThread(function()
                local model = Joqer.Input('Entrez un modele')
                if model == nil then return end
                TriggerServerEvent('joqer:vehicules:copyPropSet', entry.id, model)
            end)
        end },
        { type = 'button', name = 'Appliquer sur ce véhicule', rightLabel = ARROW, onSelect = function()
            TriggerServerEvent('joqer:vehicules:applyPropSet', entry.id, NetworkGetNetworkIdFromEntity(GetVehiclePedIsIn(PlayerPedId(), false)))
        end },
        { type = 'button', name = 'Appliquer sur le véh proche', rightLabel = ARROW, onSelect = function()
            TriggerServerEvent('joqer:vehicules:applyPropSet', entry.id, NetworkGetNetworkIdFromEntity(closestVehicle()))
        end },
        { type = 'button', name = 'Tester rapidement', rightLabel = ARROW, onSelect = function()
            TriggerServerEvent('joqer:vehicules:testPropSet', entry.id)
        end },
        { type = 'button', name = 'Supprimer', rightLabel = ARROW, onSelect = function()
            CreateThread(function()
                if Joqer.Prompt({ title = 'VehiclesPropSet', description = 'Supprimer ce vehiclespropset ?' }) ~= 2 then
                    return Joqer.Notify('~o~Suppression annulée')
                end
                TriggerServerEvent('joqer:vehicules:deletePropSet', entry.id)
                Joqer.CloseMenu()
            end)
        end }
    }
    for _, item in ipairs(actions) do items[#items + 1] = item end
    menu.items = items
end

local function openList(parent, filter)
    local sets = Joqer.TriggerCallback('joqer:vehicules:propSets') or {}
    table.sort(sets, function(a, b) return a.id < b.id end)
    local menu = { title = TITLE, subtitle = 'Liste des vehiclespropsets', parent = parent, items = {} }
    for _, entry in ipairs(sets) do
        local visible = true
        if type(filter) == 'string' then
            visible = entry.modelName:lower():find(filter:lower(), 1, true) ~= nil
        elseif type(filter) == 'number' then
            visible = entry.id == filter
        elseif filter == false then
            visible = not entry.validated
        end
        if visible then
            menu.items[#menu.items + 1] = {
                type = 'button',
                name = ('%s(%d) %s'):format(entry.validated and '✅' or '❌', entry.id, entry.name),
                rightLabel = ARROW,
                submenu = function()
                    local manage = { title = TITLE, subtitle = 'Gestion d\'une vehiclespropset', parent = menu }
                    buildManageItems(entry, manage)
                    return manage
                end
            }
        end
    end
    Joqer.OpenMenu(menu)
end

local function buildPropSetsMenu()
    local menu = { title = TITLE, subtitle = 'VehiclesPropSets' }
    local function search(prompt, convert)
        return function()
            CreateThread(function()
                if not prompt then return openList(menu, nil) end
                local text = Joqer.Input(prompt)
                if text == nil then return end
                openList(menu, convert(text))
            end)
        end
    end
    menu.items = {
        { type = 'button', name = 'Liste des VehiclesPropSets', rightLabel = ARROW, onSelect = search(nil) },
        { type = 'button', name = 'Recherche par id', rightLabel = '-', onSelect = search('Entrez un id', tonumber) },
        { type = 'button', name = 'Recherche par modèle', rightLabel = '-', onSelect = search('Entrez un id', tostring) },
        { type = 'button', name = 'Voir les sets non validés', rightLabel = '-', onSelect = function()
            CreateThread(function() openList(menu, false) end)
        end }
    }
    return menu
end

function Joqer.Admin.OpenPendingPropSets(parent)
    openList(parent, false)
end

function Joqer.Admin.BuildAdvancedMenu(parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = TITLE, parent = parent }
    menu.items = {
        { type = 'button', name = '🌪️ Tornades', rightLabel = ARROW, submenu = function() return Joqer.Admin.TornadoMenu(menu) end },
        { type = 'button', name = '👚 Vêtements', rightLabel = ARROW, submenu = function() return Joqer.Admin.OutfitsMenu(menu) end },
        { type = 'button', name = '🏢 Intérieurs', rightLabel = ARROW, submenu = function() return Joqer.Admin.InteriorsMenu(menu) end },
        { type = 'button', name = '💣 Explosifs', rightLabel = ARROW, submenu = function() return Joqer.Admin.ExplosionsMenu(menu) end },
        { type = 'button', name = '💡 Lumières', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('lumiere', menu) end },
        { type = 'button', name = '💬 Textes 3D', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('texte', menu) end },
        { type = 'button', name = '🚙 Objets de véhicule', rightLabel = ARROW, submenu = buildPropSetsMenu },
        { type = 'button', name = '🖍️ Stickers presets', rightLabel = ARROW, submenu = function() return Joqer.Admin.PresetsMenu(menu) end },
        { type = 'button', name = '✨ Particules', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('particule', menu) end },
        { type = 'button', name = '🗺️ Maps', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('lieu', menu) end },
        { type = 'button', name = '🧑 Emotes', rightLabel = ARROW, submenu = function() return Joqer.Admin.EmotesMenu(menu, false) end },
        { type = 'button', name = '🧑 Emote Props', rightLabel = ARROW, submenu = function() return Joqer.Admin.EmotesMenu(menu, true) end },
        { type = 'button', name = '📍 Points d\'emote', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('emote', menu) end },
        { type = 'button', name = '🖍️ Textures remplaçables', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('texture', menu) end },
        { type = 'button', name = '🌱 Récoltables', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('recolte', menu) end },
        { type = 'button', name = '🙊 Animaux', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('animal', menu) end },
        { type = 'button', name = '🖼️ Grands messages', rightLabel = ARROW, submenu = function() return Joqer.Admin.MessageMenu(menu) end },
        { type = 'button', name = '🖼️ Tattoos', rightLabel = ARROW, submenu = function() return Joqer.Admin.TattoosMenu(menu) end },
        { type = 'button', name = '🚨 123Soleil', rightLabel = ARROW, submenu = function() return Joqer.Admin.SoleilMenu(menu) end },
        { type = 'button', name = '🛠️ Dev menu', rightLabel = ARROW, submenu = function() return Joqer.Admin.DevMenu(menu) end }
    }
    if Joqer.Admin.HasRank('owner') then
        table.insert(menu.items, { type = 'button', name = '🔐 Permissions staff', description = 'Rang minimum de chaque commande', rightLabel = ARROW, submenu = function() return Joqer.Admin.PermissionsMenu(menu) end })
    end
    return menu
end
