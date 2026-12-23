Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Admin

local INSTRUCTIONAL_BUTTONS = '2cff24edcd22e0b4198c65ebcf1716ad30f98c57ab5ecbd8cf79391929d8ba07'
local NOCLIP_CONTROLS = { 20, 21, 22, 30, 31, 32, 33, 34, 35, 44, 56, 74, 85, 180, 181, 204, 207, 208 }
local CAMERA_MODES = { [0] = 'Normal', 'Linéaire', 'Suivi' }

local staffMode = false
local noclip = false
local noclipVisible = false
local goingUp, goingDown = false, false
local helpHidden = GetResourceKvpInt('joqer:noclipHelpHidden') == 1
local speedIndex = GetResourceKvpInt('joqer:noclipSpeed')
if not Config.NoclipSpeeds[speedIndex] then speedIndex = 1 end
local cameraMode = GetResourceKvpInt('joqer:noclipCameraMode') - 1
if not CAMERA_MODES[cameraMode] then cameraMode = 1 end

local adminOpen = false
local adminMenu, fillAdminItems

local function isAdmin()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.admin
end

local function isStaff()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.helper
end

function Joqer.Admin.HasRank(rank)
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups[rank]
end

function Joqer.Admin.Can(command)
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.GroupRank(Joqer.CommandGroup(command))
end

local function staffActive()
    return staffMode or Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner
end

local function canNoclip()
    return isAdmin() and staffActive()
end

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function controlKey(control)
    return GetControlInstructionalButton(0, control, true)
end

local function commandKey(command)
    return GetControlInstructionalButton(0, GetHashKey(command) | 0x80000000, true)
end

local function refreshNoclipHelp()
    local hide = { controlKey(56), 'Cacher ceci' }
    if helpHidden then
        Joqer.SendNUI(INSTRUCTIONAL_BUTTONS, { hide })
        return
    end
    Joqer.SendNUI(INSTRUCTIONAL_BUTTONS, {
        { controlKey(21), ('Vitesse (%s)'):format(Config.NoclipSpeeds[speedIndex]) },
        { { commandKey('+noclip_go_up'), commandKey('+noclip_go_down') }, 'Haut/Bas' },
        { controlKey(204), ('Mode caméra (%s)'):format(CAMERA_MODES[cameraMode]) },
        hide,
        { controlKey(74), 'Visible' }
    })
end

local function rotationToDirection(rotation)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local flat = math.abs(math.cos(pitch))
    return vector3(-math.sin(yaw) * flat, math.cos(yaw) * flat, math.sin(pitch))
end

local function releaseEntity(entity)
    if entity == 0 or not DoesEntityExist(entity) then return end
    SetEntityCollision(entity, true, true)
    FreezeEntityPosition(entity, false)
    SetEntityInvincible(entity, false)
    SetEntityVisible(entity, true, false)
    ResetEntityAlpha(entity)
end

local function hideEntity(entity)
    SetEntityVisible(entity, noclipVisible, false)
    if noclipVisible then
        ResetEntityAlpha(entity)
    else
        SetEntityLocallyVisible(entity)
        SetEntityAlpha(entity, 51, false)
    end
end

local function changeSpeed(step)
    speedIndex = (speedIndex - 1 + step) % #Config.NoclipSpeeds + 1
    SetResourceKvpInt('joqer:noclipSpeed', speedIndex)
    refreshNoclipHelp()
end

local function noclipLoop()
    refreshNoclipHelp()
    local ped, current = 0, 0
    while noclip do
        ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        local entity = (vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped) and vehicle or ped
        if entity ~= current then
            releaseEntity(current)
            current = entity
        end
        SetEntityCollision(entity, false, false)
        FreezeEntityPosition(entity, true)
        SetEntityInvincible(entity, true)
        hideEntity(entity)
        if entity ~= ped then hideEntity(ped) end
        for _, control in ipairs(NOCLIP_CONTROLS) do
            DisableControlAction(0, control, true)
        end
        if IsDisabledControlJustPressed(0, 21) or IsDisabledControlJustPressed(0, 180) or IsDisabledControlJustPressed(0, 208) then changeSpeed(1) end
        if IsDisabledControlJustPressed(0, 181) or IsDisabledControlJustPressed(0, 207) then changeSpeed(-1) end
        if IsDisabledControlJustPressed(0, 74) then
            noclipVisible = not noclipVisible
            refreshNoclipHelp()
        end
        if IsDisabledControlJustPressed(0, 204) then
            cameraMode = (cameraMode + 1) % 3
            SetResourceKvpInt('joqer:noclipCameraMode', cameraMode + 1)
            refreshNoclipHelp()
        end
        if IsDisabledControlJustPressed(0, 56) then
            helpHidden = not helpHidden
            SetResourceKvpInt('joqer:noclipHelpHidden', helpHidden and 1 or 0)
            refreshNoclipHelp()
        end
        local forward, side, up = 0.0, 0.0, 0.0
        if IsDisabledControlPressed(0, 32) then forward = 0.5 end
        if IsDisabledControlPressed(0, 33) then forward = -0.5 end
        if IsDisabledControlPressed(0, 34) then
            if cameraMode == 0 then SetEntityHeading(entity, GetEntityHeading(entity) + 3.0) else side = -0.5 end
        end
        if IsDisabledControlPressed(0, 35) then
            if cameraMode == 0 then SetEntityHeading(entity, GetEntityHeading(entity) - 3.0) else side = 0.5 end
        end
        if goingUp or IsDisabledControlPressed(0, 22) then up = 0.21 end
        if goingDown then up = -0.21 end
        local distance = Config.NoclipRealSpeeds[speedIndex] * GetFrameTime()
        local coords
        if cameraMode == 1 then
            local rotation = GetGameplayCamRot(0)
            local right = rotationToDirection(vector3(0.0, 0.0, rotation.z - 90.0))
            coords = GetEntityCoords(entity) + rotationToDirection(rotation) * forward * distance + right * side * distance + vector3(0.0, 0.0, up * distance)
        else
            coords = GetOffsetFromEntityInWorldCoords(entity, side * distance, forward * distance, up * distance)
        end
        if cameraMode > 0 then SetEntityHeading(entity, GetGameplayCamRot(2).z) end
        if forward ~= 0.0 or side ~= 0.0 or up ~= 0.0 then
            SetEntityCoordsNoOffset(entity, coords.x, coords.y, coords.z, true, true, false)
        end
        Wait(0)
    end
    releaseEntity(current)
    if current ~= ped then releaseEntity(ped) end
    Joqer.SendNUI(INSTRUCTIONAL_BUTTONS, {})
end

local function setNoclip(state)
    if state == noclip then return end
    noclip = state
    TriggerServerEvent('joqer:admin:noclip', state)
    if state then CreateThread(noclipLoop) end
end

function Joqer.Admin.IsStaffMode()
    return staffActive()
end

function Joqer.Admin.IsNoclip()
    return noclip
end

function Joqer.Admin.BuildMenu(parent)
    local menu = {
        title = JoqerConfig.ServerName,
        subtitle = ('Admin (%d joueurs en zone)'):format(#GetActivePlayers()),
        parent = parent,
        onClose = function() adminOpen = false end
    }
    adminMenu = menu
    fillAdminItems(menu)
    adminOpen = true
    return menu
end

function fillAdminItems(menu)
    local items = {
        { type = 'button', name = '🧑‍🤝‍🧑 Liste des joueurs', description = 'Gestion des joueurs connectés', rightLabel = '→→→', locked = not staffActive(), onSelect = async(function()
            Joqer.Admin.OpenPlayersMenu(menu)
        end) }
    }
    if isAdmin() then
        items[#items + 1] = { type = 'button', name = '💥 Options de triches', description = 'Give d\'armure, réparation de véhicule et régénération de point de vie', rightLabel = '→→→', submenu = Joqer.Admin.BuildCheatMenu }
    end
    local function add(item) items[#items + 1] = item end
    if Joqer.GroupRank(Joqer.PlayerData.group) < Joqer.Groups.owner then
        table.insert(items, 1, { type = 'checkbox', name = 'Mode staff', checked = staffMode, onChange = function(_, checked)
            TriggerServerEvent('joqer:admin:staffMode', checked == true)
        end })
    end
    if staffActive() then
        add({ type = 'button', name = '💥 Reports', description = 'Gestion et historique des reports', rightLabel = '→→→', submenu = Joqer.Admin.ReportsMenu })
        add({ type = 'button', name = '📜 Logs', description = 'Journal du serveur, jour par jour', rightLabel = '→→→', locked = not Joqer.Admin.HasRank('moderator'), submenu = Joqer.Admin.HasRank('moderator') and function() return Joqer.Admin.LogsMenu(menu) end or nil })
    end
    if not isAdmin() then
        menu.items = items
        return
    end
    add({ type = 'button', name = '🌎 Gestion du monde', description = 'Gestion du temps, blackout, pnj et autre élément liés au monde', rightLabel = '→→→', submenu = Joqer.Admin.BuildWorldMenu })
    add({ type = 'button', name = '🎆 Événements', description = 'Largages, 123 Soleil, feu d\'artifice, tornade', rightLabel = '→→→', submenu = function() return Joqer.Admin.EventsMenu(menu) end })
    if staffActive() then
        add({ type = 'button', name = '🐻 Personnages', description = 'Gestion des personnages créés par les joueurs', rightLabel = '→→→', submenu = function() return Joqer.Admin.CharactersMenu(menu) end })
        add({ type = 'button', name = '🏘️ Propriétés', description = 'Création et gestion des logements, garages et entrepôts', rightLabel = '→→→', submenu = function() return Joqer.Admin.PropertiesMenu(menu) end })
        add({ type = 'button', name = '👑 Persistance', description = 'Gestion des véhicules, props, animaux etc...', rightLabel = '→→→', submenu = function() return Joqer.Admin.PersistanceMenu(menu) end })
        add({ type = 'button', name = '👪 Groupes', description = 'Gestion des entreprises, factions et organisations', rightLabel = '→→→', submenu = Joqer.Admin.BuildGroupsMenu })
    end
    for _, item in ipairs({
        { type = 'button', name = '🍔 Inventaires', description = 'Gestion des items et des inventaires', rightLabel = '→→→', submenu = Joqer.Admin.BuildInventoriesMenu },
        { type = 'button', name = '🚙 Config véhicules', description = 'Tenue de route, coffre et places de chaque modèle', rightLabel = '→→→', submenu = function() return Joqer.Admin.VehicleConfigMenu(menu) end },
        { type = 'button', name = '💲 Gestion Economique', description = 'Gestion des variables serveur, de la banque et des factures', rightLabel = '→→→', submenu = Joqer.Admin.EconomieMenu },
        { type = 'button', name = '🎌 Markers', description = 'Gestion des zones d\'interactions dans le monde', rightLabel = '→→→', submenu = Joqer.Admin.MarkersMenu },
        { type = 'button', name = '🎨 Actions', description = 'Ce que font les markers, et combien utilisent chaque action', rightLabel = '→→→', submenu = function() return Joqer.Admin.ActionsMenu(menu) end },
        { type = 'button', name = '🚪 Groupes de portes', description = 'Verrouiller des portes et choisir qui a la clé', rightLabel = '→→→', submenu = function() return Joqer.Admin.ElementsMenu('porte', menu) end },
        { type = 'button', name = '🎥 Caméras', description = 'Caméras consultables par la police', rightLabel = '→→→', submenu = function() return Joqer.Admin.ElementsMenu('camera', menu) end },
        { type = 'button', name = '🚧 Zones', description = 'Zones sans combat, limites de vitesse, messages d\'entrée', rightLabel = '→→→', submenu = function() return Joqer.Admin.ElementsMenu('zone', menu) end },
        { type = 'button', name = '🔊 Sons', description = 'Sons posés sur la carte', rightLabel = '→→→', submenu = function() return Joqer.Admin.ElementsMenu('son', menu) end },
        { type = 'button', name = '📝 Loots', description = 'Endroits à fouiller', rightLabel = '→→→', submenu = function() return Joqer.Admin.ElementsMenu('loot', menu) end },
        { type = 'button', name = '📝 À valider', description = 'Objets de véhicule créés par les joueurs, en attente', rightLabel = '→→→', onSelect = async(function() Joqer.Admin.OpenPendingPropSets(menu) end) },
        { type = 'button', name = '📣 Webhooks', description = 'Copie du journal vers Discord', rightLabel = '→→→', submenu = function() return Joqer.Admin.WebhooksMenu(menu) end },
        { type = 'button', name = '🧾 Gestion avancée', description = 'Gestion spécifiques (lumières, explosions etc...)', rightLabel = '→→→', submenu = Joqer.Admin.BuildAdvancedMenu }
    }) do add(item) end
    menu.items = items
end

RegisterNetEvent('joqer:admin:teleport', function(x, y, z)
    SetPedCoordsKeepVehicle(PlayerPedId(), x + 0.0, y + 0.0, z + 0.0)
end)

RegisterNetEvent('joqer:admin:setHealth', function(health)
    SetEntityHealth(PlayerPedId(), health)
end)

RegisterNetEvent('joqer:admin:staffMode', function(state)
    staffMode = state == true
    if not staffActive() then setNoclip(false) end
    if adminMenu then
        fillAdminItems(adminMenu)
        if adminOpen and Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
    end
end)

AddEventHandler('joqer:core:groupChanged', function()
    if not isAdmin() then setNoclip(false) end
    if isStaff() then return end
    staffMode = false
end)

RegisterCommand('adminmenu', function()
    if Joqer.HasFocus() or not isStaff() then return end
    if adminOpen and Joqer.IsMenuOpen() then
        Joqer.CloseMenu()
        adminOpen = false
        return
    end
    Joqer.OpenMenu(Joqer.Admin.BuildMenu())
end, false)
RegisterKeyMapping('adminmenu', 'Ouvrir le menu admin', 'keyboard', Config.MenuKey)

RegisterCommand('noclip', function()
    if not noclip and not canNoclip() then return end
    if Joqer.HasFocus() then return end
    setNoclip(not noclip)
end, false)
RegisterKeyMapping('noclip', 'NoClip', 'keyboard', Config.NoclipKey)

RegisterCommand('+noclip_go_up', function() goingUp = true end, false)
RegisterCommand('-noclip_go_up', function() goingUp = false end, false)
RegisterKeyMapping('+noclip_go_up', 'Noclip Go Up', 'keyboard', Config.NoclipUpKey)
RegisterCommand('+noclip_go_down', function() goingDown = true end, false)
RegisterCommand('-noclip_go_down', function() goingDown = false end, false)
RegisterKeyMapping('+noclip_go_down', 'Noclip Go Down', 'keyboard', Config.NoclipDownKey)

local SPECTATE_LEAVE_CONTROL = 105
local spectating = nil
local spectateOrigin = nil
local povs = {}
local povIndex = 1

local function setSpectatorPed(ped, hidden)
    SetEntityVisible(ped, not hidden, false)
    SetEntityCollision(ped, not hidden, not hidden)
    FreezeEntityPosition(ped, hidden)
    SetEntityInvincible(ped, hidden)
end

local function stopSpectate()
    local ped = PlayerPedId()
    NetworkSetInSpectatorMode(false, ped)
    if spectateOrigin then SetEntityCoordsNoOffset(ped, spectateOrigin.x, spectateOrigin.y, spectateOrigin.z, false, false, false) end
    setSpectatorPed(ped, false)
    spectating, spectateOrigin = nil, nil
    Joqer.SendNUI(INSTRUCTIONAL_BUTTONS, {})
end

function Joqer.Admin.WatchPlayer(charId, name, add)
    if not add then povs = {} end
    for index, pov in ipairs(povs) do
        if pov.id == charId then table.remove(povs, index) break end
    end
    povs[#povs + 1] = { id = charId, name = name }
    povIndex = #povs
    Joqer.TriggerCallback('joqer:admin:run', 'spectate', { charId })
end

RegisterNetEvent('joqer:admin:spectate', function(serverId, coords)
    if spectating == serverId then return Joqer.Notify('~r~Vous êtes déjà en mode spectateur sur ce joueur') end
    local ped = PlayerPedId()
    spectateOrigin = spectateOrigin or GetEntityCoords(ped)
    spectating = serverId
    setSpectatorPed(ped, true)
    SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z - 10.0, false, false, false)
    local deadline = GetGameTimer() + 5000
    while GetPlayerFromServerId(serverId) == -1 and GetGameTimer() < deadline do Wait(100) end
    local player = GetPlayerFromServerId(serverId)
    if player == -1 or spectating ~= serverId then return stopSpectate() end
    NetworkSetInSpectatorMode(true, GetPlayerPed(player))
    Joqer.SendNUI(INSTRUCTIONAL_BUTTONS, { { controlKey(SPECTATE_LEAVE_CONTROL), 'Quitter le mode spectateur' } })
    while spectating == serverId do
        player = GetPlayerFromServerId(serverId)
        if #povs > 1 and player ~= -1 then
            local step = IsControlJustPressed(0, 175) and 1 or IsControlJustPressed(0, 174) and -1 or 0
            if step ~= 0 then
                povIndex = (povIndex + step - 1) % #povs + 1
                CreateThread(function() Joqer.TriggerCallback('joqer:admin:run', 'spectate', { povs[povIndex].id }) end)
                Joqer.Notify(('📺 %s (%d/%d)'):format(povs[povIndex].name, povIndex, #povs))
            end
        end
        if player == -1 or not staffActive() or IsControlJustPressed(0, SPECTATE_LEAVE_CONTROL) then
            stopSpectate()
            break
        end
        local target = GetEntityCoords(GetPlayerPed(player))
        SetEntityCoordsNoOffset(PlayerPedId(), target.x, target.y, target.z - 10.0, false, false, false)
        Wait(0)
    end
end)
