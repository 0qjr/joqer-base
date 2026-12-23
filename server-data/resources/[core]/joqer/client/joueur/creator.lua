Joqer.Joueur = Joqer.Joueur or {}

local UI = {
    LIMITATION = '7f7bdfb25e31cbc2bc18f53897f69923450c25462e01210af1e830b120a87ea0',
    CHARACTER = '85cdccbe51353056d8db31324e3aeeda867ab9b5fc59b3eb70325005b6845790',
    TATTOO_ZONES = '0efff3b71612f19b90457512c6e4b6184f924da4a40144c9ac01a1499003d395',
    SKIN = '7c096454ad103214e7d9c4d1d08cb255efb40f5c65b9583fdba938e92976ebba',
    INSTRUCTIONS = '2cff24edcd22e0b4198c65ebcf1716ad30f98c57ab5ecbd8cf79391929d8ba07'
}

local CB = {
    FINISH = '248615773068810f48660578659b9d8327253e04d4bf37495c4222141f0db14e',
    APPLY_SKIN = '784b2ceabe4a887b70e8dd5cd86aa3a3bbb37b89c31d912e06ed7f318ec6fa0e',
    CAMERA = 'b503137542f58744890c0587355d9fb48fce1ed3fb7820a7db66f31dde2c521d',
    MAX_VALUES = '7260311d0c7368008eee4221e3b1f1e2b11ec38c726de76703dab7aca470222c',
    CHANGE_SEX = '1ae01f085a6cf20f038b62b10fe9f732cf2dbb97830d693d2e03f0aaf0157899',
    CATEGORY = 'dd09f830d1760f5d009b5641eb8a4f303c16232386e8969f3cbd036cf838497e',
    TATTOO_TRACK = '494180faf2f5e1389e7991afd8641421cffe16ee071bd0959d8c84f00db8bf79',
    ROTATE = '82d541d05f2aeb2011ebb563fbca21744c39bd0876dbdde218fc41c191983b10'
}

local IGNORED_CB = {
    '7477e58120e94fb22eb1a9d1114bccf30ef13d0b7fb46c5021ee9d59d1ab2cc0',
    'd1ecded47eb98f397f5915ce82e4a22fb507d043bff3fa2466bd27d9ddf24322',
    '12162809638e1c79e53e2332e0012d1065bafe125c326724cd663e501154ede2',
    '78d864c7aa6165c9831cbe2a996f40c4e067a9d561514ff22d2a3664bdff8d63',
    'a166891ea29db2b1f24df58c1455ec003f06ad24844f6b1d69619e099966c03a',
    '6fa0c3058a9a235311bdceaa43c442ae8eb3920daf27a9c2792baec6eee2fb1f',
    '88bf78ca39033a3561bdbe49549f5038a697b840ec80cef0efbf1f76f2d42d87',
    '1965cf6870b9896c0e0edb65fed926de2f6dfaf7aa410f595e96116f7f140088',
    '032c11c9228e5f269615a23463c5513be3527c37365aee6d43028ad70cd87160',
    '8553d3d3c967bb83b9cd874c1cbd329a09e699284693bfcd265c7eff3f94ce45',
    'db397c3f21299e639d7e3a2df92a5136f2b6a0f92ad5ea101e7bedf25b47cbc9',
    '43dce0ef3cf856de44c02454d0fe9a754df8b4f20956cb7742b709a68c856730'
}

local CAMERAS = {
    BODY = { offset = vector3(0.0, 2.8, 0.3), pointAt = vector3(0.0, 0.0, 0.0) },
    HEAD = { offset = vector3(0.0, 1.0, 0.65), pointAt = vector3(0.0, 0.0, 0.6) },
    CHEST = { offset = vector3(0.0, 1.0, 0.0), pointAt = vector3(0.0, 0.0, 0.0) },
    ARMS = { offset = vector3(0.0, 1.0, 0.0), pointAt = vector3(0.0, 0.0, 0.0) },
    HEAD_EARS = { offset = vector3(0.0, 1.0, 0.65), pointAt = vector3(0.0, 0.0, 0.65) },
    BODY_BACK = { offset = vector3(0.0, 1.0, 0.0), pointAt = vector3(0.0, 0.0, 0.0) }
}
local CAMERA_FOV = 45.0
local PANEL_WIDTH_RATIO = 0.31
local TATTOO_BONES = {
    ZONE_HEAD = 31086, ZONE_TORSO = 24818, ZONE_LEFT_ARM = 61163, ZONE_RIGHT_ARM = 28252, ZONE_LEFT_LEG = 63931, ZONE_RIGHT_LEG = 36864
}
local TEXTURE_REPEAT_MS = 500

local CONTROL = {
    ATTACK = 24, LOOK_LEFT = 52, LOOK_RIGHT = 51, ROTATE = 66,
    TEXTURE_NEXT = 175, TEXTURE_PREV = 174, ZOOM_IN = 241, ZOOM_OUT = 242,
    WHEEL_NEXT = 14, WHEEL_PREV = 15
}

local creator = nil
local camera = nil
local headshot = nil
local anchor = nil
local cameraName = 'BODY'
local zoom = 1.0
local height = 0.0
local category = nil

local function placePed()
    local ped = PlayerPedId()
    local position = JoqerConfig.Joueur.CreatorPosition
    FreezeEntityPosition(ped, true)
    NewLoadSceneStartSphere(position.x, position.y, position.z, 50.0, 0)
    RequestCollisionAtCoord(position.x, position.y, position.z)
    SetEntityCoordsNoOffset(ped, position.x, position.y, position.z, false, false, false)
    local deadline = GetGameTimer() + 10000
    local interior = GetInteriorAtCoords(position.x, position.y, position.z)
    if interior ~= 0 then
        PinInteriorInMemory(interior)
        while not IsInteriorReady(interior) and GetGameTimer() < deadline do
            Wait(0)
        end
    end
    while (not HasCollisionLoadedAroundEntity(ped) or (IsNewLoadSceneActive() and not IsNewLoadSceneLoaded())) and GetGameTimer() < deadline do
        Wait(0)
    end
    NewLoadSceneStop()
    local found, groundZ = GetGroundZFor_3dCoord(position.x, position.y, position.z + 1.0, false)
    if found then
        SetEntityCoordsNoOffset(ped, position.x, position.y, groundZ + 1.0, false, false, false)
    end
    SetEntityHeading(ped, position.w)
    SetEntityVisible(ped, true, false)
    SetEntityInvincible(ped, true)
    DisplayRadar(false)
    return ped
end

local function fromAnchor(offset)
    local rad = math.rad(anchor.w)
    local sin, cos = math.sin(rad), math.cos(rad)
    return anchor.x + offset.x * cos - offset.y * sin, anchor.y + offset.x * sin + offset.y * cos, anchor.z + offset.z + height
end

local function pointCamera(name)
    if not anchor then return end
    cameraName = CAMERAS[name] and name or cameraName
    local settings = CAMERAS[cameraName]
    local first = camera == nil
    if first then
        camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    end
    SetCamCoord(camera, fromAnchor(settings.pointAt + (settings.offset - settings.pointAt) * zoom))
    PointCamAtCoord(camera, fromAnchor(settings.pointAt))
    SetCamFov(camera, CAMERA_FOV)
    if first then
        SetCamActive(camera, true)
        RenderScriptCams(true, true, 500, true, true)
    end
end

local function key(control)
    return GetControlInstructionalButton(0, control, true)
end

local function showInstructions()
    Joqer.SendNUI(UI.INSTRUCTIONS, {
        { { key(CONTROL.LOOK_LEFT), key(CONTROL.LOOK_RIGHT) }, 'Regarder gauche/droite' },
        { { key(CONTROL.ROTATE) }, 'Tourner le personnage' },
        { { key(CONTROL.TEXTURE_NEXT), key(CONTROL.TEXTURE_PREV) }, 'Texture préc/suivante' },
        { { key(CONTROL.WHEEL_NEXT), key(CONTROL.WHEEL_PREV) }, 'Zoom' }
    })
end

local function changeTexture(step)
    local skin = creator and creator.skin
    local entry = skin and category and ((skin.drawables or {})[category] or (skin.props or {})[category])
    if type(entry) ~= 'table' then return end
    local id = math.floor(tonumber(entry.did or entry.pid) or -1)
    local texture = math.floor(tonumber(entry.tex) or 0) + step
    if id < 0 or texture < 0 or texture > Joqer.Joueur.MaxValues(PlayerPedId(), category, id).maxTex then return end
    entry.tex = texture
    Joqer.Joueur.ApplySkin(PlayerPedId(), skin)
    Joqer.SendNUI(UI.SKIN, skin)
end

local function creatorLoop()
    local drag = nil
    local textureAt = 0
    local ownId = PlayerId()
    while creator do
        local ped = PlayerPedId()
        for _, player in ipairs(GetActivePlayers()) do
            if player ~= ownId then
                SetEntityLocallyInvisible(GetPlayerPed(player))
            end
        end
        DisableAllControlActions(0)
        if not Joqer.NUIInputFocused then
            local cursorX, cursorY = GetNuiCursorPosition()
            local width = GetActiveScreenResolution()
            local inScene = cursorX / width > PANEL_WIDTH_RATIO
            local side = IsDisabledControlPressed(0, CONTROL.LOOK_LEFT) and -1.2 or IsDisabledControlPressed(0, CONTROL.LOOK_RIGHT) and 1.2 or 0.0
            local target = GetOffsetFromEntityInWorldCoords(ped, side, 0.5, 0.7)
            TaskLookAtCoord(ped, target.x, target.y, target.z, 1100, 0, 2)
            if IsDisabledControlJustPressed(0, CONTROL.ATTACK) and inScene then
                drag = { x = cursorX, y = cursorY, heading = GetEntityHeading(ped), height = height }
            end
            if IsDisabledControlJustReleased(0, CONTROL.ATTACK) then
                drag = nil
            end
            if drag and IsDisabledControlPressed(0, CONTROL.ATTACK) then
                SetEntityHeading(ped, drag.heading + (cursorX - drag.x) * 0.5)
                local nextHeight = drag.height + (cursorY - drag.y) * 0.002
                if nextHeight > -1.4 and nextHeight < 0.5 then
                    height = nextHeight
                end
                pointCamera()
            end
            if inScene and IsDisabledControlJustPressed(0, CONTROL.ZOOM_IN) then
                zoom = math.max(0.2, zoom - 0.2)
                pointCamera()
            elseif inScene and IsDisabledControlJustPressed(0, CONTROL.ZOOM_OUT) then
                zoom = math.min(1.0, zoom + 0.2)
                pointCamera()
            end
            local now = GetGameTimer()
            for _, step in ipairs({ 1, -1 }) do
                local control = step == 1 and CONTROL.TEXTURE_NEXT or CONTROL.TEXTURE_PREV
                if IsDisabledControlJustPressed(0, control) or (IsDisabledControlPressed(0, control) and now - textureAt > TEXTURE_REPEAT_MS) then
                    textureAt = now
                    changeTexture(step)
                end
            end
        end
        Wait(0)
    end
end

local function showCreator()
    Joqer.SendNUI(UI.LIMITATION, 'CREATION')
    Joqer.SendNUI(UI.CHARACTER, creator)
    Joqer.SetFocus('joueur', true, true, true)
    showInstructions()
end

function Joqer.Joueur.OpenCreator()
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do
        Wait(0)
    end
    local model = JoqerConfig.Joueur.Models.m
    Joqer.Joueur.SetModel(model)
    local ped = placePed()
    Joqer.FermerChargement()
    Wait(500)
    local coords = GetEntityCoords(ped)
    anchor = vector4(coords.x, coords.y, coords.z, JoqerConfig.Joueur.CreatorPosition.w)
    creator = {
        model = model,
        sexe = 'M',
        firstname = '',
        lastname = '',
        nationality = '',
        dateofbirth = '',
        backgroundUrl = '',
        medicTraits = { specificities = {}, allergies = {}, diseases = {}, addictions = {}, bloodType = 'A+' },
        skin = Joqer.Joueur.ReadSkin(ped)
    }
    cameraName, zoom, height, category = 'BODY', 1.0, 0.0, nil
    pointCamera('BODY')
    showCreator()
    CreateThread(creatorLoop)
    DoScreenFadeIn(500)
end

local function undressForTattoo()
    local naked = JoqerConfig.Inventaire.NakedComponents[creator.model]
    if creator.shop ~= 'TATTOO' or not naked then return end
    local ped = PlayerPedId()
    for component, category in pairs({ [3] = 'torsos', [4] = 'pants', [6] = 'shoes', [8] = 'undershirts', [11] = 'jackets', [9] = 'vests', [10] = 'decals' }) do
        SetPedComponentVariation(ped, component, naked[category] or 0, 0, 0)
    end
end

local function openEdition(limitation, skin, shop)
    if creator then return end
    local character = Joqer.PlayerData.character or {}
    local appearance = type(character.appearance) == 'table' and character.appearance or {}
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    FreezeEntityPosition(ped, true)
    DisplayRadar(false)
    anchor = vector4(coords.x, coords.y, coords.z, GetEntityHeading(ped))
    skin = skin or Joqer.Joueur.ReadSkin(ped)
    creator = {
        edit = true,
        shop = shop,
        original = json.decode(json.encode(skin)),
        model = appearance.model or JoqerConfig.Joueur.Models[character.sex] or JoqerConfig.Joueur.Models.m,
        sexe = character.sex == 'f' and 'F' or 'M',
        firstname = character.firstname or '',
        lastname = character.lastname or '',
        nationality = '',
        dateofbirth = character.birthdate or '',
        backgroundUrl = '',
        medicTraits = { specificities = {}, allergies = {}, diseases = {}, addictions = {}, bloodType = 'A+' },
        skin = skin
    }
    cameraName, zoom, height, category = 'BODY', 1.0, 0.0, nil
    pointCamera('BODY')
    Joqer.SendNUI(UI.LIMITATION, limitation)
    Joqer.SendNUI(UI.CHARACTER, creator)
    Joqer.SetFocus('joueur', true, true, true)
    showInstructions()
    undressForTattoo()
    CreateThread(creatorLoop)
end

function Joqer.Joueur.OpenEditor()
    openEdition('EDITION_WITHOUT_CLOTHES')
end

function Joqer.Joueur.OpenShop(mode, skin)
    openEdition(mode, skin, mode)
end

function Joqer.Joueur.InCreator()
    return creator ~= nil
end

local function closeCreator()
    if creator and creator.edit then
        FreezeEntityPosition(PlayerPedId(), false)
    end
    Joqer.SendNUI(UI.INSTRUCTIONS, {})
    Joqer.SetFocus('joueur', false)
    DisplayRadar(true)
    RenderScriptCams(false, false, 0, true, true)
    if camera then
        DestroyCam(camera, false)
    end
    camera, anchor, creator = nil, nil, nil
    if headshot then
        UnregisterPedheadshot(headshot)
        headshot = nil
    end
end

Joqer.RegisterNUI(CB.APPLY_SKIN, function(skin)
    if not creator or type(skin) ~= 'table' then return end
    creator.skin = skin
    Joqer.Joueur.ApplySkin(PlayerPedId(), skin)
    undressForTattoo()
end)

local tracking = false
Joqer.RegisterNUI(CB.TATTOO_TRACK, function(data)
    local enabled = creator ~= nil and type(data) == 'table' and data.enabled == true
    if tracking == enabled then return true end
    tracking = enabled
    if not enabled then return true end
    CreateThread(function()
        while tracking and creator do
            local ped, zones = PlayerPedId(), {}
            for zone, bone in pairs(TATTOO_BONES) do
                local at = GetPedBoneCoords(ped, bone, 0.0, 0.0, 0.0)
                local visible, x, y = GetScreenCoordFromWorldCoord(at.x, at.y, at.z)
                if visible then zones[zone] = { x = x, y = y } end
            end
            Joqer.SendNUI(UI.TATTOO_ZONES, zones)
            Wait(30)
        end
        tracking = false
    end)
    return true
end)

Joqer.RegisterNUI(CB.CAMERA, function(data)
    if creator and type(data) == 'table' then
        pointCamera(data.cam)
    end
end)

Joqer.RegisterNUI(CB.MAX_VALUES, function(data)
    if type(data) ~= 'table' or type(data.internalCategory) ~= 'string' then
        return { max = -1, maxTex = 0 }
    end
    return Joqer.Joueur.MaxValues(PlayerPedId(), data.internalCategory, math.floor(tonumber(data.id) or -1))
end)

Joqer.RegisterNUI(CB.CHANGE_SEX, function(data)
    if not creator or type(data) ~= 'table' then return end
    if creator.edit then return { model = creator.model, skin = creator.skin } end
    local sexe = data.sexe == 'F' and 'F' or 'M'
    local model = JoqerConfig.Joueur.Models[sexe:lower()]
    Joqer.Joueur.SetModel(model)
    local ped = placePed()
    creator.sexe, creator.model, creator.skin = sexe, model, Joqer.Joueur.ReadSkin(ped)
    return { model = model, skin = creator.skin }
end)

Joqer.RegisterNUI(CB.CATEGORY, function(data)
    category = type(data) == 'table' and type(data.internalCategory) == 'string' and data.internalCategory or nil
end)

Joqer.RegisterNUI(CB.ROTATE, function(data)
    if not creator or type(data) ~= 'table' then return end
    local ped = PlayerPedId()
    SetEntityHeading(ped, GetEntityHeading(ped) + (tonumber(data.delta) or 0.0))
end)

Joqer.RegisterNUI('joqer:joueur:headshot', function()
    if not creator then return {} end
    local handle = RegisterPedheadshot(PlayerPedId())
    local deadline = GetGameTimer() + 3000
    while not IsPedheadshotReady(handle) and GetGameTimer() < deadline do
        Wait(0)
    end
    if not IsPedheadshotReady(handle) or not IsPedheadshotValid(handle) then
        UnregisterPedheadshot(handle)
        return {}
    end
    if headshot then UnregisterPedheadshot(headshot) end
    headshot = handle
    local txd = GetPedheadshotTxdString(handle)
    return { url = ('https://nui-img/%s/%s'):format(txd, txd) }
end)

Joqer.RegisterNUI(CB.FINISH, function(data)
    if not creator or type(data) ~= 'table' then return false end
    if creator.shop then
        if data.cancel then
            TriggerServerEvent('joqer:joueur:shopCancel')
        else
            Joqer.TriggerCallback('joqer:joueur:shopFinish', { skin = data.skin })
        end
        closeCreator()
        return true
    end
    if creator.edit then
        local skin = not data.cancel and Joqer.TriggerCallback('joqer:joueur:saveSkin', data.skin)
        if type(skin) ~= 'table' then
            skin = creator.original
            TriggerServerEvent('joqer:joueur:closeEditor')
        end
        Joqer.Joueur.ApplySkin(PlayerPedId(), skin)
        if Joqer.PlayerData.character and type(Joqer.PlayerData.character.appearance) == 'table' then
            Joqer.PlayerData.character.appearance.skin = skin
        end
        closeCreator()
        return true
    end
    if data.cancel then
        showCreator()
        return
    end
    local result = Joqer.TriggerCallback('joqer:joueur:create', {
        sexe = data.sexe,
        model = data.model,
        firstname = data.firstname,
        lastname = data.lastname,
        dateofbirth = data.dateofbirth,
        nationality = data.nationality,
        medicTraits = data.medicTraits,
        skin = data.skin
    })
    if type(result) ~= 'table' or not result.character then return false end
    closeCreator()
    CreateThread(function()
        Joqer.Joueur.Spawn(result.character)
    end)
    return true
end)

for _, action in ipairs(IGNORED_CB) do
    Joqer.RegisterNUI(action, function() end)
end

RegisterNetEvent('joqer:joueur:openEditor', function()
    Joqer.Joueur.OpenEditor()
end)

Joqer.RegisterClientCallback('joqer:joueur:isPedModel', function(model)
    if type(model) ~= 'string' then return false end
    local hash = GetHashKey(model)
    return IsModelInCdimage(hash) ~= false and IsModelAPed(hash) ~= false
end)

RegisterNetEvent('joqer:joueur:setPed', function(model)
    local ped = Joqer.Joueur.SetModel(model)
    local character = Joqer.PlayerData.character
    local appearance = character and type(character.appearance) == 'table' and character.appearance
    if appearance and appearance.skin and (model == JoqerConfig.Joueur.Models.m or model == JoqerConfig.Joueur.Models.f) then
        Joqer.Joueur.ApplySkin(ped, appearance.skin)
    end
end)
