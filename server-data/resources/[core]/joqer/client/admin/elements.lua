Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Elements
local ARROW = '→→→'
local TITLE = 'Admin'

local function async(fn)
    return function(item) CreateThread(function() fn(item) end) end
end

local function act(action, id, a, b)
    local done = Joqer.TriggerCallback('joqer:elements:action', action, id, a, b)
    if not done then Joqer.Notify('~r~Valeur refusée.') end
    return done == true
end

local function aimEntity()
    Joqer.CloseMenu()
    while true do
        local origin, rotation = GetGameplayCamCoord(), GetGameplayCamRot(2)
        local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
        local target = origin + vector3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)) * 15.0
        local probe = StartExpensiveSynchronousShapeTestLosProbe(origin.x, origin.y, origin.z, target.x, target.y, target.z, 16, PlayerPedId(), 4)
        local _, hit, _, _, entity = GetShapeTestResult(probe)
        local valid = (hit == 1 or hit == true) and entity ~= 0 and GetEntityType(entity) == 3
        if valid then
            local at = GetEntityCoords(entity)
            DrawMarker(2, at.x, at.y, at.z + 1.4, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.25, 0.25, 0.25, 255, 46, 126, 200, true, true, 2, false, nil, nil, false)
        end
        Joqer.Hud.ShowHelp('Visez la porte · E : choisir · Retour : annuler')
        if IsControlJustPressed(0, 38) and valid then
            local at = GetEntityCoords(entity)
            return { modele = tostring(GetEntityModel(entity)), x = at.x, y = at.y, z = at.z, h = GetEntityHeading(entity) }
        end
        if IsControlJustPressed(0, 177) then return nil end
        Wait(0)
    end
end

local function buildEdit(menu, element)
    local kind = Config.Kinds[element.kind]
    local items = {
        { type = 'subtitle', name = ('N°%d'):format(element.id) },
        { type = 'button', name = 'Nom', rightLabel = element.name, onSelect = async(function()
            local name = Joqer.Input('Nom', nil, element.name)
            if name and name ~= '' and act('nom', element.id, name) then
                element.name = name
                buildEdit(menu, element)
                Joqer.RefreshMenu()
            end
        end) },
        { type = 'checkbox', name = 'Actif', checked = element.enabled, onChange = async(function(item)
            element.enabled = item.checked == true
            act('activer', element.id, element.enabled)
        end) }
    }
    for _, definition in ipairs(kind.champs) do
        local key, label, fieldType, minimum, maximum = definition[1], definition[2], definition[3], definition[5], definition[6]
        local value = element.data[key]
        local function apply(new)
            if not act('champ', element.id, key, new) then return end
            element.data[key] = new
            buildEdit(menu, element)
            Joqer.RefreshMenu()
        end
        if fieldType == 'bascule' then
            items[#items + 1] = { type = 'checkbox', name = label, checked = value == true, onChange = async(function(item) apply(item.checked == true) end) }
        elseif fieldType == 'choix' then
            local index = 1
            for position, option in ipairs(minimum) do if option == value then index = position end end
            items[#items + 1] = { type = 'list', name = label, options = minimum, index = index, onChange = async(function(item) apply(minimum[item.index or 1]) end) }
        else
            local shown = tostring(value)
            items[#items + 1] = {
                type = 'button', name = label, rightLabel = #shown > 24 and shown:sub(1, 21) .. '...' or shown,
                description = fieldType == 'nombre' and ('Entre %s et %s'):format(minimum, maximum) or shown,
                onSelect = async(function()
                    local answer = Joqer.Input(label, nil, shown)
                    if answer == nil then return end
                    if fieldType == 'nombre' then
                        answer = tonumber(answer)
                        if not answer then return Joqer.Notify('~r~Entrez un nombre.') end
                        answer = math.max(minimum, math.min(maximum, answer))
                    end
                    apply(answer)
                end)
            }
        end
    end
    local tail = {
        { type = 'subtitle', name = 'Actions' },
        { type = 'button', name = 'S\'y téléporter', rightLabel = ARROW, onSelect = async(function() act('aller', element.id) end) },
        { type = 'button', name = 'Déplacer ici', rightLabel = ARROW, onSelect = async(function() act('ici', element.id) end) },
        { type = 'button', name = 'Dupliquer ici', rightLabel = ARROW, onSelect = async(function() if act('dupliquer', element.id) then Joqer.Notify('~g~Copie créée.') end end) },
        { type = 'button', name = 'Supprimer', rightLabel = '❗', onSelect = async(function()
            if Joqer.Prompt({ title = element.name, description = 'Supprimer définitivement ?' }) ~= 2 then return end
            act('supprimer', element.id)
            if menu.parent and menu.parent.reload then menu.parent.reload() end
            Joqer.MenuBack()
        end) }
    }
    if element.kind == 'camera' then
        table.insert(tail, 2, { type = 'button', name = 'Regarder', rightLabel = ARROW, onSelect = function() Joqer.Elements.Watch(element) end })
    end
    for _, item in ipairs(tail) do items[#items + 1] = item end
    menu.items = items
end

local function editMenu(parent, element)
    local menu = { title = TITLE, subtitle = element.name, parent = parent }
    buildEdit(menu, element)
    return menu
end

function Joqer.Admin.ElementsMenu(kind, parent, extra)
    local definition = Config.Kinds[kind]
    local menu = { title = TITLE, subtitle = definition.titre, parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    menu.reload = function()
        CreateThread(function()
            local list = Joqer.TriggerCallback('joqer:elements:staffList', kind) or {}
            local items = {}
            for _, item in ipairs(extra or {}) do items[#items + 1] = item end
            items[#items + 1] = { type = 'button', name = '~g~Créer ici', rightLabel = ARROW, onSelect = async(function()
                local position, given
                if definition.viser then
                    local aimed = aimEntity()
                    if not aimed then return end
                    position, given = aimed, { modele = aimed.modele }
                end
                local name = Joqer.Input('Nom')
                if not name or name == '' then return end
                local element = Joqer.TriggerCallback('joqer:elements:create', kind, name, position, given)
                if not element then return Joqer.Notify('~r~Création refusée.') end
                menu.reload()
                Joqer.OpenMenu(editMenu(menu, element))
            end) }
            items[#items + 1] = { type = 'subtitle', name = ('%d enregistré(s)'):format(#list) }
            local here = GetEntityCoords(PlayerPedId())
            for _, element in ipairs(list) do
                items[#items + 1] = { type = 'button', name = (element.enabled and '' or '~o~') .. element.name, rightLabel = ('%d m'):format(math.floor(#(here - vector3(element.x, element.y, element.z)))), description = 'N°' .. element.id, submenu = function() return editMenu(menu, element) end }
            end
            menu.items = items
            Joqer.RefreshMenu()
        end)
    end
    menu.reload()
    return menu
end
