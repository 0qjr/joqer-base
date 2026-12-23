Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Joueur.Shops
local SET_VAR = '3dbb313aba5862b1df1b7e2c1fab0daa08ff031f6b8871d9806fffe7229ef038'
local OUTFIT_ADDED = '196dd754206dee60875e5a43e2dd52b6fca2c3d3179b144f188a117838cc20ee'
local OUTFIT_DELETED = 'afbde48673ed87a18e0c91dbc0781c456c9e9a02d96fa2e5a11f7b87e4f8210a'
local FAVORITES_KVP = 'clothes_favorites'
local HANDS_UP_DICT, HANDS_UP_CLIP = 'missminuteman_1ig_2', 'handsup_base'

local CB = {
    BUY_PIECE = 'a043fe50e5d53c6986ac5abf5715dc4f156389995dcf7d6ce680559cd3d6fe4c',
    HANDS_UP = 'dd965fc6a367a151ea5a7c23b9b6fc1f7fa45ff25a754317a3a01152602c5f30',
    RETRIEVE_OUTFIT = 'c786df653189e23c38c64c315d664ecdbdcac40528adcea3fbc2079f78ba80d1',
    WEAR_OUTFIT = '641be04902b861697d9f8922575466c195c481294cb1757e43963e5f280a1818',
    DELETE_OUTFIT = '2162d5b2821fbb22a3b3b421eafa1aff3df28956a260a9f2271cb4752117c2e5',
    FETCH_OUTFITS = 'f868081017c2bc885c121dd30a9f44a81bafd556fed8b05786c7749eebc2fd47',
    CREATE_OUTFIT = '03ddcea6dcd17ef6aabd3d3ba3f1388a0c4e611dce6d09184ca5d0b4afcf8d0f',
    REORDER_OUTFITS = 'dc6694c2e1786f62ca83ab241cb045ecee6620713e5548e91e0c762ef994a61c',
    FETCH_FAVORITES = 'a69aa222577565a8c0db29d9f1143a1bc44102d546210d5bf870a275a662f04a',
    SAVE_FAVORITES = 'f25b53052db66ea14a0665784ce9503119f441e8ed54aaaab64a3165a101e912'
}

RegisterNetEvent('joqer:joueur:openShop', function(mode, skin, prices)
    if type(skin) ~= 'table' or Joqer.Joueur.InCreator() then
        TriggerServerEvent('joqer:joueur:shopCancel')
        return
    end
    for key, value in pairs(type(prices) == 'table' and prices or {}) do
        Joqer.SendNUI(SET_VAR, { key = key, value = value })
    end
    Joqer.Joueur.OpenShop(mode, skin)
end)

RegisterNetEvent('joqer:joueur:outfitSaved', function(id, outfit)
    if Joqer.Joueur.InCreator() then Joqer.SendNUI(OUTFIT_ADDED, { clotheId = id, data = outfit }) end
end)

RegisterNetEvent('joqer:joueur:outfitDeleted', function(id)
    if Joqer.Joueur.InCreator() then Joqer.SendNUI(OUTFIT_DELETED, { clotheId = id }) end
end)

Joqer.RegisterNUI(CB.FETCH_OUTFITS, function()
    if not Joqer.Joueur.InCreator() then return { clothes = {} } end
    return Joqer.TriggerCallback('joqer:joueur:outfits') or { clothes = {} }
end)

Joqer.RegisterNUI(CB.CREATE_OUTFIT, function(data)
    if Joqer.Joueur.InCreator() and type(data) == 'table' then
        TriggerServerEvent('joqer:joueur:saveOutfit', data.name, data.data)
    end
    return true
end)

Joqer.RegisterNUI(CB.WEAR_OUTFIT, function(data)
    if Joqer.Joueur.InCreator() and type(data) == 'table' then
        TriggerServerEvent('joqer:joueur:wearOutfit', data.clotheId)
    end
    return true
end)

Joqer.RegisterNUI(CB.RETRIEVE_OUTFIT, function(data)
    if Joqer.Joueur.InCreator() and type(data) == 'table' then
        TriggerServerEvent('joqer:joueur:takeOutfit', data.clotheId)
    end
    return true
end)

Joqer.RegisterNUI(CB.DELETE_OUTFIT, function(data)
    if Joqer.Joueur.InCreator() and type(data) == 'table' then
        TriggerServerEvent('joqer:joueur:deleteOutfit', data.clotheId)
    end
    return true
end)

Joqer.RegisterNUI(CB.REORDER_OUTFITS, function(data)
    if Joqer.Joueur.InCreator() and type(data) == 'table' then
        TriggerServerEvent('joqer:joueur:reorderOutfits', data.clotheIds)
    end
    return true
end)

Joqer.RegisterNUI(CB.BUY_PIECE, function(data)
    if Joqer.Joueur.InCreator() and type(data) == 'table' then
        TriggerServerEvent('joqer:joueur:buyPieces', data)
    end
    return true
end)

Joqer.RegisterNUI(CB.HANDS_UP, function()
    local ped = PlayerPedId()
    if IsEntityPlayingAnim(ped, HANDS_UP_DICT, HANDS_UP_CLIP, 3) then
        StopEntityAnim(ped, HANDS_UP_CLIP, HANDS_UP_DICT, 3)
    else
        RequestAnimDict(HANDS_UP_DICT)
        while not HasAnimDictLoaded(HANDS_UP_DICT) do
            Wait(0)
        end
        TaskPlayAnim(ped, HANDS_UP_DICT, HANDS_UP_CLIP, 2.0, 2.0, -1, 1, 0, false, false, false)
        RemoveAnimDict(HANDS_UP_DICT)
    end
    return true
end)

Joqer.RegisterNUI(CB.FETCH_FAVORITES, function()
    local raw = GetResourceKvpString(FAVORITES_KVP)
    local ok, favorites = pcall(json.decode, raw or '')
    return ok and type(favorites) == 'table' and favorites or {}
end)

Joqer.RegisterNUI(CB.SAVE_FAVORITES, function(data)
    if type(data) == 'table' then SetResourceKvp(FAVORITES_KVP, json.encode(data)) end
    return true
end)

local blips = {}

local function excluded(name)
    local lower = tostring(name or ''):lower()
    for _, word in ipairs(Config.Blips.Exclude) do
        if lower:find(word, 1, true) then return true end
    end
    return false
end

local function refreshBlips()
    for _, blip in ipairs(blips) do
        RemoveBlip(blip)
    end
    blips = {}
    local ids = {}
    for id, marker in pairs(Joqer.Markers.All()) do
        if Config.Blips.Kinds[marker.action] then ids[#ids + 1] = id end
    end
    table.sort(ids)
    local placed = {}
    for _, id in ipairs(ids) do
        local marker = Joqer.Markers.Get(id)
        local kind = Config.Blips.Kinds[marker.action]
        local p = marker.position
        if type(p) == 'table' and tonumber(p.x) and tonumber(p.y) and (tonumber(p.routing) or 0) == 0 and not excluded(marker.name) then
            local near = false
            for _, other in ipairs(placed) do
                if other.action == marker.action and (other.x - p.x) ^ 2 + (other.y - p.y) ^ 2 <= Config.Blips.MergeRadius ^ 2 then
                    near = true
                    break
                end
            end
            if not near then
                placed[#placed + 1] = { action = marker.action, x = p.x, y = p.y }
                local blip = AddBlipForCoord(p.x + 0.0, p.y + 0.0, (tonumber(p.z) or 0.0) + 0.0)
                SetBlipSprite(blip, kind.sprite)
                SetBlipColour(blip, kind.color)
                SetBlipScale(blip, 0.5)
                SetBlipDisplay(blip, 2)
                Joqer.SetBlipName(blip, kind.name)
                blips[#blips + 1] = blip
            end
        end
    end
end

AddEventHandler('joqer:markers:changed', refreshBlips)
