local Config = JoqerConfig.Social

local ACCENTS = {
    ['à'] = 'a', ['â'] = 'a', ['ä'] = 'a', ['é'] = 'e', ['è'] = 'e', ['ê'] = 'e', ['ë'] = 'e',
    ['î'] = 'i', ['ï'] = 'i', ['ô'] = 'o', ['ö'] = 'o', ['ù'] = 'u', ['û'] = 'u', ['ü'] = 'u', ['ç'] = 'c',
    ['À'] = 'a', ['Â'] = 'a', ['É'] = 'e', ['È'] = 'e', ['Ê'] = 'e', ['Î'] = 'i', ['Ô'] = 'o', ['Ù'] = 'u', ['Û'] = 'u', ['Ç'] = 'c'
}

local function forbiddenTerm(text)
    if not Config.Filter.enabled then return nil end
    local flat = text:lower()
    for accented, plain in pairs(ACCENTS) do flat = flat:gsub(accented, plain) end
    flat = ' ' .. flat:gsub('[^%w]+', ' ') .. ' '
    for _, term in ipairs(Config.Filter.terms) do
        if flat:find(' ' .. term .. ' ', 1, true) then return term end
    end
    return nil
end

local function normalize(text)
    if type(text) ~= 'string' then return nil end
    text = text:gsub('%c', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    if text == '' or #text > Config.MeMaxLength then return nil end
    if not text:find('^%*') then
        if not text:lower():find('^la personne') then
            text = 'La personne ' .. text:sub(1, 1):lower() .. text:sub(2)
        end
        text = '*' .. text .. '*'
    end
    return text
end

function Joqer.Me(src, text, duration)
    local normalized = normalize(text)
    if not normalized then return false end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    duration = tonumber(duration) or Config.MeDurationMs
    local stamp = GetGameTimer()
    local state = Entity(ped).state
    state:set('me3d', { text = normalized, duration = duration, stamp = stamp }, true)
    SetTimeout(duration, function()
        if not DoesEntityExist(ped) then return end
        local current = Entity(ped).state.me3d
        if current and current.stamp == stamp then
            Entity(ped).state:set('me3d', nil, true)
        end
    end)
    Joqer.Log('social', '%s : /me %s', src, normalized:sub(1, 80))
    return true
end

Joqer.Social = {}

function Joqer.Social.Refuse(src, text)
    local term = forbiddenTerm(text)
    if not term then return false end
    Joqer.Log('social', '%s : ban automatique (terme : %s)', src, term)
    Joqer.Ban(src, Config.Filter.banSeconds, Config.Filter.reason)
    return true
end

local function playerMe(src, text)
    if not Joqer.GetCharacter(src) or type(text) ~= 'string' or Joqer.Social.Refuse(src, text) then return end
    Joqer.Me(src, text)
end

RegisterCommand('me', function(src, args)
    if src == 0 then return end
    local text = table.concat(args, ' ')
    if text == '' then
        Joqer.Notify(src, 'Usage : /me <texte>', 'error')
        return
    end
    playerMe(src, text)
end, false)

RegisterNetEvent('joqer:social:me', function(text)
    playerMe(source, text)
end)

AddEventHandler('joqer:core:playerDropped', function(src, player, reason)
    local character = player.character
    local ped = GetPlayerPed(src)
    if not character or not ped or ped == 0 or Joqer.Monde.Actif('masquer_deconnexions') then return end
    local coords = GetEntityCoords(ped)
    if coords.x == 0.0 and coords.y == 0.0 then return end
    local why = tostring(reason or ''):gsub('%c', ' '):sub(1, 60)
    local text = why ~= '' and ('[%d] Déconnexion : %s'):format(character.id, why) or ('[%d] Déconnexion'):format(character.id)
    local bucket = GetPlayerRoutingBucket(src)
    local position = vector3(coords.x, coords.y, coords.z + 0.2)
    for id in pairs(Joqer.GetPlayers()) do
        if id ~= src and GetPlayerRoutingBucket(id) == bucket then
            TriggerClientEvent('joqer:social:disconnect3d', id, text, position, Config.DisconnectDurationMs)
        end
    end
end)
