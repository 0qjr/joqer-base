local Config = JoqerConfig.Menus

local OWNER = 'interaction'
local CURSOR_X, CURSOR_Y = 239, 240
local DISABLED_CONTROLS = { 1, 2, 3, 4, 5, 6, 14,15, 16, 17, 24, 25, 37, 68, 69, 70, 81, 82, 85, 91, 92, 106, 140, 141, 142, 257, 263 }
local STAFF_MODE_REQUIRED = '~r~Vous devez activer le mode staff'
local TOO_FAR = '~r~Trop loin...'
local VEHICLE_DOORS = {
    [0] = { bone = 'door_dside_f', handle = 'handle_dside_f', label = 'la portière avant gauche', icon = 'door' },
    [1] = { bone = 'door_pside_f', handle = 'handle_pside_f', label = 'la portière avant droite', icon = 'door' },
    [2] = { bone = 'door_dside_r', handle = 'handle_dside_r', label = 'la portière arrière gauche', icon = 'door' },
    [3] = { bone = 'door_pside_r', handle = 'handle_pside_r', label = 'la portière arrière droite', icon = 'door' },
    [4] = { bone = 'bonnet', center = 'engine', label = 'le capot', icon = 'door' },
    [5] = { bone = 'boot', label = 'le coffre', icon = 'trunk' }
}
local REPORT_REASONS = { 'HRP', 'Racourcis RP', 'Métagaming', 'PowerGaming', 'Harcèlement', 'Racisme', 'Refus de scène', 'NoPain', 'NoFear', 'StreamHack', 'Retour sur zone', 'Incohérence', 'Loot', 'Autre' }

local CUFFS = { { 'Menottes', 'police' }, { 'Menottes roses', 'rose' }, { 'Serflex', 'serflex' } }

local holding = false
local instantWeather = false
local rolledWindows = {}
local providers = {}

local function register(priority, build)
    providers[#providers + 1] = { priority = priority, build = build, order = #providers }
end

local function add(list, item)
    list[#list + 1] = item
    return item
end

local function button(list, text, icon, onClick)
    return add(list, { type = 'button', text = text, icon = icon, onClick = onClick })
end

local function submenu(list, text, icon, iconColor)
    return add(list, { type = 'submenu', text = text, icon = icon, iconColor = iconColor, submenu = { items = {} } }).submenu.items
end

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function rank()
    return Joqer.GroupRank(Joqer.PlayerData.group)
end

local function isStaff()
    return Joqer.Admin ~= nil and rank() >= Joqer.Groups.admin
end

local function jobCan(permission)
    return Joqer.Jobs ~= nil and Joqer.Jobs.HasPermission(permission) ~= nil
end

local function staffMode()
    if Joqer.Admin and Joqer.Admin.IsStaffMode() then return true end
    Joqer.Notify(STAFF_MODE_REQUIRED)
    return false
end

local function isNear(entity, distance, message)
    if DoesEntityExist(entity) and #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(entity)) <= distance then return true end
    Joqer.Notify(message or TOO_FAR)
    return false
end

local function control(entity)
    if NetworkHasControlOfEntity(entity) then return true end
    NetworkRequestControlOfEntity(entity)
    local deadline = GetGameTimer() + 1000
    while not NetworkHasControlOfEntity(entity) and GetGameTimer() < deadline do
        Wait(10)
        NetworkRequestControlOfEntity(entity)
    end
    return NetworkHasControlOfEntity(entity)
end

local function adminRun(name, ...)
    local args = { ... }
    CreateThread(function() Joqer.TriggerCallback('joqer:admin:run', name, args) end)
end

local function adminMenu(menu)
    if not menu.admin then menu.admin = submenu(menu.items, 'Admin', 'settings', 'admin') end
    return menu.admin
end

local function adminActions(menu)
    if not menu.actions then menu.actions = submenu(adminMenu(menu), 'Actions (Admin)', 'settings', 'admin') end
    return menu.actions
end

local function adminInfos(menu)
    if not menu.infos then menu.infos = submenu(adminMenu(menu), 'Informations (Admin)', 'info', 'admin') end
    return menu.infos
end

local function debugMenu(menu)
    if not menu.debug then
        local admin = adminMenu(menu)
        menu.debug = #admin > 0 and submenu(admin, 'Outils de debug', 'settings', 'admin') or admin
    end
    return menu.debug
end

local function seatMenu(menu, serverId)
    menu.seats = menu.seats or {}
    if not menu.seats.list then menu.seats.list = submenu(menu.items, 'Sièges', 'seat') end
    if not menu.seats[serverId] then
        local player = GetPlayerFromServerId(serverId)
        menu.seats[serverId] = submenu(menu.seats.list, player ~= -1 and GetPlayerName(player) or tostring(serverId), 'player')
    end
    return menu.seats[serverId]
end

local function staffInfo(serverId)
    for _, entry in ipairs(Joqer.TriggerCallback('joqer:admin:players') or {}) do
        if entry.id == serverId then return entry end
    end
    return nil
end

local function effect(charId, name, extra)
    return function()
        if staffMode() then adminRun('effect', charId, name, extra) end
    end
end

local function server(event, ...)
    local args = { ... }
    return function() TriggerServerEvent(event, table.unpack(args)) end
end

local function pageButtons(list, info, serverId)
    button(list, 'Voir la page du joueur', 'page', function() if staffMode() then Joqer.Admin.OpenPlayerPage(serverId) end end)
    button(list, 'Voir la page du personnage', 'page', function()
        if staffMode() then Joqer.OpenMenu(Joqer.Admin.CharacterManageMenu(nil, info.charId)) end
    end)
end

local function adminPlayerActions(list, info, withBack)
    local charId = info and info.charId
    local function run(name)
        return function()
            if not staffMode() then return end
            if not charId then return Joqer.Notify('~r~Personnage introuvable.') end
            adminRun(name, charId)
        end
    end
    button(list, 'Téléporter ici', 'teleport', run('bring'))
    if withBack then button(list, 'Back', 'teleport', run('back')) end
    button(list, 'Heal', 'heal', run('heal'))
    button(list, 'Feed', 'heal', run('feed'))
    button(list, 'Revive', 'revive', run('revive'))
    button(list, 'Spectate', 'spectate', run('spectate'))
    if withBack and charId then button(list, 'Mettre / retirer une cagoule', 'mask', effect(charId, 'hoodtoggle')) end
    if charId then button(list, 'Expulser du véhicule', 'eject', effect(charId, 'eject')) end
    if withBack and charId then
        button(list, 'Muter / démuter la voix', 'voice', function() if staffMode() then adminRun('mutevoice', charId) end end)
    end
    button(list, 'Kick', 'kick', async(function()
        if not charId then return Joqer.Notify('~r~Personnage introuvable.') end
        local reason = Joqer.Input('Entrez une raison de kick')
        if reason == nil then return end
        adminRun('kick', charId, reason)
    end))
    if not withBack then return end
    button(list, 'Ban', 'ban', async(function()
        if not charId then return Joqer.Notify('~r~Personnage introuvable.') end
        local duration = Joqer.Input('Durée du ban')
        if not duration then return end
        local reason = Joqer.Input('Raison du ban')
        if not reason then return Joqer.Notify('~r~Action annulée') end
        adminRun('ban', charId, duration, reason)
    end))
end

local function closestDoor(vehicle, position)
    local closest, closestDistance = nil, math.huge
    for index, door in pairs(VEHICLE_DOORS) do
        if GetIsDoorValid(vehicle, index) then
            local bone = GetEntityBoneIndexByName(vehicle, door.bone)
            if bone ~= -1 then
                local point = GetWorldPositionOfEntityBone(vehicle, bone)
                local extra = door.handle or door.center
                local extraBone = extra and GetEntityBoneIndexByName(vehicle, extra) or -1
                if extraBone ~= -1 then
                    local extraPoint = GetWorldPositionOfEntityBone(vehicle, extraBone)
                    point = door.handle and (point + extraPoint) / 2 or extraPoint
                end
                local distance = #(point - position)
                if distance < closestDistance then
                    closest, closestDistance = index, distance
                end
            end
        end
    end
    return closest
end

local function vehiclePlayers(vehicle)
    local list = {}
    for seat = -1, GetVehicleModelNumberOfSeats(GetEntityModel(vehicle)) - 2 do
        local ped = GetPedInVehicleSeat(vehicle, seat)
        if ped ~= 0 and IsPedAPlayer(ped) then
            list[#list + 1] = GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped))
        end
    end
    return list
end

local function isPlayerTarget(ctx)
    return ctx.type == 1 and IsPedAPlayer(ctx.entity)
end

register(0.1, function(ctx, menu)
    if ctx.type ~= 2 then return end
    local isLocked = GetVehicleDoorLockStatus(ctx.entity) == 2
    local vehicle = ctx.entity
    button(menu.items, (isLocked and 'Ouvrir' or 'Fermer') .. ' les portes', isLocked and 'unlock' or 'lock', function()
        if not Joqer.Vehicules then return end
        CreateThread(function() Joqer.TriggerCallback('joqer:vehicules:toggleLock', VehToNet(vehicle)) end)
    end)
end)

register(0.5, function(ctx, menu)
    if ctx.type ~= 2 or not isStaff() or ctx.vehicle == ctx.entity then return end
    if rank() >= Joqer.Groups.owner and Joqer.Admin.CanPersistVehicle(ctx.entity) then button(menu.items, 'Rendre persistant (joueur)', 'car', function() Joqer.Admin.MakeVehiclePersistent(ctx.entity, true) end) end
end)

register(1, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle == ctx.entity or not IsThisModelABike(ctx.model) then return end
    if #(GetEntityCoords(ctx.ped) - GetEntityCoords(ctx.entity)) > 2.0 then return end
    button(menu.items, 'Plaque: ' .. GetVehicleNumberPlateText(ctx.entity), 'registration')
end)

register(1.0, function(ctx, menu)
    if ctx.type ~= 2 or not isStaff() then return end
    for _, serverId in ipairs(vehiclePlayers(ctx.entity)) do
        local info = staffInfo(serverId)
        local list = seatMenu(menu, serverId)
        if info then
            local infos = submenu(list, 'Informations (Admin)', 'info', 'admin')
            pageButtons(list, info, serverId)
            button(infos, 'Id session: ' .. serverId, 'copy')
            button(infos, 'Id personnage: ' .. info.charId, 'copy')
            button(infos, 'Voir le Discord', 'copy', async(function()
                local details = Joqer.TriggerCallback('joqer:admin:playerInfo', serverId)
                if details and details.discord then Joqer.Input('Id Discord', nil, details.discord) else Joqer.Notify('~o~Discord non lié.') end
            end))
            button(infos, 'Nom/Prénom: ' .. info.name, 'copy')
        end
        local actions = submenu(list, 'Actions (Admin)', 'settings', 'admin')
        if info then button(actions, 'Inventaire', 'inventory', function() if staffMode() then Joqer.Admin.OpenInventory('character-' .. info.charId) end end) end
        adminPlayerActions(actions, info, false)
    end
end)

register(2.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    local ped = ctx.entity
    button(menu.items, 'Donner des items', 'give', function()
        if not isNear(ped, Config.PlayerDistance) then return end
        if Joqer.Joueur.IsDead() then
            Joqer.Notify('~r~Vous êtes mort')
            return
        end
        ExecuteCommand('inventaire')
    end)
end)

register(2.0, function(ctx, menu)
    if not ctx.isSelf and (ctx.vehicle == 0 or ctx.vehicle ~= ctx.entity) then return end
    if #(ctx.coords - GetEntityCoords(ctx.ped)) > 30.0 or not Joqer.Jobs then return end
    for _, job in ipairs(Joqer.Jobs.List()) do
        if job.permissions['knowledge.dispatch'] then
            local service = job.permissions['knowledge.medic'] and 'Medecins' or 'Police'
            button(menu.items, 'Appeler du renfort (' .. job.name .. ')', 'backup', function() Joqer.Dispatch.Backup(service) end)
        end
    end
end)

register(3.0, function(ctx, menu)
    if not ctx.isSelf then return end
    button(menu.items, 'La personne (...)', 'message', async(function()
        local text = Joqer.Input('La personne...', 'Ex : est blessée à la jambe. Vide pour effacer.')
        if text ~= nil then TriggerServerEvent('joqer:interactions:personText', text) end
    end))
end)

register(3.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    button(menu.items, 'Fouiller', 'search', server('joqer:contraintes:act', 'fouiller', ctx.serverId))
end)

register(4.0, function(ctx, menu)
    if ctx.type ~= 1 or ctx.isSelf or not Joqer.Activites.CanSellTo(ctx.entity) then return end
    local ped, goods = ctx.entity, Joqer.Activites.SellableItems()
    if #goods == 0 then return end
    local list = #goods > 1 and submenu(menu.items, 'Proposer...', 'give') or menu.items
    for _, item in ipairs(goods) do
        button(list, 'Proposer : ' .. item.label, 'give', function() Joqer.Activites.SellTo(ped, item.name) end)
    end
end)

register(5.0, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle == ctx.entity or not jobCan('knowledge.impound') then return end
    local vehicle = ctx.entity
    button(menu.items, 'Mettre le véhicule en fourrière', 'tow', function() Joqer.Police.AskImpound(vehicle) end)
end)

register(5.0, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle == ctx.entity then return end
    local vehicle = ctx.entity
    for _, serverId in ipairs(vehiclePlayers(vehicle)) do
        if Player(serverId).state.isDead then
            button(menu.items, 'Ejecter le mort', 'eject', function()
                if not isNear(vehicle, 5.0) then return end
                TriggerServerEvent('joqer:menus:ejectDead', VehToNet(vehicle))
            end)
            return
        end
    end
end)

register(6.0, function(ctx, menu)
    if ctx.type ~= 2 or GetEntitySpeed(ctx.entity) > 1.0 or not jobCan('knowledge.resetvehiclekeys') then return end
    local netId = VehToNet(ctx.entity)
    button(menu.items, 'Réinitialiser les clés du véhicule', 'key', server('joqer:cles:mechanicReset', netId))
    if isStaff() then button(menu.items, 'Obtenir une clé', 'key', function() if staffMode() then adminRun('vehiclekeys', 'net:' .. netId, 'get') end end) end
end)

register(7.0, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle ~= ctx.entity then return end
    local vehicle = ctx.entity
    local running = GetIsVehicleEngineRunning(vehicle)
    button(menu.items, (running and 'Eteindre' or 'Allumer') .. ' le moteur', 'engine', function()
        if not Joqer.Vehicules or not NetworkHasControlOfEntity(vehicle) then return end
        SetVehicleEngineOn(vehicle, not GetIsVehicleEngineRunning(vehicle), false, true)
    end)
end)

register(7.8, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle ~= ctx.entity then return end
    if GetPedInVehicleSeat(ctx.entity, -1) ~= ctx.ped and GetPedInVehicleSeat(ctx.entity, 0) ~= ctx.ped then return end
    button(menu.items, 'Ouvrir la boîte à gant', 'trunk', server('joqer:coffres:glovebox'))
end)

register(8.0, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle == ctx.entity then return end
    local isLocked = GetVehicleDoorLockStatus(ctx.entity) == 2
    if isLocked then
        button(menu.items, 'Coffre verrouillé', 'lock')
        return
    end
    local netId = VehToNet(ctx.entity)
    button(menu.items, 'Ouvrir le coffre', 'trunk', server('joqer:coffres:trunk', netId))
    if not IsThisModelACar(ctx.model) then return end
    if IsVehicleDoorDamaged(ctx.entity, 5) then
        button(menu.items, 'Coffre endommagé !', 'trunk')
        return
    end
    button(menu.items, 'Entrer dans le coffre', 'trunk', server('joqer:interactions:enterTrunk', netId))
end)

register(8.02, function(ctx, menu)
    if ctx.type ~= 2 then return end
    local vehicle = ctx.entity
    if ctx.vehicle ~= vehicle and (GetPedInVehicleSeat(vehicle, -1) ~= 0 or GetVehicleDoorLockStatus(vehicle) == 2) then return end
    if GetNumberOfVehicleDoors(vehicle) <= 0 then return end
    local door = closestDoor(vehicle, ctx.coords)
    if not door then return end
    local definition = VEHICLE_DOORS[door]
    button(menu.items, (GetVehicleDoorAngleRatio(vehicle, door) < 0.1 and 'Ouvrir' or 'Fermer') .. ' ' .. definition.label, definition.icon, async(function()
        if not Joqer.Vehicules or not control(vehicle) then return end
        if GetVehicleDoorAngleRatio(vehicle, door) < 0.1 then
            SetVehicleDoorOpen(vehicle, door, false, false)
        else
            SetVehicleDoorShut(vehicle, door, false)
        end
    end))
end)

register(8.1, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle ~= 0 or not jobCan('knowledge.pulloutvehicle') then return end
    if GetVehicleDoorLockStatus(ctx.entity) == 2 then return end
    local players = vehiclePlayers(ctx.entity)
    if #players == 0 then return end
    local list = submenu(menu.items, 'Forcer une personne à sortir', 'eject')
    for _, serverId in ipairs(players) do
        button(list, 'Personne ' .. serverId, 'player', server('joqer:contraintes:pullOut', VehToNet(ctx.entity), serverId))
    end
end)

register(9.0, function(ctx, menu)
    if ctx.type ~= 2 or ctx.vehicle ~= ctx.entity then return end
    local vehicle = ctx.entity
    local remaining = GetNumberOfVehicleDoors(vehicle)
    if remaining <= 0 then return end
    local list = submenu(menu.items, 'Gestion des fenêtres', 'window')
    local index = 0
    while remaining > 0 and index < 8 do
        if GetIsDoorValid(vehicle, index) then
            remaining = remaining - 1
            local window = index
            button(list, 'Fenêtre ' .. (index + 1), 'door', function()
                if not Joqer.Vehicules then return end
                rolledWindows[window] = not rolledWindows[window]
                if rolledWindows[window] then
                    RollDownWindow(vehicle, window)
                else
                    RollUpWindow(vehicle, window)
                end
            end)
        end
        index = index + 1
    end
end)

register(9.0, function(ctx, menu)
    if ctx.type ~= 2 then return end
    local netId = VehToNet(ctx.entity)
    local list = submenu(menu.items, 'Mettre de la musique', 'music')
    if Entity(ctx.entity).state.musique then button(list, 'Couper la musique', 'remove', server('joqer:interactions:music', netId, false)) end
    for index, station in ipairs(JoqerConfig.Interactions.Musique) do
        button(list, station[1], 'music', server('joqer:interactions:music', netId, index))
    end
end)

register(10.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf or not Joqer.Jobs then return end
    for _, job in ipairs(Joqer.Jobs.List()) do
        if job.permissions['knowledge.cardealer'] then
            local serverId = ctx.serverId
            button(menu.items, 'Vendre un véhicule (' .. job.name .. ')', 'bill', function() Joqer.Interactions.SellVehicle(serverId) end)
            button(menu.items, 'Refaire une carte grise (' .. job.name .. ')', 'registration', async(function()
                local plate = Joqer.Input('Plaque du véhicule')
                if plate and plate ~= '' then TriggerServerEvent('joqer:interactions:registration', serverId, plate:upper()) end
            end))
            return
        end
    end
    local serverId = ctx.serverId
    button(menu.items, 'Vendre un de mes véhicules', 'bill', function() Joqer.Interactions.SellVehicle(serverId) end)
end)

register(12.0, function(ctx, menu)
    if ctx.type ~= 2 or not jobCan('knowledge.medic') or GetEntitySpeed(ctx.entity) > 1 then return end
    if #(GetEntityCoords(ctx.ped) - ctx.coords) > 4 or ctx.vehicle ~= 0 or jobCan('knowledge.pulloutvehicle') then return end
    local players = vehiclePlayers(ctx.entity)
    if #players == 0 then return end
    local list = submenu(menu.items, 'Sortir du véhicule', 'eject')
    for _, serverId in ipairs(players) do
        button(list, 'Personne ' .. serverId, 'player', server('joqer:contraintes:pullOut', VehToNet(ctx.entity), serverId))
    end
end)

register(12.0, function(ctx, menu)
    if ctx.type ~= 2 or not jobCan('knowledge.mechanic') or GetEntitySpeed(ctx.entity) > 1.0 then return end
    if IsVehicleOnAllWheels(ctx.entity) or IsEntityInAir(ctx.entity) then return end
    local vehicle = ctx.entity
    button(menu.items, 'Retourner le véhicule', 'flip', async(function()
        if not Joqer.Vehicules or not control(vehicle) then return end
        SetVehicleOnGroundProperly(vehicle)
    end))
end)

register(12.0, function(ctx, menu)
    if ctx.type ~= 2 or not isStaff() then return end
    local vehicle = ctx.entity
    local list = adminActions(menu)
    button(list, 'Retourner le véhicule', 'flip', async(function()
        if not staffMode() or not control(vehicle) then return end
        SetVehicleOnGroundProperly(vehicle)
    end))
    button(list, 'Ouvrir/fermer la voiture', 'lock', function()
        if not staffMode() then return end
        TriggerServerEvent('joqer:menus:toggleLock', VehToNet(vehicle))
    end)
    local netId = VehToNet(vehicle)
    button(list, 'Obtenir les clés', 'key', function() if staffMode() then adminRun('vehiclekeys', 'net:' .. netId, 'get') end end)
    button(list, 'Donner les clés à un groupe', 'key', async(function()
        if not staffMode() then return end
        local groupId = tonumber(Joqer.Input('Id du groupe'))
        if groupId then adminRun('vehiclekeys', 'net:' .. netId, 'group', groupId) end
    end))
    button(list, 'Définir propriétaire', 'player', async(function()
        if not staffMode() then return end
        local charId = tonumber(Joqer.Input('Id du personnage'))
        if charId then adminRun('vehiclekeys', 'net:' .. netId, 'owner', charId) end
    end))
    if rank() >= Joqer.Groups.owner then button(list, 'Rendre persistant', 'settings', function() if staffMode() then Joqer.Admin.MakeVehiclePersistent(vehicle) end end) end
    button(list, 'Supprimer le véhicule', 'delete', function()
        if not staffMode() then return end
        if NetworkGetEntityIsNetworked(vehicle) then
            TriggerServerEvent('joqer:menus:deleteEntity', VehToNet(vehicle))
        else
            DeleteEntity(vehicle)
            Joqer.Notify('~o~Entité supprimée en mode local')
        end
    end)
    button(list, 'Ajouter des PNJs', 'player', async(function()
        if staffMode() then Joqer.Admin.FillVehicle(vehicle) end
    end))
    if #vehiclePlayers(vehicle) > 0 then
        button(list, 'Expulser les joueurs du véhicule', 'eject', function() if staffMode() then adminRun('ejectvehicle', netId) end end)
    end
    if ctx.vehicle ~= vehicle and IsPedAPlayer(GetPedInVehicleSeat(vehicle, -1)) then
        button(list, 'Aller dans son véhicule', 'seat', function()
            if not staffMode() then return end
            if not AreAnyVehicleSeatsFree(vehicle) then return end
            for seat = 0, GetVehicleModelNumberOfSeats(GetEntityModel(vehicle)) - 2 do
                if IsVehicleSeatFree(vehicle, seat) then
                    SetPedIntoVehicle(PlayerPedId(), vehicle, seat)
                    return
                end
            end
        end)
    end
    button(list, 'Supprimer définitivement le véhicule', 'delete', async(function()
        if not staffMode() then return end
        if Joqer.Prompt({ title = 'Véhicule', description = 'Supprimer ce véhicule et sa fiche en base (IRRÉVERSIBLE) ?' }) ~= 2 then return end
        adminRun('purgevehicle', netId)
    end))
end)

register(13.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    button(menu.items, 'Imiter la démarche', 'walk', server('joqer:interactions:copyWalk', ctx.serverId))
end)

register(14.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf or not jobCan('knowledge.irs') then return end
    local serverId = ctx.serverId
    button(menu.items, 'Analyse IRS', 'search', function() Joqer.Interactions.Analyse(serverId) end)
end)

register(15.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    button(menu.items, Joqer.Contraintes.Holding() and 'Lâcher' or 'Porter', 'carry', server('joqer:contraintes:act', 'porter', ctx.serverId))
    if Player(ctx.serverId).state.menotte then button(menu.items, 'Escorter', 'carry', server('joqer:contraintes:act', 'escorter', ctx.serverId)) end
end)

register(15.1, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf or not jobCan('knowledge.police') then return end
    button(menu.items, 'Plaquer au sol', 'tackle', server('joqer:contraintes:act', 'plaquer', ctx.serverId))
    local cuffed = Player(ctx.serverId).state.menotte
    button(menu.items, cuffed and 'Démenotter' or 'Menotter', 'lock', server('joqer:contraintes:act', cuffed and 'detacher' or 'menotter', ctx.serverId))
end)

register(18.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    local ped = ctx.entity
    local target = ctx.serverId
    if jobCan('knowledge.nude') then button(menu.items, 'Retirer les vêtements', 'strip', server('joqer:interactions:strip', target)) end
    if IsPedRagdoll(ped) then button(menu.items, 'Aider la personne à se relever', 'help', server('joqer:contraintes:act', 'relever', target)) end
    if GetPedDrawableVariation(ped, 1) > 0 then button(menu.items, 'Enlever le masque', 'mask', server('joqer:contraintes:act', 'masque', target)) end
    if jobCan('knowledge.createbill') then
        button(menu.items, 'Faire une facture', 'bill', function()
            if not isNear(ped, Config.PlayerDistance) then return end
            Joqer.Factures.OpenCreation(target)
        end)
    end
    if jobCan('knowledge.police') then button(menu.items, 'Définir le temps de prison', 'jail', function() Joqer.Police.AskJail(target) end) end
end)

register(18.0, function(ctx, menu)
    if ctx.type ~= 2 or not jobCan('knowledge.createbill') then return end
    for _, serverId in ipairs(vehiclePlayers(ctx.entity)) do
        if serverId ~= GetPlayerServerId(PlayerId()) then
            local list = seatMenu(menu, serverId)
            button(list, 'Faire une facture', 'bill', function() Joqer.Factures.OpenCreation(serverId) end)
        end
    end
end)

register(21.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    if not (Joqer.Animations and Joqer.Animations.Emotes) then return end
    local ped, serverId = ctx.entity, ctx.serverId
    local byName = {}
    for _, emote in pairs(Joqer.Animations.Emotes) do
        if emote.sharedAnim and not emote.sharedAnim.carry and not byName[emote.name] then
            byName[emote.name] = emote
        end
    end
    local names = {}
    for name in pairs(byName) do names[#names + 1] = name end
    table.sort(names)
    local list = submenu(menu.items, 'Animations', 'animation')
    local function entry(target, emote)
        button(target, emote.name, 'animation', function()
            if not isNear(ped, 3.0) then return end
            if GetVehiclePedIsIn(PlayerPedId(), false) ~= 0 then return end
            TriggerServerEvent('joqer:animations:syncRequest', serverId, emote.emoteId)
        end)
    end
    for _, name in ipairs(names) do
        local emote = byName[name]
        local dict = emote.animDict or ''
        if not name:find('Punish') and not dict:find('pandora') and not dict:find('_wrestling') then entry(list, emote) end
    end
    local groups = {
        { text = 'Punish', icon = 'fight', match = function(emote) return emote.name:find('Punish') end },
        { text = 'Danse', icon = 'music', match = function(emote) return (emote.animDict or ''):find('pandora') end },
        { text = 'Combat', icon = 'fight', match = function(emote) return (emote.animDict or ''):find('_wrestling') end }
    }
    for _, group in ipairs(groups) do
        local target = submenu(list, group.text, group.icon)
        for _, name in ipairs(names) do
            if group.match(byName[name]) then entry(target, byName[name]) end
        end
    end
end)

register(22.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    local list = submenu(menu.items, 'Suggérer un niveau de voix', 'voice')
    for index, mode in ipairs(JoqerConfig.Voix.Modes) do
        button(list, mode[2], 'voice', server('joqer:interactions:voiceHint', ctx.serverId, index))
    end
end)

register(23.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf then return end
    add(menu.items, Joqer.Reports.ContextMenu('Report (' .. tostring(ctx.serverId or '?') .. ')', ctx.serverId, REPORT_REASONS))
end)

register(23.0, function(ctx, menu)
    if ctx.type ~= 2 then return end
    for _, serverId in ipairs(vehiclePlayers(ctx.entity)) do
        if serverId ~= GetPlayerServerId(PlayerId()) then
            add(menu.items, Joqer.Reports.VehicleContextMenu(ctx.entity, REPORT_REASONS))
            return
        end
    end
end)

register(24.0, function(ctx, menu)
    if not isPlayerTarget(ctx) or ctx.isSelf or not isStaff() then return end
    local serverId = ctx.serverId
    local info = staffInfo(serverId)
    if info then
        local infos = adminInfos(menu)
        button(infos, 'Pseudo: ' .. (info.pseudo or GetPlayerName(NetworkGetPlayerIndexFromPed(ctx.entity))), 'id')
        pageButtons(infos, info, serverId)
        button(infos, 'Id session: ' .. serverId, 'copy')
        button(infos, 'Id personnage: ' .. info.charId, 'copy')
        button(infos, 'Nom/Prénom: ' .. info.name, 'copy')
        local actions = adminActions(menu)
        button(actions, 'Inventaire', 'inventory', function() if staffMode() then Joqer.Admin.OpenInventory('character-' .. info.charId) end end)
        button(actions, 'ATA haut du corps', 'heal', effect(info.charId, 'atahaut'))
        button(actions, 'ATA bas du corps', 'heal', effect(info.charId, 'atabas'))
        button(actions, 'Retirer les ATA', 'remove', effect(info.charId, 'clearata'))
        local cuffs = submenu(actions, 'Menotter', 'lock')
        for _, kind in ipairs(CUFFS) do button(cuffs, kind[1], 'lock', effect(info.charId, 'cuff', kind[2])) end
        button(cuffs, 'Retirer', 'unlock', effect(info.charId, 'uncuff'))
    end
    adminPlayerActions(adminActions(menu), info, true)
end)

register(30.0, function(ctx, menu)
    if not isPlayerTarget(ctx) then return end
    local ped = ctx.entity
    local list = submenu(menu.items, 'Gestion perso', 'player')
    button(list, 'Nettoyer les vêtements', 'clean', async(function()
        local self = PlayerPedId()
        if ped ~= self or not Joqer.Joueur then return end
        local done = Joqer.Progress(2000, { anim = { dict = 'missmic4', clip = 'michael_tux_fidget', flag = 49 } })
        StopAnimTask(self, 'missmic4', 'michael_tux_fidget', 3.0)
        if not done or IsEntityDead(self) then return end
        ClearPedBloodDamage(self)
        ClearPedEnvDirt(self)
        ResetPedVisibleDamage(self)
    end))
    if isStaff() or ctx.isSelf then button(list, 'Faire saigner', 'corpse', server('joqer:interactions:bleed', ctx.serverId or GetPlayerServerId(PlayerId()))) end
    button(list, 'Debug le joueur (visage, position, etc...)', 'settings', function()
        if ped == PlayerPedId() or not IsPedAPlayer(ped) then return end
        DeleteEntity(ped)
    end)
    if jobCan('knowledge.addata') then
        local target = ctx.serverId or GetPlayerServerId(PlayerId())
        button(list, 'ATA Haut du corps', 'heal', function() Joqer.Medecins.AskStop(target, 'haut') end)
        button(list, 'ATA Bas du corps', 'heal', function() Joqer.Medecins.AskStop(target, 'bas') end)
    end
end)

register(69.1, function(ctx, menu)
    if not ctx.hit or ctx.type ~= 0 or not isStaff() then return end
    button(menu.items, 'Placer un objet', 'place', async(function() if staffMode() then Joqer.Objets.AskAndPlace(true) end end))
end)

register(100.0, function(ctx, menu)
    if ctx.type ~= 0 or not isStaff() then return end
    button(debugMenu(menu), 'Nettoyer la rue', 'clean', function()
        local coords = GetEntityCoords(PlayerPedId())
        ClearAreaLeaveVehicleHealth(coords.x, coords.y, coords.z, 100.0, false, false, false, false)
    end)
end)

register(100.0, function(ctx, menu)
    if ctx.type ~= 0 or not isStaff() then return end
    local coords = ctx.coords
    button(debugMenu(menu), 'Debugger', 'settings', async(function()
        if not coords then return end
        local interior = GetInteriorAtCoords(coords.x, coords.y, coords.z)
        local zone = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
        local street = GetStreetNameFromHashKey(GetStreetNameAtCoord(coords.x, coords.y, coords.z))
        Joqer.Input(('%s, %s · intérieur %d'):format(zone, street, interior), nil, ('%.2f, %.2f, %.2f, %.1f'):format(coords.x, coords.y, coords.z, GetEntityHeading(PlayerPedId())))
    end))
end)

register(100.0, function(ctx, menu)
    if ctx.type ~= 1 or IsPedAPlayer(ctx.entity) or not isStaff() then return end
    local ped = ctx.entity
    local list = debugMenu(menu)
    button(list, 'Supprimer le ped', 'delete', function()
        if not DoesEntityExist(ped) then return end
        if NetworkGetEntityIsNetworked(ped) then
            TriggerServerEvent('joqer:menus:deleteEntity', PedToNet(ped))
        else
            DeleteEntity(ped)
        end
    end)
    button(list, 'Forcer l\'intérieur', 'teleport', function()
        ForceRoomForEntity(ped, GetInteriorFromEntity(ped), GetRoomKeyFromEntity(PlayerPedId()))
    end)
    button(list, 'Changer les vêtements aléatoirement', 'edit', function()
        SetPedRandomComponentVariation(ped, 0)
        SetPedRandomProps(ped)
    end)
    button(list, 'Nettoyer les vêtements', 'clean', function()
        ClearPedBloodDamage(ped)
        ClearPedEnvDirt(ped)
        ResetPedVisibleDamage(ped)
    end)
    button(list, 'Debug ragdoll', 'corpse', function()
        SetPedCanRagdoll(ped, false)
        SetPedCanRagdoll(ped, true)
        ActivatePhysics(ped)
        ApplyForceToEntity(ped, 1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0, true, true, true, false, true)
    end)
    button(list, 'Déplacer', 'move', async(function() if staffMode() then Joqer.Objets.Move(ped) end end))
    button(list, 'Cloner', 'copy', function()
        local clone = ClonePed(ped, true, true, true)
        local coords = GetEntityCoords(PlayerPedId())
        SetEntityCoords(clone, coords.x, coords.y, coords.z, false, false, false, false)
    end)
    if IsEntityDead(ped) then
        button(list, 'Revive', 'revive', function()
            local coords = GetEntityCoords(ped)
            ResurrectPed(ped)
            SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, false)
            ClearPedTasksImmediately(ped)
        end)
    end
end)

register(100.0, function(ctx, menu)
    if not ctx.entity or ctx.entity == 0 or not ctx.archetype then return end
    if not IsEntityAnObject(ctx.entity) and not isStaff() then return end
    if IsPedFatallyInjured(ctx.ped) then return end
    local coords = GetEntityCoords(ctx.entity)
    local list = debugMenu(menu)
    button(list, 'Modèle ' .. ctx.archetype, 'info')
    button(list, ('Position %d,%d,%d'):format(math.floor(coords.x + 0.5), math.floor(coords.y + 0.5), math.floor(coords.z + 0.5)), 'copy')
    button(list, ('Heading %d'):format(math.floor(GetEntityHeading(ctx.entity) + 0.5)), 'copy')
end)

register(101.0, function(ctx, menu)
    if ctx.type ~= 0 or not isStaff() or not Joqer.Admin.ToggleGamertags then return end
    add(debugMenu(menu), { type = 'checkbox', text = 'Noms joueurs', icon = 'id', checked = Joqer.Admin.GamertagsEnabled(), onChange = function(item)
        item.checked = Joqer.Admin.ToggleGamertags(item.checked)
    end })
end)

register(101.0, function(ctx, menu)
    if ctx.type ~= 0 or not isStaff() then return end
    add(debugMenu(menu), { type = 'checkbox', text = 'Blips des joueurs', icon = 'marker', checked = Joqer.Admin.PlayerBlips(), onChange = function(item)
        if not staffMode() then
            item.checked = Joqer.Admin.PlayerBlips()
            return
        end
        Joqer.Admin.PlayerBlips(item.checked)
    end })
    add(debugMenu(menu), { type = 'checkbox', text = 'Id markers', icon = 'marker', checked = Joqer.Markers.ShowIds(), onChange = function(item)
        if not staffMode() then
            item.checked = Joqer.Markers.ShowIds()
            return
        end
        Joqer.Markers.ShowIds(item.checked)
    end })
end)

register(999.0, function(ctx, menu)
    if ctx.hit or not isStaff() then return end
    local weather = GlobalState.Weather or 'Clear'
    local function setWeather(value)
        weather = value
        adminRun('worldweather', value, instantWeather and 0.0 or 600.0)
    end
    local function withLayer(layer, enabled)
        local snow = layer == 'SnowLayer' and enabled or layer ~= 'SnowLayer' and weather:find('SnowLayer') ~= nil
        local wet = layer == 'WetLayer' and enabled or layer ~= 'WetLayer' and weather:find('WetLayer') ~= nil
        return (snow and 'SnowLayer' or '') .. (wet and 'WetLayer' or '') .. weather:gsub('SnowLayer', ''):gsub('WetLayer', '')
    end
    local weathers = submenu(menu.items, 'Changer le temps', 'weather')
    local base = weather:gsub('SnowLayer', ''):gsub('WetLayer', '')
    local choices = {}
    for _, definition in ipairs(JoqerConfig.Admin.Weathers) do
        local key = definition[1]
        choices[#choices + 1] = add(weathers, { type = 'checkbox', text = definition[2], icon = 'weather', checked = key == base, onChange = function(item)
            if not item.checked then
                item.checked = true
                return
            end
            for _, choice in ipairs(choices) do choice.checked = choice == item end
            setWeather((weather:find('SnowLayer') and 'SnowLayer' or '') .. (weather:find('WetLayer') and 'WetLayer' or '') .. key)
        end })
    end
    for _, layer in ipairs({ { 'SnowLayer', 'Couche de neige', 'snowball' }, { 'WetLayer', 'Sol mouillé', 'water' } }) do
        add(weathers, { type = 'checkbox', text = layer[2], icon = layer[3], checked = weather:find(layer[1]) ~= nil, onChange = function(item)
            if not staffMode() or (weather:find(layer[1]) ~= nil) == item.checked then
                item.checked = weather:find(layer[1]) ~= nil
                return
            end
            setWeather(withLayer(layer[1], item.checked))
        end })
    end
    add(weathers, { type = 'checkbox', text = 'Transition instantanée', icon = 'time', checked = instantWeather, onChange = function(item)
        instantWeather = item.checked
    end })
    local hours = submenu(menu.items, 'Changer l\'heure', 'time')
    for _, entry in ipairs({ { 'Matin', 8 }, { 'Aprèm', 12 }, { 'Soirée', 18 }, { 'Nuit', 22 } }) do
        button(hours, entry[1], 'time', function() adminRun('worldhour', entry[2]) end)
    end
end)

register(1000.0, function(ctx, menu)
    if not ctx.hit then return end
    local coords = ctx.coords
    local note = Joqer.Interactions.NearestNote(coords)
    if note then button(menu.items, 'Effacer ce message', 'delete', server('joqer:interactions:removeNote', note)) end
    button(menu.items, 'Afficher un message ici', 'message', async(function()
        local text = Joqer.Input('Message', 'Visible par tous pendant une heure')
        if text and text ~= '' then TriggerServerEvent('joqer:interactions:placeNote', text, coords) end
    end))
end)

register(1.0, function(ctx, menu)
    Joqer.Markers.TargetItems(ctx, menu.items)
end)

register(33.0, function(ctx, menu)
    Joqer.Banque.AtmItems(ctx, menu.items)
end)

register(65.5, function(ctx, menu)
    if not isStaff() then return end
    Joqer.Admin.MarkerContext(ctx, adminMenu(menu))
end)

table.sort(providers, function(a, b)
    if a.priority ~= b.priority then return a.priority < b.priority end
    return a.order < b.order
end)

local function finalize(list, prefix)
    local out = {}
    for _, item in ipairs(list) do
        if item.submenu then item.submenu.items = finalize(item.submenu.items, prefix .. #out + 1 .. '.') end
        if not item.submenu or #item.submenu.items > 0 then
            out[#out + 1] = item
            item.id = prefix .. #out
        end
    end
    return out
end

local function raycast()
    local camera = GetFinalRenderedCamCoord()
    local world, direction = GetWorldCoordFromScreenCoord(GetDisabledControlNormal(0, CURSOR_X), GetDisabledControlNormal(0, CURSOR_Y))
    local target = world + direction * 100.0
    local probe = StartExpensiveSynchronousShapeTestLosProbe(camera.x, camera.y, camera.z, target.x, target.y, target.z, -1, 0, 0)
    local _, hit, coords, _, entity = GetShapeTestResult(probe)
    local ctx = { hit = hit == 1 or hit == true, coords = coords, entity = 0, type = 0, model = 0 }
    if not ctx.hit then
        ctx.entity = nil
        return ctx
    end
    if entity and entity ~= 0 and DoesEntityExist(entity) then
        ctx.entity, ctx.type = entity, GetEntityType(entity)
        local modelOk, model = pcall(GetEntityModel, entity)
        ctx.model = modelOk and model or 0
        if DoesEntityHaveDrawable(entity) then
            local archetypeOk, archetype = pcall(GetEntityArchetypeName, entity)
            if archetypeOk and archetype and archetype ~= '' then ctx.archetype = archetype end
        end
        if ctx.archetype == 'moon_surface' then
            ctx.entity, ctx.type, ctx.model, ctx.archetype = 0, 0, 0, nil
        end
    end
    return ctx
end

local function restoreCursor()
    if holding then Joqer.SendNUI(Joqer.UI.CURSOR, true) end
end

local function interactLoop()
    local width = GetActiveScreenResolution()
    local edge = 10.0 / math.max(width, 1)
    while holding do
        for _, control in ipairs(DISABLED_CONTROLS) do
            DisableControlAction(0, control, true)
        end
        local cursorX = GetDisabledControlNormal(0, CURSOR_X)
        if cursorX > 1.0 - edge then
            SetGameplayCamRelativeHeading(GetGameplayCamRelativeHeading() - 60.0 * GetFrameTime())
        elseif cursorX < edge then
            SetGameplayCamRelativeHeading(GetGameplayCamRelativeHeading() + 60.0 * GetFrameTime())
        end
        Wait(0)
    end
end

local function openMenu()
    local ctx = raycast()
    ctx.ped = PlayerPedId()
    ctx.vehicle = GetVehiclePedIsIn(ctx.ped, false)
    ctx.isSelf = ctx.entity == ctx.ped
    if ctx.type == 1 and IsPedAPlayer(ctx.entity) then
        ctx.serverId = GetPlayerServerId(NetworkGetPlayerIndexFromPed(ctx.entity))
    end
    local menu = { items = {} }
    for _, provider in ipairs(providers) do
        pcall(provider.build, ctx, menu)
    end
    local items = finalize(menu.items, '')
    if holding and #items > 0 then Joqer.OpenContextMenu(items, restoreCursor) end
end

AddEventHandler('joqer:core:contextMenuRequest', function()
    if holding then CreateThread(openMenu) end
end)

RegisterNetEvent('joqer:menus:leaveVehicle', function()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 then return end
    local coords = GetOffsetFromEntityInWorldCoords(vehicle, -2.0, 0.0, 0.0)
    SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, false)
end)

RegisterCommand('+interact', function()
    if holding or not Joqer.IsLoaded() or Joqer.HasFocus() or IsPauseMenuActive() then return end
    holding = true
    SetCursorLocation(0.5, 0.5)
    Joqer.SetFocus(OWNER, true, true, true)
    Joqer.SendNUI(Joqer.UI.CURSOR, true)
    CreateThread(interactLoop)
end, false)

RegisterCommand('-interact', function()
    if not holding then return end
    holding = false
    Joqer.CloseContextMenu()
    Joqer.SetFocus(OWNER, false)
    Joqer.SendNUI(Joqer.UI.CURSOR, false)
end, false)

RegisterKeyMapping('+interact', 'Interagir', 'keyboard', Config.InteractKey)
