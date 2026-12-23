local Config = JoqerConfig.Inventaire
local FOCUS = 'inventaire'
local SLOTS = Config.Slots
local CLOTHES = Config.Clothes

local UI = {
    SET_VISIBLE = '15226ff432d963ae5b93760f9d9aad91568acc692ec15d32e1f289b6ff52a940',
    ITEM_TYPES = '2dea31caac0dba9e60bcb3a9e96b248256d079d3db88663302f6e06c99ef4ef1',
    LAYOUTS = '59614266a48f87eda937e3aac1d1c9d35d7c9fa90c36e7ce87429a4769962488',
    CLOSED = 'b0247ba79dc26aa8c396db3f675df32e91560acb9c4de99edfae217fcf4f7a99',
    DOUBLE_CLICK = '2b4dadd0a726ee09f5d367eecd2296d024fbe8069796a4de5d4d84f143815518',
    ITEM_ACTION = '92c4e7186c0547cbf98797d70ff81841bfb242bf9cbf4ec9c50ef11e46c8724f',
    MOVE_ITEM = 'bdb2854f5ac33b32d06724ca528460e02bd7880a730a293b3ae7c0418b1d3cb3',
    PLACE_ITEM = '266bbb801b1bd26cacca21ef99e924459d43969530aa29db748666ce7da744e2',
    QUICK_MOVE = 'c0b878cbf2f6ea2486af2494368e49a8d5176a308af00e081a518836511d8ec6',
    RENAME = '331bc12412b51b4997b9c9f79c65b66584957a447ab6c523e959067ec02d365a',
    CLOTHES_HOVER = 'c8280664cca66bce491bb255c122ec1ea29b76267d743047b2ac19e9255d881d',
    CLOTHES_UNHOVER = 'fb5fcda414014f6c64d59400dcb1961c2fffc370ccee21939cbf9b90d7cd4866',
    NEEDS = '34f7fbc5e5a5a608e708cb486fd0af14745bedfa0fa31de8b69d7427851205f2',
    CHARACTER_STATE = 'b6a951bce21abeaa1cfd671d84fb97fa20dd0db45f9d623018e072b5094a94a3',
    CLOTH_LOCK = '0be06bd73b9b3bad617ebda7828c6dbd442df4e67e3a6a60a32e6670be903946',
    ITEM_NOTIFICATION = 'b34708270e56f4dc847cc67258d00cea3a440dbffa9463967a3733e4526e96db'
}

local IGNORED = {
    '84d19cad836f870f016532bac865239f8ead177c4f153933ffc3459760c067ff',
    'ee6b43465861ea4637f165f19bfa0d4f2cafe2a1ff733d130a6e3c8a9ea98afc',
    '472afc13ebf66f47ca793f1ded7b6b440cb738b22b5e07c06dbdd94fccd2d79e'
}

local DISABLED_CONTROLS = {
    21, 1, 2, 12, 13, 14, 15, 16, 17, 22, 23, 24, 25, 36, 37, 38, 44, 45, 47, 50, 55, 68, 69, 81, 82, 91, 92,
    99, 106, 114, 115, 121, 122, 135, 140, 199, 200, 245, 246, 257, 261, 262
}
local QUICK_SLOT_CONTROLS = { 157, 158, 160, 164, 165 }

local inventory = {}
local isOpen = false
local notificationId = 0
local panel
local panelMove
local hoverClothes
local cloneDirty = false
local giveTarget

local function buildItemTypes()
    local types = {}
    for name, def in pairs(JoqerConfig.Items or {}) do
        local consumable = def.hunger or def.thirst
        types[name] = {
            data = {
                formatname = def.label,
                weight = def.weight or 0,
                description = def.description,
                img = def.image,
                type = def.clothes and 'clothes' or consumable and 'consumable' or nil
            },
            actionsCallbacks = consumable and { use = { name = 'Utiliser' } } or def.action and { use = { name = def.actionLabel or 'Utiliser' } } or {}
        }
    end
    return types
end

local function ownerOf(prefix)
    local character = Joqer.PlayerData.character
    return prefix .. tostring(character and character.id or 0)
end

local function slotOf(owner, index)
    index = math.tointeger(tonumber(index) or -1)
    if not index then return nil end
    if owner == ownerOf('character-') and index >= 0 and index < SLOTS then return index + 1 end
    if owner == ownerOf('clothes-') and index >= 0 and index < #CLOTHES then return SLOTS + index + 1 end
end

local function findSlot(slot)
    for _, entry in ipairs(inventory) do
        if entry.slot == slot then return entry end
    end
end

local function toItem(entry)
    return { item = entry.name, quantity = entry.count, vars = entry.vars }
end

local function virtualOutfit()
    local clothes, model, count = {}, nil, 0
    local label, name, outfitId, mixed = nil, nil, nil, false
    for k, slot in ipairs(CLOTHES) do
        local entry = slot.category and findSlot(SLOTS + k)
        local vars = entry and entry.vars
        if vars and not vars.lockedCloth and type(vars.clothes) == 'table' then
            for category, value in pairs(vars.clothes) do clothes[category] = value end
            model = model or vars.pedModel
            if count == 0 then
                label, name, outfitId = vars.outfitLabel, vars.outfitName, vars.outfitId
            elseif vars.outfitLabel ~= label then
                mixed = true
            end
            count = count + 1
        end
    end
    if count == 0 then return nil end
    local vars = { pedModel = model, clothes = clothes, fromPieces = true }
    if label and not mixed then
        vars.formatname, vars.name, vars.clotheId = label, name, outfitId
    end
    return { item = CLOTHES[1].item, quantity = 1, vars = vars }
end

local function buildCharacter()
    local items, placeholders = {}, {}
    for k, slot in ipairs(CLOTHES) do
        local entry = findSlot(SLOTS + k)
        if entry and slot.canBeLocked then
            entry.vars = entry.vars or {}
            entry.vars.canBeLocked = true
        end
        items[k] = entry and toItem(entry) or 'empty'
        placeholders[k] = {
            slot = k,
            item = slot.item,
            category = slot.category,
            canBeLocked = slot.canBeLocked,
            placeholder = slot.placeholder and ('./fbwl/assets/inventory/character/%s.svg'):format(slot.placeholder) or ''
        }
    end
    if items[1] == 'empty' then items[1] = virtualOutfit() or 'empty' end
    return { type = 'character', owner = ownerOf('clothes-'), noPed = false, items = items, placeholders = placeholders }
end

local function maxWeight()
    local character = Joqer.PlayerData.character
    return character and character.meta and character.meta.grandSac and Config.GrandInventaire or Config.MaxWeight
end

RegisterNetEvent('joqer:inventaire:bigBag', function(enabled)
    local character = Joqer.PlayerData.character
    if character and character.meta then character.meta.grandSac = enabled end
end)

local function buildLayouts()
    local items = {}
    for slot = 1, SLOTS do
        local entry = findSlot(slot)
        items[slot] = entry and toItem(entry) or 'empty'
    end
    return {
        { type = 'inventory', owner = ownerOf('character-'), title = 'Sac', size = 'full', items = items, maxWeight = maxWeight(), quickSlots = true, sortButton = true },
        buildCharacter(),
        panel or { type = 'givetocharacter', owner = 'givetocharacter' }
    }
end

local function sendCharacterState()
    local ped = PlayerPedId()
    local hunger, thirst = Joqer.Joueur.GetNeeds()
    local maxHealth = math.max(1, GetEntityMaxHealth(ped) - 100)
    Joqer.SendNUI(UI.NEEDS, { food = math.floor(hunger * 10), water = math.floor(thirst * 10) })
    Joqer.SendNUI(UI.CHARACTER_STATE, {
        health = math.max(0, math.min(100, math.floor((GetEntityHealth(ped) - 100) * 100 / maxHealth))),
        armor = GetPedArmour(ped)
    })
end

local function refresh()
    if isOpen then Joqer.SendNUI(UI.LAYOUTS, buildLayouts()) end
end

Joqer.Inventaire = Joqer.Inventaire or {}

function Joqer.Inventaire.SetPanel(layout, onMove)
    panel, panelMove = layout, onMove
    refresh()
end

function Joqer.Inventaire.Count(name)
    local total = 0
    for _, entry in ipairs(inventory) do
        if entry.name == name and entry.slot <= SLOTS then total = total + entry.count end
    end
    return total
end

function Joqer.Inventaire.IsOpen()
    return isOpen
end

local function applyPiece(ped, category, value)
    local id, tex = math.floor(tonumber(value.id) or 0), math.floor(tonumber(value.tex) or 0)
    local prop, component = Config.ClothesProps[category], Config.ClothesComponents[category]
    if prop then
        if id >= 0 then SetPedPropIndex(ped, prop, id, tex, true) else ClearPedProp(ped, prop) end
    elseif component then
        SetPedComponentVariation(ped, component, id, tex, 0)
    end
end

local function spawnClone(source, clothes)
    local ped = ClonePed(source, false, false, true)
    SetEntityInvincible(ped, true)
    SetPedCanBeTargetted(ped, false)
    SetPedHearingRange(ped, 0.0)
    SetPedSeeingRange(ped, 0.0)
    SetPedFleeAttributes(ped, 0, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityAsMissionEntity(ped, true, true)
    SetEntityCollision(ped, false, false)
    SetPedMotionBlur(ped, false)
    FreezeEntityPosition(ped, true)
    ClearPedTasksImmediately(ped)
    for category, value in pairs(clothes or {}) do
        if type(value) == 'table' then applyPiece(ped, category, value) end
    end
    return ped
end

local function nearbyPlayers()
    local coords = GetEntityCoords(PlayerPedId())
    local found = {}
    for _, player in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(player)
        if player ~= PlayerId() and IsEntityVisible(ped) then
            local distance = #(GetEntityCoords(ped) - coords)
            if distance < Config.GiveDistance then found[#found + 1] = { player = player, distance = distance } end
        end
    end
    table.sort(found, function(a, b) return a.distance < b.distance end)
    local players = {}
    for i = 1, math.min(#found, Config.PreviewMaxOthers) do players[i] = found[i].player end
    return players
end

local function drawText(text, x, y)
    SetTextFont(4)
    SetTextScale(0.4, 0.4)
    SetTextCentre(true)
    SetTextColour(255, 255, 255, 255)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

local function previewLoop()
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 90.0, false, 2)
    local anim = Config.PreviewAnim
    local peds, others, nextScan = {}, {}, 0
    local keepInput
    RequestAnimDict(anim.dict)
    while isOpen do
        giveTarget = nil
        local wantedKeepInput = not Joqer.NUIInputFocused
        if keepInput == nil or (wantedKeepInput ~= keepInput and IsDisabledControlReleased(0, 25) and IsDisabledControlReleased(0, 24)) then
            keepInput = wantedKeepInput
            Joqer.SetFocus(FOCUS, true, true, keepInput)
        end
        for _, control in ipairs(DISABLED_CONTROLS) do DisableControlAction(0, control, true) end
        if GetGameTimer() >= nextScan then
            nextScan = GetGameTimer() + 1000
            others = panel and {} or nearbyPlayers()
        end
        local camCoords = GetFinalRenderedCamCoord()
        SetCamCoord(cam, camCoords.x, camCoords.y, camCoords.z)
        local camRot = GetFinalRenderedCamRot(2)
        SetCamRot(cam, -camRot.x, camRot.y, camRot.z + 180.0, 2)
        local right, forward, up, origin = GetCamMatrix(cam)
        local wanted = { myself = { source = PlayerPedId(), offset = vector2(0.0, 0.08), size = 0.5, clothes = hoverClothes } }
        for i, player in ipairs(others) do
            local column, row = (i - 1) % 4, (i - 1) // 4
            wanted['other' .. player] = {
                source = GetPlayerPed(player),
                offset = vector2(-0.5 + column * -0.2, 0.35 + row * -0.4),
                size = 0.2,
                serverId = GetPlayerServerId(player)
            }
        end
        for key, preview in pairs(peds) do
            if not wanted[key] or (key == 'myself' and cloneDirty) then
                DeleteEntity(preview.ped)
                peds[key] = nil
            end
        end
        cloneDirty = false
        local cursorX, cursorY = GetDisabledControlNormal(0, 239), GetDisabledControlNormal(0, 240)
        local visible = GetEntitySpeed(PlayerPedId()) <= 30.0
        for key, want in pairs(wanted) do
            local preview = peds[key]
            if not preview and DoesEntityExist(want.source) then
                preview = { ped = spawnClone(want.source, want.clothes), animated = false }
                peds[key] = preview
            end
            if preview then
                local ped = preview.ped
                if not preview.animated and HasAnimDictLoaded(anim.dict) then
                    TaskPlayAnim(ped, anim.dict, anim.clip, 9999.0, 9999.0, -1, 1, 0, false, false, false)
                    preview.animated = true
                end
                local at = origin + forward * -1.6 + right * want.offset.x + up * want.offset.y
                local f, r, u = forward * want.size, right * want.size, up * want.size
                SetEntityMatrix(ped, f.x, f.y, f.z, r.x, r.y, r.z, u.x, u.y, u.z, at.x, at.y, at.z)
                SetEntityVisible(ped, visible, false)
                if want.serverId then
                    local onScreen, screenX, screenY = GetScreenCoordFromWorldCoord(at.x, at.y, at.z)
                    if onScreen and math.abs(screenX - cursorX) < 0.15 * want.size and math.abs(screenY - cursorY) < 0.6 * want.size then
                        giveTarget = want.serverId
                        drawText('Donner à', screenX, screenY)
                    end
                end
            end
        end
        SetHidofOverride(true, true, 0.0, 0.0, 10000.0, 10000.0)
        Wait(0)
    end
    SetHidofOverride(false, true, 0.5, 2.5, 0.0, 0.5)
    for _, preview in pairs(peds) do DeleteEntity(preview.ped) end
    DestroyCam(cam, false)
    RemoveAnimDict(anim.dict)
end

local function setOpen(open)
    if isOpen == open then return end
    isOpen = open
    if open then
        Joqer.SendNUI(UI.ITEM_TYPES, buildItemTypes())
        sendCharacterState()
        Joqer.SendNUI(UI.LAYOUTS, buildLayouts())
        CreateThread(previewLoop)
    else
        panel, panelMove = nil, nil
        hoverClothes = nil
        giveTarget = nil
    end
    Joqer.SendNUI(UI.SET_VISIBLE, open)
    Joqer.SetFocus(FOCUS, open, true)
end

function Joqer.Inventaire.Close()
    setOpen(false)
end

local function useSlot(slot)
    local entry = findSlot(slot)
    local def = entry and JoqerConfig.Items and JoqerConfig.Items[entry.name]
    if slot > SLOTS or (def and def.clothes) then
        TriggerServerEvent('joqer:inventaire:equip', slot)
        return
    end
    if def and def.action then return TriggerServerEvent('joqer:inventaire:use', slot) end
    if not def or not (def.hunger or def.thirst) or Joqer.IsInProgress() then return end
    if isOpen then setOpen(false) end
    CreateThread(function()
        local anim = (def.thirst or 0) > (def.hunger or 0) and Config.DrinkAnim or Config.EatAnim
        local ped = PlayerPedId()
        RequestAnimDict(anim.dict)
        while not HasAnimDictLoaded(anim.dict) do Wait(0) end
        TaskPlayAnim(ped, anim.dict, anim.clip, 8.0, -8.0, Config.UseDurationMs, 49, 0, false, false, false)
        RemoveAnimDict(anim.dict)
        Wait(Config.UseDurationMs)
        if not IsEntityDead(ped) then TriggerServerEvent('joqer:inventaire:use', slot) end
    end)
end

RegisterCommand('inventaire', function()
    if not Joqer.IsLoaded() or not Joqer.IsNUIReady() or IsPauseMenuActive() then return end
    if isOpen then return setOpen(false) end
    if Joqer.HasFocus() or Joqer.IsMenuOpen() then return end
    if IsEntityDead(PlayerPedId()) then return Joqer.Notify('Vous êtes occupé...', 'error') end
    setOpen(true)
end, false)

RegisterKeyMapping('inventaire', 'Ouvrir l\'inventaire', 'keyboard', Config.Key)

local quickFilled = {}

CreateThread(function()
    while true do
        if isOpen or not Joqer.IsLoaded() or not next(quickFilled) then
            Wait(500)
        else
            Wait(0)
            for key, control in ipairs(QUICK_SLOT_CONTROLS) do
                if quickFilled[key] then
                    DisableControlAction(0, control, true)
                    if (IsControlJustPressed(0, control) or IsDisabledControlJustPressed(0, control))
                        and not IsEntityDead(PlayerPedId()) and not IsNuiFocused() then
                        HudWeaponWheelIgnoreSelection()
                        useSlot(key)
                    end
                end
            end
        end
    end
end)

RegisterNetEvent('joqer:inventaire:update', function(data)
    inventory = data or {}
    quickFilled = {}
    for key in ipairs(QUICK_SLOT_CONTROLS) do
        if findSlot(key) then quickFilled[key] = true end
    end
    refresh()
end)

RegisterNetEvent('joqer:inventaire:itemNotification', function(name, quantity)
    local def = JoqerConfig.Items and JoqerConfig.Items[name]
    notificationId = notificationId % 255 + 1
    Joqer.SendNUI(UI.ITEM_NOTIFICATION, {
        id = notificationId,
        item = name,
        img = def and def.image or '',
        formatname = def and def.label or '?',
        quantity = quantity,
        time = 5000
    })
end)

RegisterNetEvent('joqer:inventaire:skin', function(skin)
    Joqer.Joueur.ApplySkin(PlayerPedId(), skin)
    local character = Joqer.PlayerData.character
    if character and type(character.appearance) == 'table' then character.appearance.skin = skin end
    cloneDirty = true
end)

RegisterNetEvent('joqer:inventaire:dress', function(duration)
    if Joqer.IsInProgress() then return end
    CreateThread(function()
        Joqer.Progress(tonumber(duration) or Config.DressPieceMs, { anim = Config.DressAnim })
    end)
end)

Joqer.RegisterNUI(UI.CLOSED, function()
    setOpen(false)
end)

Joqer.RegisterNUI(UI.DOUBLE_CLICK, function(data)
    local moved = data and data.movedItem
    local slot = type(moved) == 'table' and slotOf(moved.owner, moved.index)
    if slot and slot <= SLOTS then TriggerServerEvent('joqer:inventaire:merge', slot) end
end)

Joqer.RegisterNUI(UI.ITEM_ACTION, function(data)
    local slot = type(data) == 'table' and data.actionIndex == 'use' and slotOf(data.owner, data.index)
    if slot then useSlot(slot) end
end)

Joqer.RegisterNUI(UI.QUICK_MOVE, function(data)
    local moved = data and data.movedItem
    local slot = type(moved) == 'table' and slotOf(moved.owner, moved.index)
    local def = type(moved) == 'table' and JoqerConfig.Items[moved.item]
    if slot and def and def.clothes then
        useSlot(slot)
        return ''
    end
    return 'moved'
end)

Joqer.RegisterNUI(UI.RENAME, function(data)
    local slot = type(data) == 'table' and slotOf(data.owner, data.index)
    if slot and type(data.name) == 'string' then TriggerServerEvent('joqer:inventaire:rename', slot, data.name) end
end)

Joqer.RegisterNUI(UI.CLOTH_LOCK, function(data)
    local index = type(data) == 'table' and math.tointeger(tonumber(data.index) or -1)
    if index and index >= 0 and index < #CLOTHES then TriggerServerEvent('joqer:inventaire:lock', SLOTS + index + 1) end
end)

Joqer.RegisterNUI(UI.CLOTHES_HOVER, function(data)
    local slot = type(data) == 'table' and slotOf(data.owner, data.index)
    local entry = slot and findSlot(slot)
    local vars = entry and entry.vars
    if vars and type(vars.clothes) == 'table' and GetHashKey(vars.pedModel or '') == GetEntityModel(PlayerPedId()) then
        hoverClothes = vars.clothes
        cloneDirty = true
    end
end)

Joqer.RegisterNUI(UI.CLOTHES_UNHOVER, function()
    if hoverClothes then
        hoverClothes = nil
        cloneDirty = true
    end
end)

local function moveItem(data)
    if panelMove and type(data) == 'table' and panelMove(data) then return end
    local moved, target = data and data.movedItem, data and data.droppedTo
    local fromSlot = type(moved) == 'table' and slotOf(moved.owner, moved.index)
    if not fromSlot or type(target) ~= 'table' then return refresh() end
    local quantity = tonumber(data.quantity)
    if target.dropType == 'use' then
        refresh()
        useSlot(fromSlot)
    elseif target.dropType == 'case' then
        local toSlot = slotOf(target.owner, target.index)
        if not toSlot then return refresh() end
        TriggerServerEvent('joqer:inventaire:move', fromSlot, toSlot, quantity)
    elseif target.dropType == 'drop' then
        TriggerServerEvent('joqer:inventaire:drop', fromSlot, quantity)
    elseif target.dropType == 'givetocharacter' then
        local player = giveTarget
        giveTarget = nil
        if not player then
            refresh()
            return false
        end
        TriggerServerEvent('joqer:inventaire:give', player, fromSlot, quantity)
    else
        refresh()
    end
end

Joqer.RegisterNUI(UI.MOVE_ITEM, moveItem)
Joqer.RegisterNUI(UI.PLACE_ITEM, moveItem)

for _, action in ipairs(IGNORED) do
    Joqer.RegisterNUI(action, function() end)
end
