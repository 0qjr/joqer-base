Joqer.Joueur = Joqer.Joueur or {}

local COMPONENTS = {
    face = 0, masks = 1, hair = 2, torsos = 3, pants = 4, bags = 5,
    shoes = 6, necks = 7, undershirts = 8, vests = 9, decals = 10, jackets = 11
}
local PROPS = { hats = 0, glasses = 1, earrings = 2, watches = 6, bracelets = 7 }
local OVERLAYS = {
    facialHair = 1, eyebrows = 2, aging = 3, makeup = 4, blush = 5, complextion = 6,
    sunDamage = 7, lipstick = 8, molesOrFrekles = 9, chestHair = 10, bodyBlemishes = 11, bodyBlemishes2 = 12
}
local OVERLAY_COLOR_TYPE = { [1] = 1, [2] = 1, [10] = 1, [4] = 2, [5] = 2, [8] = 2 }

local function int(value)
    return math.floor(tonumber(value) or 0)
end

local function float(value, default)
    return (tonumber(value) or default) + 0.0
end

function Joqer.Joueur.LoadModel(model)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return nil end
    RequestModel(hash)
    while not HasModelLoaded(hash) do
        Wait(0)
    end
    return hash
end

function Joqer.Joueur.SetModel(model)
    local hash = Joqer.Joueur.LoadModel(model) or Joqer.Joueur.LoadModel(JoqerConfig.Joueur.Models.m)
    SetPlayerModel(PlayerId(), hash)
    SetModelAsNoLongerNeeded(hash)
    local ped = PlayerPedId()
    SetPedDefaultComponentVariation(ped)
    return ped
end

function Joqer.Joueur.ReadSkin(ped)
    local overlay = {}
    for key, index in pairs(OVERLAYS) do
        overlay[key] = {
            opacity = 1.0, value = -1, firstColour = 0, secondColour = 0,
            numValues = GetPedHeadOverlayNum(index), colourType = OVERLAY_COLOR_TYPE[index] or 0
        }
    end
    local drawables = { hairSecondary = { did = -1, tex = 0 } }
    for key, component in pairs(COMPONENTS) do
        drawables[key] = { did = GetPedDrawableVariation(ped, component), tex = GetPedTextureVariation(ped, component) }
    end
    drawables.hair.hairColor = 0
    drawables.hair.highlight = 0
    local props = {}
    for key, prop in pairs(PROPS) do
        props[key] = { pid = GetPedPropIndex(ped, prop), tex = math.max(0, GetPedPropTextureIndex(ped, prop)) }
    end
    local faceFeatures = {}
    for i = 1, 20 do
        faceFeatures[i] = 0.0
    end
    return {
        scars = {},
        tattoos = {},
        headblend = {
            shapeFirst = 0, shapeSecond = 0, shapeThird = 0, skinFirst = 0, skinSecond = 0, skinThird = 0,
            shapeMix = 0.5, skinMix = 0.5, thirdMix = 0.0, hasParent = false
        },
        eyeColor = -1,
        overlay = overlay,
        drawables = drawables,
        props = props,
        faceFeatures = faceFeatures
    }
end

local function addDecorations(ped, list)
    if type(list) ~= 'table' then return end
    for _, decoration in pairs(list) do
        if type(decoration) == 'table' and type(decoration.collection) == 'string' and type(decoration.overlay) == 'string' then
            AddPedDecorationFromHashes(ped, joaat(decoration.collection), joaat(decoration.overlay))
        end
    end
end

function Joqer.Joueur.ApplySkin(ped, skin)
    if type(skin) ~= 'table' then return end
    local blend = skin.headblend
    if type(blend) == 'table' then
        SetPedHeadBlendData(ped, int(blend.shapeFirst), int(blend.shapeSecond), int(blend.shapeThird),
            int(blend.skinFirst), int(blend.skinSecond), int(blend.skinThird),
            float(blend.shapeMix, 0.5), float(blend.skinMix, 0.5), float(blend.thirdMix, 0.0), false)
    end
    if type(skin.faceFeatures) == 'table' then
        for i, value in ipairs(skin.faceFeatures) do
            SetPedFaceFeature(ped, i - 1, float(value, 0.0))
        end
    end
    if int(skin.eyeColor) >= 0 then
        SetPedEyeColor(ped, int(skin.eyeColor))
    end
    if type(skin.overlay) == 'table' then
        for key, index in pairs(OVERLAYS) do
            local overlay = skin.overlay[key]
            if type(overlay) == 'table' then
                local value = int(overlay.value)
                SetPedHeadOverlay(ped, index, value >= 0 and value or 255, float(overlay.opacity, 1.0))
                if OVERLAY_COLOR_TYPE[index] then
                    SetPedHeadOverlayColor(ped, index, OVERLAY_COLOR_TYPE[index], int(overlay.firstColour), int(overlay.secondColour))
                end
            end
        end
    end
    local drawables = type(skin.drawables) == 'table' and skin.drawables or {}
    for key, component in pairs(COMPONENTS) do
        local drawable = drawables[key]
        if type(drawable) == 'table' and int(drawable.did) >= 0 then
            SetPedComponentVariation(ped, component, int(drawable.did), int(drawable.tex), 0)
        end
    end
    if type(drawables.hair) == 'table' then
        SetPedHairColor(ped, int(drawables.hair.hairColor), int(drawables.hair.highlight))
    end
    if type(skin.props) == 'table' then
        for key, prop in pairs(PROPS) do
            local item = skin.props[key]
            if type(item) == 'table' then
                if int(item.pid) >= 0 then
                    SetPedPropIndex(ped, prop, int(item.pid), int(item.tex), true)
                else
                    ClearPedProp(ped, prop)
                end
            end
        end
    end
    ClearPedDecorations(ped)
    addDecorations(ped, skin.tattoos)
    addDecorations(ped, skin.scars)
    if type(drawables.hair) == 'table' then
        addDecorations(ped, { drawables.hair.tattoo })
    end
end

function Joqer.Joueur.MaxValues(ped, category, id)
    local component, prop, overlay = COMPONENTS[category], PROPS[category], OVERLAYS[category]
    if component then
        return {
            max = GetNumberOfPedDrawableVariations(ped, component) - 1,
            maxTex = id >= 0 and math.max(0, GetNumberOfPedTextureVariations(ped, component, id) - 1) or 0
        }
    elseif prop then
        return {
            max = GetNumberOfPedPropDrawableVariations(ped, prop) - 1,
            maxTex = id >= 0 and math.max(0, GetNumberOfPedPropTextureVariations(ped, prop, id) - 1) or 0
        }
    elseif overlay then
        return { max = GetPedHeadOverlayNum(overlay) - 1, maxTex = 0 }
    end
    return { max = -1, maxTex = 0 }
end
