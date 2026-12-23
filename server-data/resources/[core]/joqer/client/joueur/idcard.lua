local UI_SHOW = '89360c5c8eaf6676f395d80ddd5a7a7aea8f996aa87b147cf3550150548c5adf'
local UI_SET_RIGHT_SIDE = 'e8e12cc4f7223548b6c378c2fd586c3800b0b69f45ae46606979a9b18f346125'
local UI_HIDE = '7cb183cdb707ed3cd1926f95caeb07f5bcf29e848a2634cac0c8fd43ec031100'

local SHOW_MS = 8000
local STUDIO_POS = vector4(1.0, 0.0, 500.0, 90.0)
local STUDIO_CAM = vector3(-0.957, 0.0, 501.43)
local STUDIO_FOCUS = vector3(1.0, 0.0, 501.5)
local BACKDROP_OFFSET = 0.5
local BACKDROP_SIZE = 5.0
local POSE_DICT = 'anim@amb@nightclub@peds@'
local POSE_CLIP = 'rcmme_amanda1_stand_loop_cop'
local PROVIDERS = { 'screencapture', 'screenshot-basic' }
local CAPTURE_OPTIONS = { encoding = 'jpeg', quality = 0.8, maxWidth = 1280, maxHeight = 720 }
local CAPTURE_TIMEOUT_MS = 12000
local CAPTURE_ATTEMPTS = 3
local UPLOAD_BPS = 1000000

local shown = {}
local capturing = false
local showingCard = false

local function refresh()
    local cards = {}
    for key, card in pairs(shown) do
        card.cardRef = key
        cards[#cards + 1] = card
    end
    Joqer.SendNUI(UI_SHOW, cards)
    Joqer.SendNUI(UI_SET_RIGHT_SIDE, true)
end

local function loadDict(name)
    RequestAnimDict(name)
    local deadline = GetGameTimer() + 5000
    while not HasAnimDictLoaded(name) and GetGameTimer() < deadline do Wait(0) end
    return HasAnimDictLoaded(name)
end

local function loadModel(model)
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(0) end
    return HasModelLoaded(model)
end

local function provider()
    for _, name in ipairs(PROVIDERS) do
        if GetResourceState(name) == 'started' then return name end
    end
end

local function captureOnce(name)
    local p = promise.new()
    SetTimeout(CAPTURE_TIMEOUT_MS, function() p:resolve(false) end)
    local ok = pcall(function()
        exports[name]:requestScreenshot(CAPTURE_OPTIONS, function(data)
            p:resolve(type(data) == 'string' and data:find('^data:image/[%w%+%-]+;base64,.') and data or false)
        end)
    end)
    if not ok then p:resolve(false) end
    return Citizen.Await(p)
end

local function screenshot()
    local name = provider()
    if not name then return false end
    for attempt = 1, CAPTURE_ATTEMPTS do
        local data = captureOnce(name)
        if data then return data end
        if attempt < CAPTURE_ATTEMPTS then Wait(300) end
    end
    return false
end

local function takeMugshot()
    if capturing then return false end
    capturing = true
    TriggerEvent('joqer:monde:disableWeather', 'mugshot', true)
    NetworkOverrideClockTime(18, 0, 0)
    SetWeatherTypePersist('FOGGY')
    SetWeatherTypeNow('FOGGY')
    SetWeatherTypeNowPersist('FOGGY')

    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    RequestCollisionAtCoord(STUDIO_CAM.x, STUDIO_CAM.y, STUDIO_CAM.z)
    SetFocusPosAndVel(STUDIO_CAM.x, STUDIO_CAM.y, STUDIO_CAM.z, 0.0, 0.0, 0.0)
    SetCamCoord(cam, STUDIO_CAM.x, STUDIO_CAM.y, STUDIO_CAM.z)
    SetCamFov(cam, 30.0)
    PointCamAtCoord(cam, STUDIO_FOCUS.x, STUDIO_FOCUS.y, STUDIO_FOCUS.z)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, true)

    local clone = ClonePed(PlayerPedId(), false, false, true)
    SetEntityCoords(clone, STUDIO_POS.x, STUDIO_POS.y, STUDIO_POS.z, false, false, false, false)
    SetEntityHeading(clone, STUDIO_POS.w)
    if loadDict(POSE_DICT) then
        TaskPlayAnim(clone, POSE_DICT, POSE_CLIP, 999999.0, 9999999.0, -1, 1, 0, false, false, false)
        RemoveAnimDict(POSE_DICT)
    end
    SetPedComponentVariation(clone, 6, 2, 0, 0)
    SetPedComponentVariation(clone, 1, 0, 0, 0)
    SetPedGravity(clone, false)
    SetPedCanPlayAmbientAnims(clone, false)
    SetPedCanPlayAmbientIdles(clone, false, false)
    SetFacialIdleAnimOverride(clone, 'mood_Normal_1', nil)
    SetEntityHasGravity(clone, false)
    FreezeEntityPosition(clone, true)

    local lit = true
    CreateThread(function()
        local x, y, z = STUDIO_POS.x + BACKDROP_OFFSET, STUDIO_POS.y, STUDIO_POS.z
        while lit do
            DrawLightWithRange(STUDIO_CAM.x, STUDIO_CAM.y, STUDIO_CAM.z, 255, 255, 255, 10.0, 0.5)
            DrawPoly(x, y - BACKDROP_SIZE, z - BACKDROP_SIZE, x, y - BACKDROP_SIZE, z + BACKDROP_SIZE, x, y + BACKDROP_SIZE, z - BACKDROP_SIZE, 0, 0, 0, 255)
            DrawPoly(x, y + BACKDROP_SIZE, z - BACKDROP_SIZE, x, y - BACKDROP_SIZE, z + BACKDROP_SIZE, x, y + BACKDROP_SIZE, z + BACKDROP_SIZE, 0, 0, 0, 255)
            if IsPedFalling(clone) then
                ClearPedTasksImmediately(clone)
                TaskPlayAnim(clone, POSE_DICT, POSE_CLIP, 999999.0, 9999999.0, -1, 1, 0, false, false, false)
            end
            Wait(0)
        end
    end)

    Wait(1200)
    local deadline = GetGameTimer() + 4000
    while DoesEntityExist(clone) and GetGameTimer() < deadline and not HaveAllStreamingRequestsCompleted(clone) do Wait(50) end

    local data = screenshot()

    lit = false
    DeleteEntity(clone)
    ClearFocus()
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(cam, false)
    TriggerEvent('joqer:monde:disableWeather', 'mugshot', false)
    capturing = false
    return data
end

RegisterNetEvent('joqer:idcard:openDesk', function(markerId, cards)
    if type(cards) ~= 'table' then return end
    local items = {}
    for name, def in pairs(JoqerConfig.Items) do
        if def.action == 'idcards' and cards[name] then
            items[#items + 1] = {
                type = 'button',
                name = def.label,
                description = 'Obtenir sa carte',
                onSelect = function()
                    TriggerServerEvent('joqer:idcard:requestCard', markerId, name)
                end
            }
        end
    end
    Joqer.OpenMenu({ title = 'Cartes', subtitle = 'Création de carte', items = items })
end)

RegisterNetEvent('joqer:idcard:takeMugshot', function()
    CreateThread(function()
        TriggerLatentServerEvent('joqer:idcard:mugshot', UPLOAD_BPS, takeMugshot() or false)
    end)
end)

RegisterNetEvent('joqer:idcard:open', function(card, title, subtitle)
    if type(card) ~= 'table' or type(card.vars) ~= 'table' then return end
    local def = JoqerConfig.Items[card.item]
    if not def or def.action ~= 'idcards' then return end
    local vars = card.vars
    local firstname, lastname = vars.firstname or '?', vars.lastname or '?'
    local key = card.item .. firstname .. lastname .. (vars.dob or '?') .. (vars.extraData or '')
    local showTime = GetGameTimer()
    local sex
    if vars.sex ~= nil then sex = (vars.sex == 1 or vars.sex == true) and 'M' or 'F' end
    shown[key] = {
        showTime = showTime,
        title = title,
        subtitle = subtitle,
        characterId = vars.characterId,
        cardType = card.item,
        url = vars.url,
        carCard = card.item == 'card_grise',
        extraDataTitle = vars.extraData and (card.item == 'card_grise' and 'Plaque' or 'Autre') or nil,
        extraData = vars.extraData,
        name = firstname .. ' ' .. lastname,
        sex = sex,
        dob = vars.dob,
        insertTime = vars.insertTime,
        signature = firstname:sub(1, 1) .. ' ' .. lastname:sub(1, 1),
        color = 'purple'
    }
    refresh()
    SetTimeout(SHOW_MS, function()
        if shown[key] and shown[key].showTime == showTime then
            shown[key] = nil
            refresh()
        end
    end)
end)

RegisterNetEvent('joqer:idcard:playShowAnim', function()
    if showingCard then return end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) then return end
    showingCard = true
    local dict, clip, model = 'paper_1_rcm_alt1-9', 'player_one_dual-9', GetHashKey('prop_franklin_dl')
    if loadDict(dict) and loadModel(model) then
        local coords = GetEntityCoords(ped)
        local prop = CreateObject(model, coords.x, coords.y, coords.z + 0.2, true, true, false)
        SetModelAsNoLongerNeeded(model)
        AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, 57005), 0.1, 0.02, -0.03, -90.0, 170.0, 79.0, true, true, false, true, 1, true)
        TaskPlayAnim(ped, dict, clip, 3.0, 3.0, -1, 49, 0, false, false, false)
        local endTime = GetGameTimer() + 5000
        while GetGameTimer() < endTime and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) do Wait(100) end
        StopAnimTask(ped, dict, clip, 3.0)
        RemoveAnimDict(dict)
        DeleteEntity(prop)
    end
    showingCard = false
end)

Joqer.RegisterNUI(UI_HIDE, function(data)
    local key = type(data) == 'table' and data.cardRef
    if type(key) == 'string' and shown[key] then
        shown[key] = nil
        refresh()
    end
end)
