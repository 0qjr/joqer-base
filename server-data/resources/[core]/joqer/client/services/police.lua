Joqer.Police = {}

local Config = JoqerConfig.Police
local ARROW = '→→→'
local KIND_LABELS = { amende = 'Amende', prison = 'Prison', note = 'Note', avis = 'Avis de recherche', saisie = 'Saisie' }

local function loadingMenu(subtitle, parent, build)
    local menu = { title = JoqerConfig.ServerName, subtitle = subtitle, parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    menu.rebuild = function()
        CreateThread(function()
            local items = build()
            if #items == 0 then items[1] = { type = 'button', name = 'Aucun résultat', locked = true } end
            menu.items = items
            Joqer.RefreshMenu()
        end)
    end
    menu.rebuild()
    return menu
end

local fileMenu

local function plateMenu(plate, parent)
    local menu
    menu = loadingMenu('Plaque ' .. plate, parent, function()
        local data = Joqer.TriggerCallback('joqer:police:plate', plate)
        if not data then return { { type = 'button', name = 'Plaque inconnue', description = 'Véhicule jamais enregistré.', locked = true } } end
        return {
            { type = 'button', name = 'Modèle', rightLabel = data.model },
            { type = 'button', name = 'Propriétaire', rightLabel = data.owner, description = data.wanted and '~r~Personne recherchée' or nil, submenu = function() return fileMenu(data.charId, nil, menu) end },
            { type = 'button', name = 'Fourrière', rightLabel = data.impounded and 'Oui' or 'Non' }
        }
    end)
    return menu
end

fileMenu = function(charId, serverId, parent)
    local menu
    menu = loadingMenu('Casier judiciaire', parent, function()
        local file = Joqer.TriggerCallback('joqer:police:file', charId, serverId)
        if not file then return { { type = 'button', name = 'Personne introuvable', locked = true } } end
        local function add(kind, title)
            return function()
                CreateThread(function()
                    local text = Joqer.Input(title)
                    if text and text ~= '' and Joqer.TriggerCallback('joqer:police:addNote', file.charId, kind, text) then menu.rebuild() end
                end)
            end
        end
        local items = {
            { type = 'button', name = file.name, rightLabel = file.birthdate },
            { type = 'button', name = 'Ajouter une note', rightLabel = ARROW, onSelect = add('note', 'Texte de la note') },
            { type = 'button', name = 'Lancer un avis de recherche', rightLabel = ARROW, onSelect = add('avis', 'Motif de la recherche') },
            { type = 'subtitle', name = 'Casier' }
        }
        for _, record in ipairs(file.records) do
            local wanted = record.kind == 'avis' and record.active
            local detail = record.amount > 0 and (record.amount .. ' $') or record.minutes > 0 and (record.minutes .. ' min') or record.date
            items[#items + 1] = {
                type = 'button', name = (wanted and '~r~' or '') .. (KIND_LABELS[record.kind] or record.kind), rightLabel = detail,
                description = ('%s\n%s, %s%s'):format(record.label, record.date, record.author or 'service', wanted and '\nEntrée : lever l\'avis' or ''),
                onSelect = wanted and function()
                    CreateThread(function()
                        if Joqer.TriggerCallback('joqer:police:closeRecord', record.id) then menu.rebuild() end
                    end)
                end or nil
            }
        end
        if #file.records == 0 then items[#items + 1] = { type = 'button', name = 'Casier vierge', locked = true } end
        items[#items + 1] = { type = 'subtitle', name = 'Véhicules' }
        for _, vehicle in ipairs(file.vehicles) do items[#items + 1] = { type = 'button', name = vehicle.model, rightLabel = vehicle.plate } end
        return items
    end)
    return menu
end
Joqer.Police.FileMenu = fileMenu

function Joqer.Police.FineMenu(target, parent)
    local items = { { type = 'button', name = '~b~Amende libre', rightLabel = ARROW, onSelect = function()
        CreateThread(function()
            local reason = Joqer.Input('Motif de l\'amende')
            local amount = reason and reason ~= '' and tonumber(Joqer.Input('Montant'))
            if amount then TriggerServerEvent('joqer:police:fine', target, amount, reason) end
        end)
    end } }
    for _, fine in ipairs(Config.Amendes) do
        items[#items + 1] = { type = 'button', name = fine.nom, rightLabel = fine.montant .. ' $', description = fine.minutes and ('Prison conseillée : %d min'):format(fine.minutes) or nil, onSelect = function()
            TriggerServerEvent('joqer:police:fine', target, fine.montant, fine.nom)
        end }
    end
    return { title = JoqerConfig.ServerName, subtitle = 'Amendes', parent = parent, items = items }
end

function Joqer.Police.AskJail(target)
    CreateThread(function()
        local minutes = tonumber(Joqer.Input(('Durée en minutes (%d maximum)'):format(JoqerConfig.Prison.MinutesMax)))
        if not minutes then return end
        local reason = Joqer.Input('Motif')
        if reason and reason ~= '' then TriggerServerEvent('joqer:police:jail', target, minutes, reason) end
    end)
end

function Joqer.Police.AskImpound(vehicle)
    CreateThread(function()
        local reason = Joqer.Input('Motif de la fourrière', nil, 'Stationnement gênant')
        if not reason then return end
        local minutes = tonumber(Joqer.Input('Durée minimale en minutes', nil, '0')) or 0
        TriggerServerEvent('joqer:police:impound', VehToNet(vehicle), minutes, reason)
    end)
end

local function nearestVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then return vehicle end
    local here, best, bestDistance = GetEntityCoords(ped), nil, 6.0
    for _, candidate in ipairs(GetGamePool('CVehicle')) do
        local distance = #(GetEntityCoords(candidate) - here)
        if distance < bestDistance then best, bestDistance = candidate, distance end
    end
    return best
end

local function onNearest(fn)
    return function()
        local target = Joqer.Contraintes.Holding() or Joqer.ClosestPlayer(JoqerConfig.Contraintes.Distance + 1.0)
        if not target then return Joqer.Notify('~r~Aucune personne proche.') end
        fn(target)
    end
end

local function onVehicle(fn)
    return function()
        local vehicle = nearestVehicle()
        if not vehicle then return Joqer.Notify('~r~Aucun véhicule proche.') end
        fn(vehicle)
    end
end

local function act(action)
    return onNearest(function(target) Joqer.Contraintes.Act(action, target) end)
end

function Joqer.Police.Menu(parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Police', parent = parent }
    menu.items = {
        { type = 'subtitle', name = 'Personne proche' },
        { type = 'button', name = 'Menotter', description = 'Utilise une paire de menottes.', rightLabel = ARROW, onSelect = act('menotter') },
        { type = 'button', name = 'Démenotter', rightLabel = ARROW, onSelect = act('detacher') },
        { type = 'button', name = 'Escorter / lâcher', rightLabel = ARROW, onSelect = act('escorter') },
        { type = 'button', name = 'Mettre dans le véhicule', rightLabel = ARROW, onSelect = onVehicle(function(vehicle) TriggerServerEvent('joqer:contraintes:putInVehicle', VehToNet(vehicle)) end) },
        { type = 'button', name = 'Fouiller', rightLabel = ARROW, onSelect = act('fouiller') },
        { type = 'button', name = 'Saisir armes et objets illégaux', rightLabel = ARROW, onSelect = onNearest(function(target) TriggerServerEvent('joqer:police:seize', target) end) },
        { type = 'button', name = 'Amende', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.OpenMenu(Joqer.Police.FineMenu(target, menu)) end) },
        { type = 'button', name = 'Prison', description = 'La personne doit être menottée.', rightLabel = ARROW, onSelect = onNearest(Joqer.Police.AskJail) },
        { type = 'button', name = 'Casier de la personne', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.OpenMenu(fileMenu(nil, target, menu)) end) },
        { type = 'subtitle', name = 'Véhicule proche' },
        { type = 'button', name = 'Vérifier la plaque', rightLabel = ARROW, onSelect = onVehicle(function(vehicle) Joqer.OpenMenu(plateMenu(GetVehicleNumberPlateText(vehicle):match('^%s*(.-)%s*$'), menu)) end) },
        { type = 'button', name = 'Mettre en fourrière', rightLabel = ARROW, onSelect = onVehicle(Joqer.Police.AskImpound) },
        { type = 'subtitle', name = 'Bureau' },
        { type = 'button', name = 'Rechercher une personne', rightLabel = ARROW, onSelect = function()
            CreateThread(function()
                local term = Joqer.Input('Nom ou prénom')
                if not term or #term < 2 then return end
                local results
                results = loadingMenu('Recherche : ' .. term, menu, function()
                    local items = {}
                    for _, person in ipairs(Joqer.TriggerCallback('joqer:police:search', term) or {}) do
                        items[#items + 1] = { type = 'button', name = (person.wanted and '~r~' or '') .. person.name, rightLabel = ARROW, description = ('Né(e) le %s, %d ligne(s) au casier'):format(person.birthdate, person.records), submenu = function() return fileMenu(person.charId, nil, results) end }
                    end
                    return items
                end)
                Joqer.OpenMenu(results)
            end)
        end },
        { type = 'button', name = 'Rechercher une plaque', rightLabel = ARROW, onSelect = function()
            CreateThread(function()
                local plate = Joqer.Input('Plaque')
                if plate and plate ~= '' then Joqer.OpenMenu(plateMenu(plate:upper(), menu)) end
            end)
        end },
        { type = 'button', name = 'Avis de recherche', rightLabel = ARROW, submenu = function()
            local wanted
            wanted = loadingMenu('Avis de recherche', menu, function()
                local items = {}
                for _, record in ipairs(Joqer.TriggerCallback('joqer:police:wanted') or {}) do
                    items[#items + 1] = { type = 'button', name = record.name, rightLabel = record.date, description = record.label, submenu = function() return fileMenu(record.charId, nil, wanted) end }
                end
                return items
            end)
            return wanted
        end },
        { type = 'button', name = 'Appels en cours', rightLabel = ARROW, submenu = function() return Joqer.Dispatch.Menu('Police', menu) end },
        { type = 'button', name = 'Demander du renfort', rightLabel = ARROW, onSelect = function() Joqer.Dispatch.Backup('Police') end }
    }
    return menu
end
