Joqer.Admin = Joqer.Admin or {}

local ARROW, TITLE = '→→→', 'Admin'
local RANKS = { 'helper', 'moderator', 'admin', 'owner' }
local RANK_LABELS = { 'Helper', 'Modérateur', 'Admin', 'Propriétaire' }
local EXPLOSIONS = {
    { 0, 'Grenade' }, { 2, 'Bombe collante' }, { 3, 'Molotov' }, { 4, 'Roquette' }, { 9, 'Réservoir' }, { 18, 'Feu d\'artillerie' },
    { 20, 'Gaz lacrymogène' }, { 22, 'Fusée éclairante' }, { 29, 'Bouffée de feu' }, { 38, 'Feu d\'artifice' }, { 59, 'Frappe orbitale' }, { 70, 'Impulsion' }
}

local function async(fn)
    return function(item) CreateThread(function() fn(item) end) end
end

local function run(name, ...)
    return Joqer.TriggerCallback('joqer:admin:run', name, { ... })
end

local function button(name, fn, extra)
    local item = { type = 'button', name = name, rightLabel = ARROW, onSelect = async(fn) }
    for key, value in pairs(extra or {}) do item[key] = value end
    return item
end

local function refresh()
    if Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
end

function Joqer.Admin.InteriorsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Intérieurs', parent = parent, items = {} }
    local off = GlobalState.InterieursCoupes or {}
    for _, interior in ipairs(JoqerConfig.Interieurs) do
        menu.items[#menu.items + 1] = { type = 'button', name = interior.nom, rightLabel = off[interior.id] and '❌' or ARROW, submenu = function()
            return { title = TITLE, subtitle = interior.nom, parent = menu, items = {
                { type = 'checkbox', name = 'Chargé', description = 'Décoché : l\'intérieur est retiré de la carte pour tout le monde', checked = off[interior.id] == nil, onChange = function(_, checked)
                    off[interior.id] = not checked and true or nil
                    CreateThread(function() run('interieur', interior.id, checked and '1' or '0') end)
                end },
                button('S\'y téléporter', function()
                    Joqer.CloseMenu()
                    Joqer.Interieurs.Teleport(interior.x + 0.0, interior.y + 0.0, interior.z + 0.0, interior.h + 0.0)
                end),
                { type = 'button', name = 'Identifiant', description = 'À donner à une propriété pour utiliser cet intérieur', rightLabel = interior.id }
            } }
        end }
    end
    return menu
end

local function aimedPoint()
    local origin, rotation = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local target = origin + vector3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)) * 150.0
    local probe = StartExpensiveSynchronousShapeTestLosProbe(origin.x, origin.y, origin.z, target.x, target.y, target.z, -1, PlayerPedId(), 4)
    local _, hit, at = GetShapeTestResult(probe)
    return (hit == 1 or hit == true) and at or target
end

RegisterNetEvent('joqer:admin:explosion', function(kind, position, harmless)
    AddExplosion(position.x, position.y, position.z, kind, harmless and 0.0 or 1.0, true, false, harmless and 0.0 or 1.0)
end)

function Joqer.Admin.ExplosionsMenu(parent)
    local harmless = true
    local menu = { title = TITLE, subtitle = 'Explosifs', parent = parent, items = {
        { type = 'checkbox', name = 'Sans dégâts', description = 'Seulement l\'effet visuel', checked = harmless, onChange = function(_, checked) harmless = checked == true end },
        { type = 'subtitle', name = 'L\'explosion part là où vous regardez' }
    } }
    for _, definition in ipairs(EXPLOSIONS) do
        menu.items[#menu.items + 1] = button(definition[2], function()
            local at = aimedPoint()
            run('explosion', definition[1], at.x, at.y, at.z, harmless and '1' or '0')
        end)
    end
    return menu
end

function Joqer.Admin.PresetsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Présélections de véhicules', parent = parent, items = {} }
    local load
    load = function()
        local items = {
            button('~g~Enregistrer le véhicule où je suis', function()
                local name = Joqer.Input('Nom de la présélection')
                if not name or name == '' then return end
                Joqer.Notify(Joqer.TriggerCallback('joqer:admin:presetSave', name) and '~g~Présélection enregistrée.' or '~r~Montez dans un véhicule d\'abord.')
                load()
            end, { description = 'Peinture, stickers, pièces et néons' })
        }
        for _, preset in ipairs(Joqer.TriggerCallback('joqer:admin:presets') or {}) do
            items[#items + 1] = button(preset.nom, function()
                local choice = Joqer.Prompt({ title = preset.nom, description = 'Appliquer cette présélection au véhicule où vous êtes ? Annuler puis « Supprimer » pour la retirer.' })
                if choice == 2 and not Joqer.TriggerCallback('joqer:admin:presetApply', preset.id) then Joqer.Notify('~r~Montez dans un véhicule d\'abord.') end
            end)
            items[#items + 1] = button('   Supprimer « ' .. preset.nom .. ' »', function()
                if Joqer.Prompt({ title = preset.nom, description = 'Supprimer cette présélection ?' }) ~= 2 then return end
                Joqer.TriggerCallback('joqer:admin:presetDelete', preset.id)
                load()
            end, { rightLabel = '❗' })
        end
        menu.items = items
        refresh()
    end
    CreateThread(load)
    menu.items[1] = { type = 'button', name = 'Chargement...', locked = true }
    return menu
end

function Joqer.Admin.EmotesMenu(parent, props)
    local menu = { title = TITLE, subtitle = props and 'Emote props' or 'Emotes', parent = parent }
    local filter = ''
    local build
    build = function()
        local off = GlobalState.EmotesCoupees or {}
        local list = {}
        for _, emote in pairs(Joqer.Animations.Emotes) do
            local text = (emote.name .. ' ' .. emote.ref):lower()
            if (not props or (type(emote.props) == 'table' and next(emote.props))) and (filter == '' or text:find(filter:lower(), 1, true)) then list[#list + 1] = emote end
        end
        table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
        local items = {
            button('Rechercher', function()
                local text = Joqer.Input('Nom de l\'animation', nil, filter)
                if text == nil then return end
                filter = text
                build()
                refresh()
            end, { rightLabel = filter ~= '' and filter or '-' }),
            { type = 'subtitle', name = ('%d animation(s) · cochée = disponible'):format(#list) }
        }
        for index, emote in ipairs(list) do
            if index > 150 then
                items[#items + 1] = { type = 'button', name = 'Affinez la recherche pour voir la suite', locked = true }
                break
            end
            items[#items + 1] = { type = 'checkbox', name = emote.name, description = ('%s · Entrée pour couper ou remettre sur tout le serveur'):format(emote.ref), checked = off[emote.ref:lower()] == nil, onChange = function(_, checked)
                CreateThread(function() run('emotecoupee', emote.ref, checked and '0' or '1') end)
            end }
        end
        menu.items = items
    end
    build()
    return menu
end

function Joqer.Admin.MessageMenu(parent)
    local title, text, seconds = JoqerConfig.ServerName, '', 8
    local menu = { title = TITLE, subtitle = 'Grand message', parent = parent }
    menu.items = {
        button('Titre', function(item)
            local value = Joqer.Input('Titre', nil, title)
            if value and value ~= '' then title, item.rightLabel = value, value refresh() end
        end, { rightLabel = title }),
        button('Texte', function(item)
            local value = Joqer.Input('Texte', nil, text)
            if value then text, item.rightLabel = value, #value > 24 and value:sub(1, 21) .. '...' or value refresh() end
        end, { rightLabel = '-' }),
        { type = 'slider', name = 'Durée (secondes)', min = 3, max = 30, step = 1, value = seconds, onChange = function(item, value) seconds = tonumber(value) or tonumber(item.value) or seconds end },
        button('Voir sur mon écran', function() TriggerEvent('joqer:evenements:bigMessage', title, text, seconds) end),
        button('~g~Envoyer à tout le serveur', function() run('grandmessage', title, text, seconds) end)
    }
    return menu
end

function Joqer.Admin.OutfitsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Vêtements', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    local load
    load = function()
        local items = {
            button('~g~Enregistrer ce que je porte', function()
                local name = Joqer.Input('Nom de la tenue')
                if not name or name == '' then return end
                TriggerServerEvent('joqer:tenues:staffSave', name)
                Wait(600)
                load()
            end),
            button('Remettre mes vêtements', function() TriggerServerEvent('joqer:tenues:staffWear') end)
        }
        for _, outfit in ipairs(Joqer.TriggerCallback('joqer:tenues:staff') or {}) do
            items[#items + 1] = { type = 'button', name = ('%d · %s'):format(outfit.id, outfit.name), rightLabel = outfit.model == 'mp_f_freemode_01' and '♀' or '♂', submenu = function()
                return { title = TITLE, subtitle = outfit.name, parent = menu, items = {
                    button('Mettre sur moi', function() TriggerServerEvent('joqer:tenues:staffWear', outfit.id) end, { description = 'Apparence provisoire, l\'inventaire ne change pas' }),
                    button('Supprimer', function()
                        if Joqer.Prompt({ title = outfit.name, description = 'Supprimer cette tenue ?' }) ~= 2 then return end
                        TriggerServerEvent('joqer:tenues:staffDelete', outfit.id)
                        Wait(400)
                        load()
                        Joqer.MenuBack()
                    end, { rightLabel = '❗' })
                } }
            end }
        end
        menu.items = items
        refresh()
    end
    CreateThread(load)
    return menu
end

function Joqer.Admin.TattoosMenu(parent)
    local count = 0
    for _, marker in pairs(Joqer.Markers.All()) do if marker.action == 'tattoos' then count = count + 1 end end
    return { title = TITLE, subtitle = 'Tatouages', parent = parent, items = {
        { type = 'button', name = 'Salons de tatouage sur la carte', rightLabel = tostring(count) },
        button('~g~Créer un salon ici', function()
            TriggerServerEvent('joqer:markers:quick', { kind = 'tattoos', name = 'Tatoueur', radius = 1.5 })
        end, { description = 'Les joueurs y paient chaque tatouage ajouté ou retiré' }),
        { type = 'button', name = 'Prix d\'un tatouage', rightLabel = JoqerConfig.Joueur.Shops.PrixTatouage .. ' $' }
    } }
end

local devOverlay = false
local function devLines()
    local ped = PlayerPedId()
    local at = GetEntityCoords(ped)
    local lines = {
        ('Position : %.2f, %.2f, %.2f · cap %.1f'):format(at.x, at.y, at.z, GetEntityHeading(ped)),
        ('Instance : %s · intérieur : %d'):format(tostring(Joqer.Markers.Routing()), GetInteriorFromEntity(ped)),
        ('Images par seconde : %d'):format(math.floor(1.0 / math.max(0.001, GetFrameTime())))
    }
    local found, entity = GetEntityPlayerIsFreeAimingAt(PlayerId())
    if found and entity ~= 0 and DoesEntityExist(entity) then
        local there = GetEntityCoords(entity)
        lines[#lines + 1] = ('Visé : %s · modèle %d · %.2f, %.2f, %.2f'):format(GetEntityArchetypeName(entity), GetEntityModel(entity), there.x, there.y, there.z)
        if NetworkGetEntityIsNetworked(entity) then lines[#lines + 1] = ('Réseau : %d'):format(NetworkGetNetworkIdFromEntity(entity)) end
    end
    return lines
end

function Joqer.Admin.DevMenu(parent)
    local function copy(format)
        return function()
            local at, heading = GetEntityCoords(PlayerPedId()), GetEntityHeading(PlayerPedId())
            Joqer.Input('À copier (Ctrl+A puis Ctrl+C)', nil, format:format(at.x, at.y, at.z, heading))
        end
    end
    return { title = TITLE, subtitle = 'Dev menu', parent = parent, items = {
        { type = 'checkbox', name = 'Afficher les informations à l\'écran', description = 'Position, instance, objet visé avec une arme', checked = devOverlay, onChange = function(_, checked)
            devOverlay = checked == true
            if not devOverlay then return end
            CreateThread(function()
                while devOverlay do
                    for index, line in ipairs(devLines()) do
                        SetTextFont(4)
                        SetTextScale(0.0, 0.38)
                        SetTextColour(255, 255, 255, 220)
                        SetTextOutline()
                        BeginTextCommandDisplayText('STRING')
                        AddTextComponentSubstringPlayerName(line)
                        EndTextCommandDisplayText(0.32, 0.02 + index * 0.024)
                    end
                    Wait(0)
                end
            end)
        end },
        button('Copier vector3', copy('vector3(%.2f, %.2f, %.2f)')),
        button('Copier vector4', copy('vector4(%.2f, %.2f, %.2f, %.2f)')),
        button('Copier x, y, z', copy('%.2f, %.2f, %.2f')),
        button('Copier en JSON', copy('{ "x": %.2f, "y": %.2f, "z": %.2f, "h": %.2f }')),
        button('Numéro d\'un modèle', function()
            local name = Joqer.Input('Nom du modèle')
            if name and name ~= '' then Joqer.Input('Numéro de ' .. name, nil, tostring(GetHashKey(name))) end
        end),
        button('Téléportation par coordonnées', function()
            local text = Joqer.Input('x, y, z')
            local x, y, z = tostring(text or ''):match('(%-?[%d%.]+)[^%d%-]+(%-?[%d%.]+)[^%d%-]+(%-?[%d%.]+)')
            if x then ExecuteCommand(('tp %s %s %s'):format(x, y, z)) end
        end)
    } }
end

function Joqer.Admin.PermissionsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Permissions staff', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local items = { { type = 'subtitle', name = 'Rang minimum pour chaque commande' } }
        for _, command in ipairs(Joqer.TriggerCallback('joqer:admin:permissions') or {}) do
            local index = 3
            for position, rank in ipairs(RANKS) do if rank == command.rang then index = position end end
            items[#items + 1] = { type = 'list', name = '/' .. command.nom, options = RANK_LABELS, index = index, description = command.minimum and ('Jamais en dessous de : %s'):format(command.minimum) or 'Gauche / droite pour changer, enregistré tout de suite', onChange = async(function(item)
                if Joqer.TriggerCallback('joqer:admin:setPermissionRank', command.nom, RANKS[item.index]) then
                    index = item.index
                else
                    item.index = index
                    Joqer.Notify('~r~Rang refusé pour cette commande.')
                    refresh()
                end
            end) }
        end
        menu.items = items
        refresh()
    end)
    return menu
end

function Joqer.Admin.TornadoMenu(parent)
    return { title = TITLE, subtitle = 'Tornade', parent = parent, items = {
        button('Lancer une tornade', function() run('tornade', '1') end, { description = ('Elle part de votre position, avance devant vous et dure %d minutes'):format(JoqerConfig.Evenements.Tornade.Minutes) }),
        button('Arrêter la tornade', function() run('tornade', '0') end)
    } }
end

function Joqer.Admin.SoleilMenu(parent)
    local settings, included = JoqerConfig.Evenements.Soleil, false
    return { title = TITLE, subtitle = '123 Soleil', parent = parent, items = {
        { type = 'checkbox', name = 'Je joue aussi', checked = false, onChange = function(_, checked) included = checked == true end },
        button('~g~Lancer la partie', function() run('123soleil', '1', included and '1' or '0') end, { description = ('Les joueurs à moins de %d m participent. Ligne d\'arrivée : %d m devant vous.'):format(math.floor(settings.Rayon), math.floor(settings.Longueur)) }),
        button('Arrêter la partie', function() run('123soleil', '0') end)
    } }
end

function Joqer.Admin.EventsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Événements', parent = parent }
    menu.items = {
        { type = 'subtitle', name = 'Largages' },
        button('Largage de provisions ici', function() run('largage', 'civil', 'ici') end, { description = 'Visible par tous sur la carte' }),
        button('Largage de provisions au hasard', function() run('largage', 'civil', 'hasard') end),
        button('Largage illégal ici', function() run('largage', 'illegal', 'ici') end, { description = 'Armes et drogue, la police est prévenue' }),
        button('Largage illégal au hasard', function() run('largage', 'illegal', 'hasard') end),
        button('Retirer toutes les caisses', function() run('stoplargages') end, { rightLabel = '❗' }),
        { type = 'subtitle', name = 'Animations' },
        { type = 'button', name = '🚨 123 Soleil', rightLabel = ARROW, submenu = function() return Joqer.Admin.SoleilMenu(menu) end },
        button('🎆 Feu d\'artifice ici', function() run('feudartifice') end),
        { type = 'button', name = '🌪️ Tornade', rightLabel = ARROW, submenu = function() return Joqer.Admin.TornadoMenu(menu) end },
        { type = 'button', name = '🖼️ Grand message', rightLabel = ARROW, submenu = function() return Joqer.Admin.MessageMenu(menu) end },
        { type = 'subtitle', name = 'Points posés sur la carte' },
        { type = 'button', name = '💰 Braquages', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('braquage', menu) end },
        { type = 'button', name = '🕶️ Marché noir', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('marche', menu) end },
        { type = 'button', name = '🏴 Territoires', rightLabel = ARROW, submenu = function() return Joqer.Territoires.Menu(menu) end }
    }
    CreateThread(function()
        local status = Joqer.TriggerCallback('joqer:evenements:status')
        if not status then return end
        menu.subtitle = ('Événements · %d caisse(s)%s%s'):format(status.caisses, status.tornade and ' · tornade' or '', status.soleil and ' · 123 Soleil' or '')
        refresh()
    end)
    return menu
end

function Joqer.Admin.ActionsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Actions', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local items = {}
        for _, action in ipairs(Joqer.TriggerCallback('joqer:markers:actions') or {}) do
            items[#items + 1] = { type = 'button', name = action.nom, rightLabel = ('%d marker(s)'):format(action.total), locked = action.total == 0, submenu = action.total > 0 and function()
                return Joqer.Admin.MarkersWithAction(action.nom, menu)
            end or nil }
        end
        menu.items = items
        refresh()
    end)
    return menu
end
