Joqer.IdCard = {}

local ITEM = 'idcard'
local REGISTRATION_ITEM = 'card_grise'
local VEHICLE_IMAGE = 'https://cfx-nui-joqer/web/img/vignette.svg'
local SHOW_RANGE = 4.0
local DESK_RANGE = 10.0
local PHOTO_TIMEOUT_MS = 60000
local Donnees = JoqerConfig.Donnees
local MAX_BYTES = Donnees.Photos.MaxKo * 1024
local QUOTA_BYTES = Donnees.Photos.QuotaMo * 1024 * 1024
local DIR = ('@%s/photos/'):format(Donnees.Resource)
local B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

local KINDS = {
    jpg = { mime = 'image/jpeg', magic = function(s) return s:byte(1) == 0xFF and s:byte(2) == 0xD8 and s:byte(3) == 0xFF end },
    png = { mime = 'image/png', magic = function(s) return s:sub(1, 8) == '\137PNG\r\n\26\n' end },
    webp = { mime = 'image/webp', magic = function(s) return s:sub(1, 4) == 'RIFF' and s:sub(9, 12) == 'WEBP' end }
}

local ALIASES = { jpeg = 'jpg', jpe = 'jpg' }

local B64_INDEX = {}
for i = 1, #B64 do B64_INDEX[B64:byte(i)] = i - 1 end

local pending = {}
local lastPhoto = {}
local stored = {}
local used = 0

local function unbase64(text)
    text = text:gsub('[^%w%+/]', '')
    local out = {}
    for i = 1, #text, 4 do
        local a, b, c, d = B64_INDEX[text:byte(i)], B64_INDEX[text:byte(i + 1) or 0], B64_INDEX[text:byte(i + 2) or 0], B64_INDEX[text:byte(i + 3) or 0]
        if not a or not b then break end
        local v = (a << 18) | (b << 12) | ((c or 0) << 6) | (d or 0)
        out[#out + 1] = string.char(v >> 16) .. (c and string.char((v >> 8) & 255) or '') .. (d and string.char(v & 255) or '')
    end
    return table.concat(out)
end

local function publicBase()
    local explicit = GetConvar('joqer_upload_public', '')
    if explicit ~= '' then return (explicit:gsub('/+$', '')) end
    local web = GetConvar('web_baseUrl', '')
    if web ~= '' and not web:find('deprecated') then
        if not web:find('^https?://') then web = 'https://' .. web end
        return (web:gsub('/+$', '')) .. '/' .. GetCurrentResourceName()
    end
    return 'https://' .. GetCurrentResourceName()
end

local function removePhoto(name)
    if not stored[name] or not os.remove(DIR .. name) then return end
    used = used - stored[name]
    stored[name] = nil
end

function Joqer.IdCard.DeletePhotos(charId, kept)
    local prefix = ('p%d_'):format(charId)
    local names = {}
    for name in pairs(stored) do
        if name:sub(1, #prefix) == prefix and not (kept and kept[name]) then names[#names + 1] = name end
    end
    for _, name in ipairs(names) do removePhoto(name) end
end

local function nameOf(url)
    return type(url) == 'string' and url:match('/img/([%w_]+%.%w+)$') or nil
end

local function dropOldPhotos(character)
    local kept = {}
    local joueur = type(character.meta.joueur) == 'table' and character.meta.joueur or {}
    local profile = nameOf(joueur.mugshot)
    if profile then kept[profile] = true end
    for _, entry in pairs(character.inventory or {}) do
        local name = type(entry) == 'table' and type(entry.vars) == 'table' and nameOf(entry.vars.url)
        if name then kept[name] = true end
    end
    Joqer.IdCard.DeletePhotos(character.id, kept)
end

local function photoDelay(src)
    local player = Joqer.GetPlayer(src)
    local last = player and lastPhoto[player.license]
    if not last then return 0 end
    return math.max(0, Donnees.Photos.DelaiSecondes - (os.time() - last))
end

local function mayTakePhoto(src)
    local delay = photoDelay(src)
    if delay > 0 then
        Joqer.Notify(src, ('Patientez encore %d s avant une nouvelle photo.'):format(delay), 'error')
        return false
    end
    local player = Joqer.GetPlayer(src)
    if not player then return false end
    lastPhoto[player.license] = os.time()
    return true
end

local function storePhoto(src, charId, photo)
    if type(photo) ~= 'string' then return nil end
    local mime, encoded = photo:match('^data:(image/[%w%+%-]+);base64,(.+)$')
    if not encoded or #encoded > MAX_BYTES * 4 / 3 + 4 then return nil end
    local ext = mime:match('^image/(%w+)'):lower()
    ext = ALIASES[ext] or ext
    local bytes = unbase64(encoded)
    if not KINDS[ext] or not KINDS[ext].magic(bytes) then return nil end
    if used + #bytes > QUOTA_BYTES then
        Joqer.Log('idcard', '%s : photo refusée, quota de %d Mo atteint', src, Donnees.Photos.QuotaMo)
        return nil
    end
    local name = ('p%d_%d_%08x.%s'):format(charId, os.time(), math.random(0, 0x7FFFFFFF), ext)
    if not SaveResourceFile(Donnees.Resource, 'photos/' .. name, bytes, #bytes) then
        Joqer.Log('idcard', '%s : photo %s non enregistrée, écriture impossible dans %s', src, name, Donnees.Resource)
        return nil
    end
    stored[name] = #bytes
    used = used + #bytes
    Joqer.Log('idcard', '%s : photo %s stockée (%d Ko)', src, name, math.floor(#bytes / 1024))
    return publicBase() .. '/img/' .. name
end

local function setMugshot(character, url, keep)
    character.meta.joueur = type(character.meta.joueur) == 'table' and character.meta.joueur or {}
    if keep and character.meta.joueur.mugshot then return end
    character.meta.joueur.mugshot = url
end

local function isCardItem(name)
    local def = JoqerConfig.Items[name]
    return def ~= nil and def.action == 'idcards'
end

local function cardsOf(marker)
    local cards = type(marker.actionDetails) == 'table' and marker.actionDetails.cards
    if type(cards) == 'table' and next(cards) then return cards end
    return { [ITEM] = true }
end

local function deskOf(src, markerId)
    local marker = Joqer.Markers.Get(markerId)
    if not marker or marker.action ~= 'self_idcard' or type(marker.position) ~= 'table' then return nil end
    local p = marker.position
    if (p.routing or 0) ~= GetPlayerRoutingBucket(src) or #(GetEntityCoords(GetPlayerPed(src)) - vector3(p.x, p.y, p.z)) > DESK_RANGE then
        Joqer.Notify(src, 'trop loin du bureau')
        return nil
    end
    return marker
end

function Joqer.IdCard.Give(src, name, extra)
    local character = Joqer.GetCharacter(src)
    if not character then
        Joqer.Notify(src, 'aucun personnage chargé : carte indisponible')
        return
    end
    if Joqer.Inventaire.GetCount(src, name) > 0 then
        Joqer.Notify(src, 'tu as déjà cette carte')
        return
    end
    local vars = {
        characterId = character.id,
        firstname = character.firstname,
        lastname = character.lastname,
        dob = character.birthdate,
        sex = character.sex == 'f' and 2 or 1,
        insertTime = os.time() * 1000
    }
    for key, value in pairs(extra or {}) do vars[key] = value end
    if not Joqer.Inventaire.AddItem(src, name, 1, vars) then
        Joqer.Notify(src, 'inventaire plein : impossible de délivrer la carte')
        return
    end
    Joqer.Log('idcard', '%s : carte %s délivrée à %s %s (personnage #%d)', src, name, tostring(character.firstname), tostring(character.lastname), character.id)
    return true
end

function Joqer.IdCard.GiveRegistration(src, vehicle, holder)
    local character = holder or Joqer.GetCharacter(src)
    if not character then return end
    local added = Joqer.Inventaire.AddItem(src, REGISTRATION_ITEM, 1, {
        characterId = character.id,
        firstname = character.firstname,
        lastname = character.lastname,
        dob = character.birthdate,
        sex = character.sex == 'f' and 2 or 1,
        extraData = vehicle.plate,
        carCardOf = vehicle.id,
        model = vehicle.model,
        url = VEHICLE_IMAGE,
        insertTime = os.time() * 1000
    })
    if not added then
        Joqer.Notify(src, 'inventaire plein : carte grise non délivrée')
        return
    end
    Joqer.Log('idcard', '%s : carte grise du véhicule #%d délivrée', src, vehicle.id)
    return true
end

local function viewersAround(src)
    local viewers = { src }
    local from, bucket = GetEntityCoords(GetPlayerPed(src)), GetPlayerRoutingBucket(src)
    for _, id in ipairs(GetPlayers()) do
        local target = tonumber(id)
        local ped = target ~= src and GetPlayerPed(target) or 0
        if ped ~= 0 and GetPlayerRoutingBucket(target) == bucket and #(GetEntityCoords(ped) - from) <= SHOW_RANGE then
            viewers[#viewers + 1] = target
        end
    end
    return viewers
end

function Joqer.IdCard.Show(src, entry)
    if type(entry.vars) ~= 'table' then return end
    TriggerClientEvent('joqer:idcard:playShowAnim', src)
    local title = entry.name == REGISTRATION_ITEM and 'Carte grise' or JoqerConfig.Items[entry.name] and JoqerConfig.Items[entry.name].label or 'Carte d\'identité'
    for _, target in ipairs(viewersAround(src)) do
        TriggerClientEvent('joqer:idcard:open', target, { item = entry.name, vars = entry.vars }, title, 'San Andreas')
    end
end

RegisterNetEvent('joqer:idcard:requestCard', function(markerId, name)
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or type(name) ~= 'string' or pending[src] then return end
    local marker = deskOf(src, markerId)
    if not marker or not cardsOf(marker)[name] or not isCardItem(name) then return end
    if Joqer.Inventaire.GetCount(src, name) > 0 then
        Joqer.Notify(src, 'tu as déjà cette carte')
        return
    end
    if not mayTakePhoto(src) then return end
    local request = { charId = character.id, item = name }
    pending[src] = request
    TriggerClientEvent('joqer:idcard:takeMugshot', src)
    SetTimeout(PHOTO_TIMEOUT_MS, function()
        if pending[src] == request then pending[src] = nil end
    end)
end)

RegisterNetEvent('joqer:idcard:mugshot', function(photo)
    local src = source
    local request = pending[src]
    pending[src] = nil
    local character = Joqer.GetCharacter(src)
    if not request or not character or character.id ~= request.charId then return end
    local url = storePhoto(src, character.id, photo)
    if not request.item then
        if not url then
            Joqer.Notify(src, 'photo impossible', 'error')
            return
        end
        setMugshot(character, url, false)
        dropOldPhotos(character)
        Joqer.SaveCharacter(src)
        TriggerClientEvent('joqer:idcard:mugshotStored', src, url)
        return
    end
    if not url then Joqer.Notify(src, 'photo impossible : carte délivrée sans photo') end
    if url then setMugshot(character, url, true) end
    Joqer.IdCard.Give(src, request.item, { url = url })
    dropOldPhotos(character)
end)

RegisterNetEvent('joqer:idcard:retakePhoto', function()
    local src = source
    local character = Joqer.GetCharacter(src)
    if not character or pending[src] or not mayTakePhoto(src) then return end
    local request = { charId = character.id }
    pending[src] = request
    TriggerClientEvent('joqer:idcard:takeMugshot', src)
    SetTimeout(PHOTO_TIMEOUT_MS, function()
        if pending[src] == request then pending[src] = nil end
    end)
end)

AddEventHandler('playerDropped', function()
    pending[source] = nil
end)

SetHttpHandler(function(req, res)
    local name = req.method == 'GET' and (req.path or ''):gsub('%?.*$', ''):match('^/img/([%w_]+%.%w+)$')
    local kind = name and KINDS[name:match('%.(%w+)$')]
    local file = kind and io.open(DIR .. name, 'rb')
    if not file then
        res.writeHead(404, { ['Content-Type'] = 'text/plain; charset=utf-8' })
        res.send('inconnu')
        return
    end
    local data = file:read('a')
    file:close()
    res.writeHead(200, { ['Content-Type'] = kind.mime, ['X-Content-Type-Options'] = 'nosniff', ['Cache-Control'] = 'public, max-age=31536000, immutable' })
    res.send(data)
end)

CreateThread(function()
    local directory = io.readdir(DIR)
    if directory then
        for name in directory:lines() do
            local file = name:match('^p%d+_[%w_]+%.%w+$') and io.open(DIR .. name, 'rb')
            if file then
                stored[name] = file:seek('end') or 0
                used = used + stored[name]
                file:close()
            end
        end
    end
    Joqer.Markers.RegisterAction('self_idcard', function(src, marker)
        TriggerClientEvent('joqer:idcard:openDesk', src, marker.markerId, cardsOf(marker))
    end)
    Joqer.Inventaire.RegisterAction('idcards', Joqer.IdCard.Show)
end)
