Joqer.PlayerData = { group = 'user', character = nil, money = { cash = 0, bank = 0 } }

local CALLBACK_TIMEOUT_MS = 10000

function Joqer.IsLoaded()
    return Joqer.PlayerData.character ~= nil
end

local pending = {}
local nextRequestId = 0

function Joqer.TriggerCallback(name, ...)
    nextRequestId = nextRequestId + 1
    local requestId = nextRequestId
    local p = promise.new()
    pending[requestId] = p
    TriggerServerEvent('joqer:core:callback', name, requestId, ...)
    SetTimeout(CALLBACK_TIMEOUT_MS, function()
        if pending[requestId] then
            pending[requestId] = nil
            p:resolve({ n = 0 })
        end
    end)
    local result = Citizen.Await(p)
    return table.unpack(result, 1, result.n)
end

RegisterNetEvent('joqer:core:callbackResult', function(requestId, ...)
    local p = pending[requestId]
    if not p then return end
    pending[requestId] = nil
    p:resolve(table.pack(...))
end)

local clientCallbacks = {}

function Joqer.RegisterClientCallback(name, fn)
    clientCallbacks[name] = fn
end

RegisterNetEvent('joqer:core:clientCallback', function(name, requestId, ...)
    local fn = clientCallbacks[name]
    if not fn then
        TriggerServerEvent('joqer:core:clientCallbackResult', requestId)
        return
    end
    local result = table.pack(pcall(fn, ...))
    if not result[1] then
        print(('^1[joqer:core] erreur dans le callback client %s : %s^0'):format(name, tostring(result[2])))
        TriggerServerEvent('joqer:core:clientCallbackResult', requestId)
        return
    end
    TriggerServerEvent('joqer:core:clientCallbackResult', requestId, table.unpack(result, 2, result.n))
end)

RegisterNetEvent('joqer:core:session', function(session)
    Joqer.PlayerData.group = session.group
    Joqer.SendPermission()
end)

RegisterNetEvent('joqer:core:characterLoaded', function(character)
    Joqer.PlayerData.character = character
    Joqer.PlayerData.money = { cash = character.cash, bank = character.bank }
end)

RegisterNetEvent('joqer:core:characterUnloaded', function()
    Joqer.PlayerData.character = nil
    Joqer.PlayerData.money = { cash = 0, bank = 0 }
end)

RegisterNetEvent('joqer:core:money', function(money)
    Joqer.PlayerData.money = money
    if Joqer.PlayerData.character then
        Joqer.PlayerData.character.cash = money.cash
        Joqer.PlayerData.character.bank = money.bank
    end
end)

RegisterNetEvent('joqer:core:groupChanged', function(group)
    Joqer.PlayerData.group = group
    Joqer.SendPermission()
end)

local FIN_CHARGEMENT_MS = 2600
local FIN_VIDEO_MS = 700
local CHARGEMENT_MAX_MS = 60000
local chargement = 'ouvert'

function Joqer.FermerChargement()
    if chargement == 'ouvert' then
        chargement = 'fermeture'
        SendLoadingScreenMessage(json.encode({ eventName = 'joqerFin' }))
        Wait(JoqerConfig.Chargement.Video ~= '' and FIN_VIDEO_MS or FIN_CHARGEMENT_MS)
        ShutdownLoadingScreen()
        ShutdownLoadingScreenNui()
        chargement = 'ferme'
    end
    while chargement ~= 'ferme' do
        Wait(50)
    end
end

CreateThread(function()
    while not NetworkIsSessionStarted() do
        Wait(100)
    end
    TriggerServerEvent('joqer:core:ready')
    Wait(CHARGEMENT_MAX_MS)
    Joqer.FermerChargement()
end)

Joqer.KeyMappings = {}

local registerKeyMapping = RegisterKeyMapping

function RegisterKeyMapping(command, description, mapper, key)
    local known = false
    for _, mapping in ipairs(Joqer.KeyMappings) do
        if mapping.command == command then
            mapping.label = description
            known = true
        end
    end
    if not known then
        Joqer.KeyMappings[#Joqer.KeyMappings + 1] = { command = command, label = description }
    end
    return registerKeyMapping(command, description, mapper, key)
end
