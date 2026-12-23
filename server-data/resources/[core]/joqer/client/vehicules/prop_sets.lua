Joqer.Vehicules = Joqer.Vehicules or {}

local STATE_KEY = 'joqer:propSet'
local REACH = 10.0
local APPLY_COOLDOWN_MS = 2000
local INPUT_FRONTEND_RRIGHT = 194
local Gizmo = {
    entity = 'fc6352bd528f7a2f51182c854e93639b01a49a938b15925e5538cfdd5bb62142',
    camera = '07e942d2026afd4f840e3e4c4683475fca15231a020cd7cb6f9f8dee531bea75',
    click = 'd330a0f760bf00c64d53a2a7bb65444b1602b40f4dd01f77c9265f2ef9539587',
    snapToGround = '711b28e80c8705d2b04dc6b3ad0b941368c9d86d89e3818d3f73a7b28088683f',
    grid = 'cd418469c71fc47a94a9795321ef951c27e0f517ac6e7ee4812f3f9ddf0dc4a8',
    transform = '6011be7b1517af5c1dddb77a5a206bf62b470d7ccda1ba04570d2b0112b6d48e'
}

local sets = {}
local attached = {}
local preview = { vehicle = 0, objects = {}, models = {}, dirty = false }
local draft = { name = nil, props = {} }
local selectedVehicle = 0
local nextApply = 0
local onGizmoTransform = nil
local listMenu, editorMenu
local listVisible = false

local function toTable(value)
    return { x = value.x, y = value.y, z = value.z }
end

local function spawnObject(model, vehicle)
    local hash = GetHashKey(model)
    if not IsModelValid(hash) then return 0 end
    RequestModel(hash)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(0) end
    if not HasModelLoaded(hash) or not DoesEntityExist(vehicle) then return 0 end
    local coords = GetEntityCoords(vehicle) - vector3(0.0, 0.0, 20.0)
    local object = CreateObjectNoOffset(hash, coords.x, coords.y, coords.z, false, true, false)
    SetEntityCollision(object, false, false)
    SetModelAsNoLongerNeeded(hash)
    return object
end

local function syncObjects(store, vehicle, props)
    for index, prop in ipairs(props) do
        local object = store.objects[index]
        if object and (not DoesEntityExist(object) or store.models[index] ~= prop.model) then
            DeleteEntity(object)
            object = nil
        end
        if not object then
            object = spawnObject(prop.model, vehicle)
            store.objects[index] = object
            store.models[index] = prop.model
        end
        if object ~= 0 then
            AttachEntityToEntity(object, vehicle, prop.boneIndex or -1, prop.xPos + 0.0, prop.yPos + 0.0, prop.zPos + 0.0,
                prop.xRot + 0.0, prop.yRot + 0.0, prop.zRot + 0.0, true, true, false, false, 1, true)
        end
    end
    for index = #store.objects, #props + 1, -1 do
        if DoesEntityExist(store.objects[index]) then DeleteEntity(store.objects[index]) end
        store.objects[index] = nil
        store.models[index] = nil
    end
end

local function detachAll(vehicle)
    local entry = attached[vehicle]
    if not entry then return end
    syncObjects(entry, vehicle, {})
    attached[vehicle] = nil
end

local function appliedSet(vehicle)
    return tonumber(Entity(vehicle).state[STATE_KEY])
end

local function closestVehicle()
    local position = GetEntityCoords(PlayerPedId())
    local closest, closestDistance = 0, REACH
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        local distance = #(position - GetEntityCoords(vehicle))
        if distance < closestDistance then
            closest, closestDistance = vehicle, distance
        end
    end
    return closest
end

local function confirm(title)
    return Joqer.Prompt({ title = title }) == 2
end

local function hasVehicle()
    return selectedVehicle ~= 0 and DoesEntityExist(selectedVehicle)
        and #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(selectedVehicle)) <= REACH
end

local function refreshPreview()
    preview.vehicle = selectedVehicle
    preview.dirty = true
end

local function coolingDown()
    if GetGameTimer() < nextApply then
        Joqer.Notify('~r~Veuillez patienter')
        return true
    end
    nextApply = GetGameTimer() + APPLY_COOLDOWN_MS
    return false
end

local rebuildList, rebuildEditor

local function refreshLater(menu)
    CreateThread(function()
        Wait(300)
        if menu == listMenu and listVisible then
            rebuildList()
            Joqer.RefreshMenu()
        end
    end)
end

local function moveWithGizmo(prop)
    local vehicle = selectedVehicle
    SetEntityHeading(vehicle, 0.0)
    local coords = GetEntityCoords(vehicle)
    Joqer.CloseMenu()
    onGizmoTransform = function(position, rotation)
        prop.xPos = position.x - coords.x
        prop.yPos = position.y - coords.y
        prop.zPos = position.z - coords.z
        prop.xRot = rotation.x
        prop.yRot = rotation.y
        prop.zRot = rotation.z
        refreshPreview()
    end
    Joqer.SendNUI(Gizmo.entity, {
        position = { x = coords.x + prop.xPos, y = coords.y + prop.yPos, z = coords.z + prop.zPos },
        rotation = { x = prop.xRot, y = prop.yRot, z = prop.zRot }
    })
    Joqer.SetFocus('gizmo', true, true, true)
    local lastCoords, lastRotation
    while not IsDisabledControlJustPressed(0, INPUT_FRONTEND_RRIGHT) and DoesEntityExist(vehicle) do
        DisableAllControlActions(0)
        SetEntityHeading(vehicle, 0.0)
        SetEntityCoordsNoOffset(vehicle, coords.x, coords.y, coords.z, true, true, true)
        local camCoords, camRotation = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(0)
        if camCoords ~= lastCoords or camRotation ~= lastRotation then
            lastCoords, lastRotation = camCoords, camRotation
            Joqer.SendNUI(Gizmo.camera, { position = toTable(camCoords), rotation = toTable(camRotation) })
        end
        BeginTextCommandDisplayHelp('STRING')
        AddTextComponentSubstringPlayerName('~INPUT_FRONTEND_RRIGHT~ pour quitter')
        EndTextCommandDisplayHelp(0, false, false, -1)
        Wait(0)
    end
    onGizmoTransform = nil
    Joqer.SetFocus('gizmo', false)
    Joqer.SendNUI(Gizmo.entity, nil)
    rebuildEditor()
    Joqer.OpenMenu(editorMenu)
end

rebuildEditor = function()
    if not hasVehicle() then
        editorMenu.items = {
            { type = 'button', name = 'Vous devez être dans un véhicule' },
            { type = 'button', name = 'pour accéder à ce menu...' }
        }
        return
    end
    local items = {
        { type = 'button', name = 'Nom', rightLabel = draft.name or '', onSelect = function()
            CreateThread(function()
                local name = Joqer.Input('Entrez un nom')
                if not name then return end
                draft.name = name
                rebuildEditor()
                Joqer.RefreshMenu()
            end)
        end },
        { type = 'button', name = 'Modèle', rightLabel = GetEntityArchetypeName(selectedVehicle) },
        { type = 'subtitle', name = 'Props' },
        { type = 'button', name = 'Ajouter un objet', onSelect = function()
            CreateThread(function()
                local model = Joqer.Input('Entrez un modele')
                if not model then return end
                if not IsModelValid(GetHashKey(model)) then
                    Joqer.Notify('~r~Modèle invalide...')
                    return
                end
                draft.props[#draft.props + 1] = { model = model, boneIndex = -1, xPos = 0.0, yPos = 0.0, zPos = 0.0, xRot = 0.0, yRot = 0.0, zRot = 0.0 }
                refreshPreview()
                rebuildEditor()
                Joqer.RefreshMenu()
            end)
        end }
    }
    for index, prop in ipairs(draft.props) do
        items[#items + 1] = { type = 'list', name = prop.model, options = { 'Déplacer avec gizmo', 'Supprimer l\'objet' }, index = draft.action or 1,
            onChange = function(_, value) draft.action = value end,
            onSelect = function(item)
                CreateThread(function()
                    if (item.index or 1) == 1 then
                        moveWithGizmo(prop)
                    elseif confirm('Voulez-vous vraiment retirer cet objet ?') then
                        table.remove(draft.props, index)
                        refreshPreview()
                        rebuildEditor()
                        Joqer.RefreshMenu()
                    end
                end)
            end }
    end
    items[#items + 1] = { type = 'subtitle', name = 'Actions' }
    items[#items + 1] = { type = 'button', name = 'Reset les props', onSelect = function()
        CreateThread(function()
            if not confirm('Voulez-vous vraiment reset les props ?') then return end
            draft.props = {}
            refreshPreview()
            rebuildEditor()
            Joqer.RefreshMenu()
        end)
    end }
    items[#items + 1] = { type = 'button', name = 'Créer', onSelect = function()
        if not draft.name then
            Joqer.Notify('~r~Veuillez entrer un nom')
            return
        end
        if #draft.props == 0 then
            Joqer.Notify('~r~Veuillez ajouter des props')
            return
        end
        TriggerServerEvent('joqer:vehicules:createPropSet', draft.name, GetEntityArchetypeName(selectedVehicle), draft.props)
        draft.name = nil
        draft.props = {}
        refreshPreview()
        Joqer.CloseMenu()
    end }
    editorMenu.items = items
end

rebuildList = function()
    local items = {}
    if not hasVehicle() then selectedVehicle = GetVehiclePedIsIn(PlayerPedId(), false) end
    if not hasVehicle() then
        items[#items + 1] = { type = 'button', name = '~r~Vous devez être dans un véhicule' }
        items[#items + 1] = { type = 'button', name = '~r~pour accéder à ce menu...' }
        if selectedVehicle == 0 then
            items[#items + 1] = { type = 'button', name = 'Véhicule proche', rightLabel = '→→→', onSelect = function()
                local vehicle = closestVehicle()
                if vehicle == 0 then
                    Joqer.Notify('~o~Aucun véhicule proche')
                elseif GetPedInVehicleSeat(vehicle, -1) ~= 0 then
                    Joqer.Notify('~r~Le véhicule est occupé')
                else
                    selectedVehicle = vehicle
                    Joqer.Notify('~g~Véhicule sélectionné')
                end
                rebuildList()
            end }
        end
        listMenu.items = items
        return
    end

    local appliedId = appliedSet(selectedVehicle)
    if appliedId then
        items[#items + 1] = { type = 'button', name = ('~r~Retirer les objets (N°%d)'):format(appliedId), rightLabel = '→→→', onSelect = function()
            if coolingDown() then return end
            TriggerServerEvent('joqer:vehicules:clearPropSet', NetworkGetNetworkIdFromEntity(selectedVehicle))
            refreshLater(listMenu)
        end }
    else
        items[#items + 1] = { type = 'button', name = 'Créer un propset', rightLabel = '→→→', submenu = function()
            rebuildEditor()
            return editorMenu
        end }
    end

    items[#items + 1] = { type = 'subtitle', name = 'Disponibles' }
    local model = GetEntityArchetypeName(selectedVehicle)
    local ids = {}
    for id, entry in pairs(sets) do
        if entry.modelName == model then ids[#ids + 1] = id end
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local entry = sets[id]
        items[#items + 1] = { type = 'button', name = entry.name, rightLabel = id == appliedId and '✅' or '→→→', locked = not entry.validated, onSelect = function()
            if coolingDown() then return end
            local netId = NetworkGetNetworkIdFromEntity(selectedVehicle)
            if id == appliedId then
                TriggerServerEvent('joqer:vehicules:clearPropSet', netId)
            else
                TriggerServerEvent('joqer:vehicules:applyPropSet', id, netId)
            end
            refreshLater(listMenu)
        end }
    end
    if #ids == 0 then
        items[#items + 1] = { type = 'button', name = 'Aucun(e)' }
    end
    listMenu.items = items
end

function Joqer.Vehicules.PropSetsMenu()
    listMenu = { title = JoqerConfig.ServerName, subtitle = 'VehiclesPropSets', items = {}, onClose = function() listVisible = false end }
    editorMenu = { title = JoqerConfig.ServerName, subtitle = 'VehiclesPropSets', items = {}, parent = listMenu, onClose = function()
        listVisible = true
        rebuildList()
    end }
    rebuildList()
    listVisible = true
    return listMenu
end

Joqer.RegisterNUI(Gizmo.transform, function(data)
    if onGizmoTransform and type(data) == 'table' and type(data.position) == 'table' and type(data.rotation) == 'table' then
        onGizmoTransform(data.position, data.rotation)
    end
end)
Joqer.RegisterNUI(Gizmo.click, function() end)
Joqer.RegisterNUI(Gizmo.grid, function() end)
Joqer.RegisterNUI(Gizmo.snapToGround, function() end)

local function loadSets()
    sets = {}
    for _, entry in ipairs(Joqer.TriggerCallback('joqer:vehicules:propSets') or {}) do
        sets[entry.id] = entry
    end
end

AddEventHandler('joqer:core:characterLoaded', function()
    CreateThread(loadSets)
end)

RegisterNetEvent('joqer:vehicules:propSetUpdated', function(id, entry)
    sets[id] = entry
    for vehicle, state in pairs(attached) do
        if state.setId == id then detachAll(vehicle) end
    end
end)

CreateThread(function()
    if Joqer.IsLoaded() then loadSets() end
    while true do
        Wait(1000)
        for vehicle in pairs(attached) do
            if not DoesEntityExist(vehicle) or appliedSet(vehicle) ~= attached[vehicle].setId then detachAll(vehicle) end
        end
        for _, vehicle in ipairs(GetGamePool('CVehicle')) do
            local id = appliedSet(vehicle)
            local entry = id and sets[id]
            if entry and not attached[vehicle] then
                attached[vehicle] = { setId = id, objects = {}, models = {} }
                syncObjects(attached[vehicle], vehicle, entry.props)
            end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(50)
        if preview.dirty then
            preview.dirty = false
            if DoesEntityExist(preview.vehicle) then
                syncObjects(preview, preview.vehicle, draft.props)
            else
                syncObjects(preview, 0, {})
            end
        end
    end
end)
