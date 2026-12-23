Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Persistance
local BIG_PROP = 10
local ARROW = '→→→'
local TITLE = 'Admin'
local SEARCH = '~b~Rechercher'
local CLEAR_SEARCH = '~r~Supprimer la recherche en cours'
local DELETE_CONFIRM = 'Voulez-vous supprimer ceci (IRREVERSIBLE) ?'
local DELETE_CANCELLED = '~o~Suppression annulée'
local ATTRIBUTIONS = { 'Joueur proche', 'Id de personnage', 'Soi-même' }
local PROP_SORTS = { 'ID ↑', 'ID ↓', 'Plus proche' }
local CLONES = {
    { label = 'Cloner à droite', axis = 'x', sign = 1 },
    { label = 'Cloner à gauche', axis = 'x', sign = -1 },
    { label = 'Cloner devant', axis = 'y', sign = 1 },
    { label = 'Cloner derrière', axis = 'y', sign = -1 },
    { label = 'Cloner en haut', axis = 'z', sign = 1 },
    { label = 'Cloner en bas', axis = 'z', sign = -1 }
}
local RATIOS = {}
for index = 1, 20 do RATIOS[index] = tostring(index / 10) end

local Peds = {}
local Props = {}
local spawnedPeds = {}
local spawnedProps = {}
local propBlips = {}
local bucket = 0
local active = nil
local watching = false
local state = { attribution = 1, sort = 1, ratio = 10, vehicles = {}, total = 0 }

local function run(name, ...)
    Joqer.TriggerCallback('joqer:admin:run', name, { ... })
end

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function subtitle(name)
    return { type = 'subtitle', name = name }
end

local function isOwner()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner
end

local function confirm(text, title)
    return Joqer.Prompt({ title = title, description = text }) == 2
end

local function instanceLabel(value, none)
    return (value and value ~= 0) and tostring(value) or none
end

local function watch()
    if watching then return end
    watching = true
    CreateThread(function()
        while Joqer.IsMenuOpen() and active and active.rebuild do
            Wait(Config.MenuRefreshMs)
            if Joqer.IsMenuOpen() and active and active.rebuild then
                active.rebuild()
                Joqer.RefreshMenu()
            end
        end
        watching = false
    end)
end

local function track(menu)
    menu.onClose = function() active = menu.parent end
    active = menu
    watch()
end

local function open(menu)
    menu.rebuild()
    track(menu)
    Joqer.OpenMenu(menu)
end

local function rebuild(menu)
    if active ~= menu then return end
    menu.rebuild()
    Joqer.RefreshMenu()
end

local function loadModel(hash)
    if not IsModelInCdimage(hash) then return false end
    RequestModel(hash)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(hash) do
        if GetGameTimer() > deadline then return false end
        Wait(10)
    end
    return true
end

local function loadDict(dict)
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > deadline then return false end
        Wait(10)
    end
    return true
end

local function playEmote(entity, ref)
    local emote = Joqer.Animations and Joqer.Animations.ByRef[ref:lower()]
    if not emote then return end
    if emote.scenario then
        TaskStartScenarioInPlace(entity, emote.scenario, 0, true)
    elseif emote.animDict and loadDict(emote.animDict) then
        TaskPlayAnim(entity, emote.animDict, emote.animName, 8.0, -8.0, -1, (emote.animFlags or 0) | 1, 0.0, false, false, false)
        RemoveAnimDict(emote.animDict)
    end
end

local function spawnPed(id, ped)
    local hash = GetHashKey(ped.modelName)
    if not loadModel(hash) then return end
    if Peds[id] ~= ped or spawnedPeds[id] then return SetModelAsNoLongerNeeded(hash) end
    local p = ped.position
    local entity = CreatePed(4, hash, p.x + 0.0, p.y + 0.0, p.z - 1.0, (p.w or 0.0) + 0.0, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityHeading(entity, (p.w or 0.0) + 0.0)
    FreezeEntityPosition(entity, true)
    SetEntityInvincible(entity, true)
    SetBlockingOfNonTemporaryEvents(entity, true)
    SetPedCanRagdoll(entity, false)
    local properties = ped.properties or {}
    if type(properties.skin) == 'table' and Joqer.Joueur then Joqer.Joueur.ApplySkin(entity, properties.skin) end
    if properties.alpha then SetEntityAlpha(entity, properties.alpha, false) end
    if properties.weapon then
        local weapon = GetHashKey(properties.weapon)
        GiveWeaponToPed(entity, weapon, 1, false, true)
        SetCurrentPedWeapon(entity, weapon, true)
    end
    if properties.emote then playEmote(entity, properties.emote) end
    spawnedPeds[id] = entity
end

local function spawnProp(id, prop)
    local hash = GetHashKey(prop.modelName)
    if not loadModel(hash) then return end
    if Props[id] ~= prop or spawnedProps[id] then return SetModelAsNoLongerNeeded(hash) end
    local p, r = prop.position, prop.rotation or {}
    local entity = CreateObjectNoOffset(hash, p.x + 0.0, p.y + 0.0, p.z + 0.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityRotation(entity, (r.x or 0.0) + 0.0, (r.y or 0.0) + 0.0, (r.z or 0.0) + 0.0, 2, false)
    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, not (prop.properties or {}).noCollision, true)
    spawnedProps[id] = entity
end

local function despawn(spawned, id)
    local entity = spawned[id]
    if not entity then return end
    if DoesEntityExist(entity) then DeleteEntity(entity) end
    spawned[id] = nil
end

local function inRange(data, here)
    local p = data.position
    return type(p) == 'table' and p.x ~= nil and (p.routing or 0) == bucket and #(here - vector3(p.x, p.y, p.z)) <= Config.StreamDistance
end

local function stream(list, spawned, spawn, here)
    for id in pairs(spawned) do
        if not list[id] or not inRange(list[id], here) then despawn(spawned, id) end
    end
    local pending = {}
    for id, data in pairs(list) do
        if not spawned[id] and inRange(data, here) then pending[#pending + 1] = id end
    end
    for _, id in ipairs(pending) do
        if list[id] then spawn(id, list[id]) end
    end
end

local function drawText3D(coords, text)
    SetDrawOrigin(coords.x, coords.y, coords.z, 0)
    SetTextScale(0.35, 0.35)
    SetTextFont(4)
    SetTextCentre(true)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.0, 0.0)
    ClearDrawOrigin()
end

local function isEmpty(vehicle)
    for seat = -1, GetVehicleModelNumberOfSeats(GetEntityModel(vehicle)) - 2 do
        if not IsVehicleSeatFree(vehicle, seat) then return false end
    end
    return true
end

function Joqer.Admin.CanPersistVehicle(vehicle)
    return isEmpty(vehicle) and GetEntitySpeed(vehicle) <= 1.0 and #(GetEntityCoords(vehicle) - GetEntityCoords(PlayerPedId())) <= 5.0
end

function Joqer.Admin.MakeVehiclePersistent(vehicle, asPlayer)
    if not DoesEntityExist(vehicle) then return end
    if asPlayer then
        if not isEmpty(vehicle) then return Joqer.Notify('~r~Le véhicule n\'est pas vide') end
        if GetEntitySpeed(vehicle) > 1.0 then return end
        if #(GetEntityCoords(vehicle) - GetEntityCoords(PlayerPedId())) > 5.0 then return Joqer.Notify('~r~Trop loin du véhicule...') end
    end
    if IsThisModelATrain(GetEntityModel(vehicle)) then return Joqer.Notify('~r~Impossible de rendre persistant un train') end
    local netId, model = VehToNet(vehicle), GetEntityArchetypeName(vehicle)
    CreateThread(function() run('persistxvehicle', netId, model) end)
end

local function searchLabel(term)
    if term == nil then return '🔎' end
    if type(term) == 'string' then return term end
    return '...'
end

local function closestPlayer()
    local here = GetEntityCoords(PlayerPedId())
    local best, bestDistance = nil, 3.0
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local distance = #(GetEntityCoords(GetPlayerPed(player)) - here)
            if distance < bestDistance then best, bestDistance = player, distance end
        end
    end
    return best
end

local function fetchVehicles(term)
    local result = Joqer.TriggerCallback('joqer:persistance:vehicles', term)
    if not result then return end
    state.vehicles, state.total = result.vehicles or {}, result.total or 0
end

local function vehicleEntry(vehicleId)
    for _, entry in ipairs(state.vehicles) do
        if entry.vehicleId == vehicleId then return entry end
    end
    return nil
end

local function openVehicle(parent, vehicleId)
    local menu = { title = TITLE, subtitle = 'Gestion d\'une voiture', parent = parent }
    local entry = vehicleEntry(vehicleId)
    menu.rebuild = function()
        local previous = state.vehicles
        fetchVehicles({ id = vehicleId })
        entry = vehicleEntry(vehicleId) or entry
        state.vehicles = previous
        if not entry then
            menu.items = { { type = 'button', name = 'Chargement...', locked = true } }
            return
        end
        local id = entry.vehicleId
        menu.items = {
            subtitle('Informations'),
            { type = 'button', name = 'Id du véhicule', rightLabel = tostring(id) },
            { type = 'button', name = 'Modèle', rightLabel = entry.modelName:upper() },
            { type = 'button', name = 'Plaque', rightLabel = entry.plate },
            { type = 'button', name = 'Id du personnage', rightLabel = entry.characterId and tostring(entry.characterId) or 'Aucun', onSelect = async(function()
                local value = tonumber(Joqer.Input('Id de perso'))
                if not value then return end
                run('xvehicleowner', id, 'characterId', value)
                rebuild(menu)
            end) },
            { type = 'button', name = 'Groupe lié', description = 'Tous les membres de ce groupe ont les clés', rightLabel = entry.groups or 'Aucun', onSelect = async(function()
                local value = Joqer.Input('Nom, tag ou numéro du groupe')
                if not value or value == '' then return end
                run('vehiclekeys', entry.plate, 'group', value)
                rebuild(menu)
            end) },
            { type = 'button', name = 'Instance', rightLabel = instanceLabel(entry.routing, 'Aucune') },
            subtitle('Management'),
            { type = 'button', name = 'Coffre', rightLabel = ARROW, onSelect = async(function() run('xvehicle', id, 'trunk') end) },
            { type = 'button', name = 'Boîte à gant', rightLabel = ARROW, onSelect = async(function() run('xvehicle', id, 'glovebox') end) },
            { type = 'button', name = 'Obtenir une clé', description = 'Double permanent, à votre nom', rightLabel = ARROW, onSelect = async(function() run('vehiclekeys', entry.plate, 'key') end) },
            subtitle('Actions'),
            { type = 'list', name = 'Attribuer à', options = ATTRIBUTIONS, index = state.attribution, onChange = function(_, index)
                state.attribution = index
            end, onSelect = async(function(item)
                local choice = item.index or 1
                if choice == 1 then
                    local player = closestPlayer()
                    if not player then return Joqer.Notify('~r~Personne proche') end
                    run('xvehicleowner', id, 'serverId', GetPlayerServerId(player))
                elseif choice == 2 then
                    local value = tonumber(Joqer.Input('Id du personnage'))
                    if not value or value < 0 then return end
                    run('xvehicleowner', id, 'characterId', value)
                else
                    run('xvehicleowner', id, 'serverId', GetPlayerServerId(PlayerId()))
                end
                rebuild(menu)
            end) },
            { type = 'checkbox', name = 'Bloquer la revente', description = 'Le propriétaire ne peut plus vendre ce véhicule à un joueur', checked = entry.lockedSale == true, onChange = async(function(item) run('xvehicle', id, 'sale', item.checked and '1' or '0') end) },
            { type = 'button', name = 'Se téléporter à la voiture', description = 'Se téléporter à la voiture', onSelect = async(function() run('gotoxvehicle', id) end) },
            { type = 'button', name = 'Téléporter la voiture ici', description = 'Téléporter la voiture sur soi', onSelect = async(function() run('bringxvehicle', id) end) },
            { type = 'button', name = 'Verrouiller/Déverrouiller le véhicule', onSelect = async(function() run('lockxvehicle', id) end) },
            { type = 'button', name = 'Démarrer/Eteindre le moteur', onSelect = async(function() run('enginexvehicle', id) end) },
            { type = 'button', name = 'Obtenir les clés', description = 'Jusqu\'au prochain redémarrage', onSelect = async(function() run('vehiclekeys', entry.plate, 'get') end) },
            { type = 'button', name = 'Obtenir la carte grise', onSelect = async(function() run('xvehicle', id, 'card') end) },
            { type = 'button', name = 'Obtenir la carte grise (à mon nom)', onSelect = async(function() run('xvehicle', id, 'mycard') end) },
            { type = 'button', name = 'Lier à une propriété', description = 'Range le véhicule dans le garage d\'une propriété. 0 pour l\'en retirer.', rightLabel = entry.garage and entry.garage:match('^propriete%-(%d+)$') or 'Aucune', onSelect = async(function()
                local value = tonumber(Joqer.Input('Numéro de la propriété (0 = aucune)'))
                if not value then return end
                run('xvehicle', id, 'property', math.floor(value))
                rebuild(menu)
            end) },
            { type = 'button', name = '❗ Changer les serrures', description = 'Tous les doubles deviennent inutilisables', onSelect = async(function()
                if confirm('Changer les serrures de ce véhicule ?', 'Véhicule') then run('vehiclekeys', entry.plate, 'reset') end
            end) },
            { type = 'button', name = 'Dupliquer ce véhicule ici', onSelect = async(function() run('duplicatexvehicle', id) end) },
            { type = 'button', name = 'Sauvegarder le véhicule', onSelect = async(function() run('savexvehicle', id) end) },
            { type = 'button', name = 'Supprimer définitivement le véhicule', description = 'Supprime le véhicule persistant définitivement', onSelect = async(function()
                if not confirm('Supprimer ce véhicule ?', 'Véhicule') then return Joqer.Notify(DELETE_CANCELLED) end
                run('deletexvehicle', id)
                Joqer.MenuBack()
            end) }
        }
        if entry.characterId then table.insert(menu.items, 8, { type = 'button', name = 'Personnage', description = 'Fiche du propriétaire', rightLabel = ARROW, submenu = function() return Joqer.Admin.CharacterManageMenu(menu, entry.characterId) end }) end
    end
    open(menu)
end

Joqer.Admin.OpenPersistentVehicle = openVehicle

local function openVehicleList(parent)
    local menu = { title = TITLE, subtitle = 'Liste des voitures', parent = parent }
    menu.rebuild = function()
        fetchVehicles(state.vehicleTerm)
        local items = {
            { type = 'button', name = state.vehicleTerm and CLEAR_SEARCH or SEARCH, rightLabel = searchLabel(state.vehicleTerm), onSelect = async(function()
                if state.vehicleTerm ~= nil then
                    state.vehicleTerm = nil
                else
                    local model = Joqer.Input('Entrez un modèle')
                    if model == nil then return end
                    state.vehicleTerm = { modelName = model }
                end
                rebuild(menu)
            end) }
        }
        table.sort(state.vehicles, function(a, b) return a.vehicleId < b.vehicleId end)
        for _, entry in ipairs(state.vehicles) do
            local vehicleId = entry.vehicleId
            items[#items + 1] = { type = 'button', name = ('(%d) %s'):format(vehicleId, entry.modelName:upper()), rightLabel = ARROW, onSelect = async(function()
                openVehicle(menu, vehicleId)
            end) }
        end
        menu.items = items
    end
    open(menu)
end

local function searchVehicle(parent, prompt, build)
    return async(function()
        local value = Joqer.Input(prompt)
        if value == nil then return end
        state.vehicleTerm = build(value)
        openVehicleList(parent)
    end)
end

local function openVehicles(parent)
    local menu = { title = TITLE, subtitle = 'Voitures persistantes', parent = parent }
    menu.rebuild = function()
        fetchVehicles(nil)
        local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
        menu.items = {
            { type = 'button', name = 'Liste des voitures', rightLabel = ARROW, onSelect = async(function()
                state.vehicleTerm = nil
                openVehicleList(menu)
            end) },
            { type = 'button', name = 'Recherche voiture par modèle', description = 'Chercher un voiture à partir de son modèle', rightLabel = '-', onSelect = searchVehicle(menu, 'Entrez un modèle', function(value) return { modelName = value } end) },
            { type = 'button', name = 'Recherche voiture par id perso', description = 'Chercher un voiture à partir de son propriétaire', rightLabel = '-', onSelect = searchVehicle(menu, 'Entrez une n de perso', function(value) return { characterId = tonumber(value) } end) },
            { type = 'button', name = 'Recherche voiture par plaque', description = 'Chercher un voiture à partir de sa plaque', rightLabel = '-', onSelect = searchVehicle(menu, 'Entrez une plaque', function(value) return { plate = value } end) },
            { type = 'button', name = 'Recherche voiture par id', description = 'Chercher un voiture à partir de son vehicleId', rightLabel = '-', onSelect = searchVehicle(menu, 'Entrez un id', function(value) return { id = tonumber(value) } end) },
            { type = 'button', name = 'Véhicule actuel', rightLabel = '-', locked = vehicle == 0, onSelect = async(function()
                local current = GetVehiclePedIsIn(PlayerPedId(), false)
                if current == 0 then return Joqer.Notify('~r~Vous n\'êtes pas dans un véhicule') end
                local plate = GetVehicleNumberPlateText(current):match('^%s*(.-)%s*$')
                local result = Joqer.TriggerCallback('joqer:persistance:vehicles', { plate = plate })
                local found = nil
                for _, entry in ipairs(result and result.vehicles or {}) do
                    if entry.plate == plate then found = entry end
                end
                if not found then return Joqer.Notify('~r~Vous n\'êtes pas dans un véhicule persistant') end
                state.vehicleTerm = { id = found.vehicleId }
                openVehicleList(menu)
            end) },
            subtitle('Création'),
            { type = 'button', name = 'Rendre votre véhicule persistant', rightLabel = ARROW, locked = vehicle == 0 or not isOwner(), onSelect = function()
                local current = GetVehiclePedIsIn(PlayerPedId(), false)
                if current ~= 0 then Joqer.Admin.MakeVehiclePersistent(current) end
            end },
            { type = 'button', name = 'Créer un véhicule persistant', locked = not isOwner(), onSelect = async(function()
                local model = Joqer.Input('Modèle')
                if not model or model == '' then return end
                run('createxvehicle', model)
            end) },
            subtitle('Infos générales'),
            { type = 'button', name = 'Nombre total de voitures', description = 'Nombre de voiture existante sur le serveur entier', rightLabel = tostring(state.total) }
        }
    end
    open(menu)
end

local function pedMatches(ped, term)
    if type(term) == 'string' then return ped.modelName:lower():find(term:lower(), 1, true) ~= nil end
    if type(term) == 'number' then return ped.pedId == term end
    return true
end

local function openPed(parent, pedId)
    local menu = { title = TITLE, subtitle = 'Gestion d\'un ped', parent = parent }
    menu.rebuild = function()
        local ped = Peds[pedId]
        if not ped then
            menu.items = { subtitle('Informations'), { type = 'button', name = ('Ce ped n\'existe plus (n°%d)'):format(pedId), locked = true } }
            return
        end
        local properties = ped.properties or {}
        menu.items = {
            subtitle('Informations'),
            { type = 'button', name = 'PedId', rightLabel = tostring(pedId) },
            { type = 'button', name = 'Modèle', rightLabel = ped.modelName:upper() },
            { type = 'button', name = 'Personnage lié', description = 'Copie l\'apparence d\'un personnage (ID personnage, 0 = délier)', rightLabel = ped.characterId and tostring(ped.characterId) or 'Aucun(e)', onSelect = async(function()
                local charId = tonumber(Joqer.Input('ID du personnage (0 = délier)'))
                if not charId then return end
                run('pedcharacter', pedId, charId)
            end) },
            { type = 'button', name = 'Instance', rightLabel = instanceLabel(ped.position.routing, 'Aucune'), onSelect = async(function()
                local routing = tonumber(Joqer.Input('Entrez l\'ID de l\'instance'))
                if not routing or routing < 0 then return end
                run('pedinstance', pedId, routing)
            end) },
            { type = 'button', name = 'Nom', rightLabel = properties.name or 'Aucun(e)', onSelect = async(function()
                run('pedprop', pedId, 'name', Joqer.Input('Afficher un message'))
            end) },
            { type = 'button', name = 'Emote', rightLabel = properties.emote, onSelect = async(function()
                local emote = Joqer.Input('Afficher un message')
                if emote == '' then emote = nil end
                if emote and not (Joqer.Animations and Joqer.Animations.ByRef[emote:lower()]) then return end
                run('pedprop', pedId, 'emote', emote)
            end) },
            { type = 'button', name = 'Arme', rightLabel = properties.weapon or 'Aucune', onSelect = async(function()
                local weapon = Joqer.Input('Arme')
                if not weapon or weapon:lower() == 'weapon_unarmed' or weapon:lower():sub(1, 7) ~= 'weapon_' then
                    return run('pedprop', pedId, 'weapon')
                end
                run('pedprop', pedId, 'weapon', weapon:lower())
            end) },
            { type = 'slider', name = 'Transparence', value = properties.alpha and math.floor(properties.alpha / 2.55 + 0.5) or 100, min = 0, max = 100, step = 10, onChange = function(_, value)
                properties.alpha = math.floor(value * 2.55 + 0.5)
                CreateThread(function() run('pedprop', pedId, 'alpha', properties.alpha) end)
            end },
            subtitle('Actions'),
            { type = 'button', name = 'Se téléporter au ped', description = 'Se téléporter au ped', onSelect = async(function() run('pedgoto', pedId) end) },
            { type = 'button', name = 'Téléporter le ped ici', description = 'Ceci ne déplace pas le marker lié', onSelect = async(function() run('pedhere', pedId) end) },
            { type = 'button', name = 'Supprimer le ped', onSelect = async(function()
                if not confirm(DELETE_CONFIRM) then return Joqer.Notify(DELETE_CANCELLED) end
                run('deleteped', pedId)
                Joqer.MenuBack()
            end) }
        }
    end
    open(menu)
end

local function openPedList(parent)
    local menu = { title = TITLE, subtitle = 'Liste des peds', parent = parent }
    menu.rebuild = function()
        local items = {
            { type = 'button', name = state.pedTerm and CLEAR_SEARCH or SEARCH, rightLabel = searchLabel(state.pedTerm), onSelect = async(function()
                if state.pedTerm ~= nil then
                    state.pedTerm = nil
                else
                    local model = Joqer.Input('Entrez un modèle')
                    if model == nil then return end
                    state.pedTerm = model
                end
                rebuild(menu)
            end) }
        }
        local ids = {}
        for id, ped in pairs(Peds) do
            if pedMatches(ped, state.pedTerm) then ids[#ids + 1] = id end
        end
        table.sort(ids)
        for _, id in ipairs(ids) do
            items[#items + 1] = { type = 'button', name = ('(%d) %s'):format(id, Peds[id].modelName:upper()), rightLabel = ARROW, onSelect = function()
                openPed(menu, id)
            end }
        end
        menu.items = items
    end
    open(menu)
end

local function openPeds(parent)
    local menu = { title = TITLE, subtitle = 'Peds', parent = parent }
    menu.rebuild = function()
        local total, characters, creators = 0, {}, {}
        local characterCount, creatorCount = 0, 0
        for _, ped in pairs(Peds) do
            total = total + 1
            if ped.characterId and not characters[ped.characterId] then
                characters[ped.characterId] = true
                characterCount = characterCount + 1
            end
            if ped.createdBy and not creators[ped.createdBy] then
                creators[ped.createdBy] = true
                creatorCount = creatorCount + 1
            end
        end
        menu.items = {
            { type = 'button', name = 'Liste des peds', rightLabel = ARROW, onSelect = function()
                state.pedTerm = nil
                openPedList(menu)
            end },
            { type = 'button', name = 'Recherche ped par modèle', description = 'Chercher un ped à partir de son modèle', rightLabel = '-', onSelect = async(function()
                local model = Joqer.Input('Entrez un modèle')
                if model == nil then return end
                state.pedTerm = model
                openPedList(menu)
            end) },
            { type = 'button', name = 'Recherche ped par id', description = 'Chercher un ped à partir de son pedId', rightLabel = '-', onSelect = async(function()
                local id = Joqer.Input('Entrez un id')
                if id == nil then return end
                state.pedTerm = tonumber(id)
                openPedList(menu)
            end) },
            { type = 'button', name = 'Créer un ped', rightLabel = ARROW, onSelect = async(function()
                local model = Joqer.Input('Modèle')
                if not model or model == '' then return end
                run('createped', model)
                Joqer.CloseMenu()
            end) },
            subtitle('Infos générales'),
            { type = 'button', name = 'Nombre total de peds', description = 'Nombre de ped existante sur le serveur entier', rightLabel = tostring(total) },
            { type = 'button', name = 'Personnages ayant un ped', rightLabel = tostring(characterCount) },
            { type = 'button', name = 'Joueurs ayant un ped', rightLabel = tostring(creatorCount) }
        }
    end
    open(menu)
end

local function moveProp(prop, axis, delta, rotate)
    local p, r = prop.position, prop.rotation or { x = 0.0, y = 0.0, z = 0.0 }
    local position = { x = p.x, y = p.y, z = p.z }
    local rotation = { x = r.x or 0.0, y = r.y or 0.0, z = r.z or 0.0 }
    local target = rotate and rotation or position
    target[axis] = target[axis] + delta
    CreateThread(function()
        run('propmove', prop.propId, position.x, position.y, position.z, rotation.x, rotation.y, rotation.z)
    end)
end

local function openPropClone(parent, prop)
    local menu = { title = TITLE, subtitle = 'Dupliquer', parent = parent }
    menu.rebuild = function()
        local items = {}
        for _, clone in ipairs(CLONES) do
            items[#items + 1] = { type = 'button', name = clone.label, rightLabel = ARROW, onSelect = async(function()
                local entity = spawnedProps[prop.propId]
                if not entity or not DoesEntityExist(entity) then return Joqer.Notify('~r~Trop loin...') end
                local min, max = GetModelDimensions(GetEntityModel(entity))
                local offset = { x = 0.0, y = 0.0, z = 0.0 }
                offset[clone.axis] = (max[clone.axis] - min[clone.axis]) * clone.sign
                local coords = GetOffsetFromEntityInWorldCoords(entity, offset.x, offset.y, offset.z)
                run('propduplicate', prop.propId, coords.x, coords.y, coords.z)
            end) }
        end
        menu.items = items
    end
    open(menu)
end

local function openProp(parent, propId)
    local menu = { title = TITLE, subtitle = 'Gestion d\'un prop', parent = parent }
    menu.rebuild = function()
        local prop = Props[propId]
        if not prop then
            menu.items = { { type = 'button', name = 'Chargement......', locked = true } }
            return
        end
        local ratio = state.ratio / 10
        local items = {
            subtitle('Informations'),
            { type = 'button', name = 'PropId', rightLabel = tostring(propId) },
            { type = 'button', name = 'Modèle', rightLabel = prop.modelName:upper(), onSelect = async(function()
                local model = Joqer.Input('Nouveau modèle', nil, prop.modelName)
                if not model or model == prop.modelName then return end
                local hash = GetHashKey(model)
                if not (IsModelValid(hash) and IsModelInCdimage(hash)) then
                    return Joqer.Notify('~r~Modèle invalide (ceci arrive également si le modèle est lié à une zone spécifique de la map)')
                end
                run('propmodel', propId, model)
            end) },
            { type = 'button', name = 'Personnage lié', rightLabel = prop.characterId and tostring(prop.characterId) or 'Aucun(e)' },
            { type = 'button', name = 'Instance', rightLabel = instanceLabel(prop.position.routing, 'Aucun(e)') },
            subtitle('Actions'),
            { type = 'checkbox', name = 'Désactiver les collisions', checked = (prop.properties or {}).noCollision == true, onChange = function(_, checked)
                CreateThread(function() run('propcollision', propId, checked and 1 or 0) end)
            end },
            { type = 'button', name = 'Déplacer au clavier', description = 'Flèches, hauteur et rotation, avec aperçu', rightLabel = '→', onSelect = async(function()
                local entity = spawnedProps[propId]
                if not entity or not DoesEntityExist(entity) then return Joqer.Notify('~r~Trop loin...') end
                Joqer.CloseMenu()
                local at, rotation = Joqer.Objets.Edit(entity)
                if at then run('propmove', propId, at.x, at.y, at.z, rotation.x, rotation.y, rotation.z) end
            end) },
            { type = 'button', name = 'Dupliquer', rightLabel = '→', onSelect = function() openPropClone(menu, prop) end },
            { type = 'button', name = 'Se téléporter au prop', description = 'Se téléporter au prop', onSelect = async(function() run('propgoto', propId) end) },
            { type = 'button', name = 'Supprimer', onSelect = async(function()
                if not confirm(DELETE_CONFIRM) then return Joqer.Notify(DELETE_CANCELLED) end
                run('deleteprop', propId)
                Joqer.MenuBack()
            end) },
            subtitle('Coordonnées'),
            { type = 'list', name = 'Ratio', options = RATIOS, index = state.ratio, onChange = function(_, index) state.ratio = index end }
        }
        local function axes(source, rotate)
            for _, axis in ipairs({ 'x', 'y', 'z' }) do
                items[#items + 1] = { type = 'list', name = axis:upper(), options = { '', ('%.3f'):format(source[axis] or 0.0), '' }, index = 2, onChange = function(item, index)
                    item.index = 2
                    moveProp(prop, axis, index == 1 and -ratio or ratio, rotate)
                end }
            end
        end
        axes(prop.position, false)
        items[#items + 1] = subtitle('Rotation')
        axes(prop.rotation or {}, true)
        menu.items = items
    end
    open(menu)
end

local function propMatches(prop, term)
    if term == nil then return true end
    term = tostring(term):lower()
    return prop.modelName:lower():find(term, 1, true) ~= nil or tostring(prop.propId):find(term, 1, true) ~= nil
end

local function openPropList(parent)
    local menu = { title = TITLE, subtitle = 'Liste des props', parent = parent }
    menu.rebuild = function()
        local items = {
            { type = 'button', name = state.propTerm and 'Supprimer la recherche en cours' or 'Rechercher', rightLabel = state.propTerm and tostring(state.propTerm) or '🔎', onSelect = async(function()
                if state.propTerm then
                    state.propTerm = nil
                else
                    local term = Joqer.Input('Entrez la recherche')
                    if term == nil then return end
                    state.propTerm = term:lower()
                end
                rebuild(menu)
            end) },
            { type = 'list', name = 'Trier par', options = PROP_SORTS, index = state.sort, onChange = function(_, index)
                state.sort = index
                menu.rebuild()
            end }
        }
        local here = GetEntityCoords(PlayerPedId())
        local ids = {}
        for id, prop in pairs(Props) do
            if (prop.position.routing or 0) == bucket and propMatches(prop, state.propTerm) then ids[#ids + 1] = id end
        end
        local function distance(id)
            local p = Props[id].position
            return #(here - vector3(p.x, p.y, p.z))
        end
        table.sort(ids, function(a, b)
            if state.sort == 3 then return distance(a) < distance(b) end
            if state.sort == 2 then return a > b end
            return a < b
        end)
        for _, id in ipairs(ids) do
            items[#items + 1] = { type = 'button', name = ('N°%s | %s'):format(id, Props[id].modelName), rightLabel = ARROW, onSelect = function()
                if IsControlPressed(0, 21) or IsDisabledControlPressed(0, 21) then
                    return CreateThread(function() run('propgoto', id) end)
                end
                openProp(menu, id)
            end }
        end
        if #ids == 0 then items[#items + 1] = { type = 'button', name = '~r~Aucun props dans cette instance...' } end
        menu.items = items
    end
    open(menu)
end

local function clearPropBlips()
    for _, blip in ipairs(propBlips) do
        RemoveBlip(blip)
    end
    propBlips = {}
end

local function openProps(parent)
    local menu = { title = TITLE, subtitle = 'Props', parent = parent }
    menu.rebuild = function()
        menu.items = {
            { type = 'button', name = 'Liste des props', rightLabel = ARROW, onSelect = function()
                state.propTerm = nil
                openPropList(menu)
            end },
            { type = 'button', name = 'Recherche prop par modèle', description = 'Chercher un prop à partir de son modèle', rightLabel = '-', onSelect = async(function()
                local model = Joqer.Input('Entrez un modèle')
                if model == nil then return end
                state.propTerm = model:lower()
                openPropList(menu)
            end) },
            { type = 'button', name = 'Recherche prop par id', description = 'Chercher un prop à partir de son propId', rightLabel = '-', onSelect = async(function()
                local id = tonumber(Joqer.Input('Entrez un id'))
                if not id then return end
                state.propTerm = id
                openPropList(menu)
            end) },
            { type = 'button', name = '📐 Gros props', description = ('Props de plus de %d m dans votre instance'):format(BIG_PROP), rightLabel = ARROW, onSelect = async(function()
                local list = { title = TITLE, subtitle = 'Gros props', parent = menu, items = {} }
                for id, prop in pairs(Props) do
                    local low, high = GetModelDimensions(GetHashKey(prop.modelName))
                    local size = #(high - low)
                    if (prop.position.routing or 0) == bucket and size >= BIG_PROP then
                        list.items[#list.items + 1] = { type = 'button', name = ('N°%s | %s'):format(id, prop.modelName), rightLabel = ('%d m'):format(math.floor(size)), size = size, onSelect = function() openProp(list, id) end }
                    end
                end
                table.sort(list.items, function(a, b) return a.size > b.size end)
                if #list.items == 0 then list.items[1] = { type = 'button', name = 'Aucun gros prop...', locked = true } end
                Joqer.OpenMenu(list)
            end) },
            { type = 'button', name = '🗑️ Supprimer les props dans un rayon', description = 'Supprime tous les props autour de toi, dans ton instance (100 m maximum)', rightLabel = '→', onSelect = async(function()
                local radius = tonumber(Joqer.Input('Rayon en metres (1 a 100)'))
                if not radius or radius <= 0 then return end
                radius = math.min(radius, Config.PropsRadiusMax)
                local center = GetEntityCoords(PlayerPedId())
                local count = 0
                for _, prop in pairs(Props) do
                    local p = prop.position
                    if (p.routing or 0) == bucket and #(center - vector3(p.x, p.y, p.z)) <= radius then count = count + 1 end
                end
                if count == 0 then return Joqer.Notify(('~o~Aucun prop dans un rayon de %d m.'):format(math.floor(radius))) end
                if not confirm(('Supprimer %d prop(s) dans un rayon de %d m ? Irreversible.'):format(count, math.floor(radius))) then return Joqer.Notify(DELETE_CANCELLED) end
                run('propsradius', radius)
            end) },
            subtitle('Infos générales'),
            { type = 'checkbox', name = 'Visualiser les props posés à l\'extérieur', rightLabel = ARROW, checked = #propBlips > 0, onChange = function()
                if #propBlips > 0 then return clearPropBlips() end
                for _, prop in pairs(Props) do
                    local p = prop.position
                    if (p.routing or 0) == 0 then
                        local blip = AddBlipForCoord(p.x + 0.0, p.y + 0.0, p.z + 0.0)
                        SetBlipColour(blip, 81)
                        SetBlipAlpha(blip, 50)
                        propBlips[#propBlips + 1] = blip
                    end
                end
            end }
        }
        if isOwner() then table.insert(menu.items, 6, { type = 'button', name = '🖼️ Textures remplaçables', description = 'Affiches et écrans remplacés par une image', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('texture', menu) end }) end
    end
    open(menu)
end

function Joqer.Admin.PersistanceMenu(parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = TITLE, parent = parent }
    menu.items = {
        { type = 'button', name = '🚓 Véhicules', description = 'Gestion des véhicules persistants', rightLabel = ARROW, onSelect = async(function() openVehicles(menu) end) },
        { type = 'button', name = '🗿 Peds', description = 'Gestion des personnages non joueurs dans le monde', rightLabel = ARROW, onSelect = function() openPeds(menu) end },
        { type = 'button', name = '🏈 Props', description = 'Gestion des objets posés dans le monde', rightLabel = ARROW, onSelect = function() openProps(menu) end },
        { type = 'button', name = '🌱 Récoltables', description = 'Points de récolte, transformation, vente et blanchiment', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('recolte', menu) end },
        { type = 'button', name = '🙊 Animaux', description = 'Groupes d\'animaux dans une zone', rightLabel = ARROW, submenu = function() return Joqer.Admin.ElementsMenu('animal', menu) end }
    }
    track(menu)
    return menu
end

RegisterNetEvent('joqer:persistance:sync', function(peds, props)
    for id in pairs(spawnedPeds) do despawn(spawnedPeds, id) end
    for id in pairs(spawnedProps) do despawn(spawnedProps, id) end
    Peds, Props = peds or {}, props or {}
    if active and active.rebuild then rebuild(active) end
end)

RegisterNetEvent('joqer:persistance:ped', function(id, ped)
    Peds[id] = ped
    despawn(spawnedPeds, id)
    if active and active.rebuild then rebuild(active) end
end)

RegisterNetEvent('joqer:persistance:prop', function(id, prop)
    Props[id] = prop
    despawn(spawnedProps, id)
    if active and active.rebuild then rebuild(active) end
end)

RegisterNetEvent('joqer:persistance:engine', function(netId)
    local vehicle = NetToVeh(netId)
    if vehicle == 0 then return end
    SetVehicleEngineOn(vehicle, not GetIsVehicleEngineRunning(vehicle), false, true)
end)

CreateThread(function()
    local nextBucket = 0
    while true do
        Wait(Config.StreamTickMs)
        if Joqer.IsLoaded() then
            if GetGameTimer() >= nextBucket then
                bucket = Joqer.TriggerCallback('joqer:persistance:bucket') or bucket
                nextBucket = GetGameTimer() + Config.BucketRefreshMs
            end
            local here = GetEntityCoords(PlayerPedId())
            stream(Peds, spawnedPeds, spawnPed, here)
            stream(Props, spawnedProps, spawnProp, here)
        end
    end
end)

CreateThread(function()
    while true do
        local drawn = false
        local here = GetEntityCoords(PlayerPedId())
        for id, entity in pairs(spawnedPeds) do
            local ped = Peds[id]
            local name = ped and ped.properties and ped.properties.name
            if name and DoesEntityExist(entity) then
                local coords = GetEntityCoords(entity)
                if #(here - coords) < Config.NameDistance and HasEntityClearLosToEntity(PlayerPedId(), entity, 17) then
                    drawText3D(coords + vector3(0.0, 0.0, 1.0), name)
                    drawn = true
                end
            end
        end
        Wait(drawn and 0 or 500)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(spawnedPeds) do despawn(spawnedPeds, id) end
    for id in pairs(spawnedProps) do despawn(spawnedProps, id) end
    clearPropBlips()
end)
