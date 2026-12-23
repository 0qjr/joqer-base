Joqer.Dispatch = {}

local Config = JoqerConfig.Services

local calls = {}
local nextId = 0
local lastCall = {}

function Joqer.Dispatch.OnDuty(service)
    local definition = Config[service]
    local list = {}
    if type(definition) ~= 'table' then return list end
    for src in pairs(Joqer.GetPlayers()) do
        if Joqer.Jobs.Can(src, definition.permission, true) then list[#list + 1] = src end
    end
    return list
end

function Joqer.Dispatch.Send(service, data)
    if data.automatique and Joqer.Monde and not Joqer.Monde.Actif('dispatch') then return 0 end
    nextId = nextId + 1
    local call = {
        id = nextId, service = service, title = data.title, text = data.text, from = data.from, at = os.time(),
        coords = { x = data.coords.x, y = data.coords.y, z = data.coords.z }
    }
    table.insert(calls, 1, call)
    calls[Config.AppelsGardes + 1] = nil
    local targets = Joqer.Dispatch.OnDuty(service)
    for _, target in ipairs(targets) do TriggerClientEvent('joqer:dispatch:call', target, call, Config[service]) end
    return #targets
end

function Joqer.Dispatch.Cooldown(src, key, seconds)
    local id = src .. ':' .. key
    if os.time() - (lastCall[id] or 0) < seconds then return false end
    lastCall[id] = os.time()
    return true
end

local function belongs(src, service)
    return Config[service] ~= nil and Joqer.Jobs.Can(src, Config[service].permission, true) ~= nil
end

Joqer.RegisterCallback('joqer:dispatch:list', function(src, service)
    if type(service) ~= 'string' or type(Config[service]) ~= 'table' or not belongs(src, service) then return {} end
    local list, limit = {}, os.time() - Config.AppelMinutes * 60
    for _, call in ipairs(calls) do
        if call.service == service and call.at >= limit then
            list[#list + 1] = { id = call.id, title = call.title, text = call.text, coords = call.coords, taken = call.taken, minutes = (os.time() - call.at) // 60 }
        end
    end
    return list
end)

RegisterNetEvent('joqer:dispatch:take', function(id)
    local src = source
    for _, call in ipairs(calls) do
        if call.id == id and belongs(src, call.service) then
            local name = Joqer.Jobs.CharacterName(Joqer.GetCharacter(src).id)
            local first = not call.taken
            call.taken = call.taken or name
            TriggerClientEvent('joqer:dispatch:route', src, call.coords)
            if not first then return end
            for _, target in ipairs(Joqer.Dispatch.OnDuty(call.service)) do
                if target ~= src then Joqer.Notify(target, ('%s prend l\'appel : %s'):format(name, call.title), nil, 6000) end
            end
            if call.from and Joqer.GetCharacter(call.from) then
                Joqer.Notify(call.from, ('~g~%s : quelqu\'un arrive.'):format(Config[call.service].nom), nil, 8000)
            end
            return
        end
    end
end)

RegisterNetEvent('joqer:dispatch:backup', function(service)
    local src = source
    if type(service) ~= 'string' or type(Config[service]) ~= 'table' or not belongs(src, service) then return end
    if not Joqer.Dispatch.Cooldown(src, 'renfort', 10) then return Joqer.Notify(src, '~o~Patientez avant un nouvel appel.') end
    Joqer.Dispatch.Send(service, { title = 'Demande de renfort', text = Joqer.Jobs.CharacterName(Joqer.GetCharacter(src).id), coords = GetEntityCoords(GetPlayerPed(src)), from = src })
    Joqer.Notify(src, '~g~Renfort demandé.')
end)

local function callCommand(service, title)
    return function(src, args)
        local character = src ~= 0 and Joqer.GetCharacter(src)
        if not character or Joqer.Joueur.IsDead(src) then return end
        local text = Joqer.CleanText(table.concat(args, ' '), 160)
        if not text then return Joqer.Notify(src, ('~r~Écrivez votre message : /%s <message>'):format(service == 'Police' and '911' or '912')) end
        if not Joqer.Dispatch.Cooldown(src, service, Config.DelaiAppelSecondes) then return Joqer.Notify(src, '~o~Patientez avant un nouvel appel.') end
        local count = Joqer.Dispatch.Send(service, { title = title, text = ('%s : %s'):format(Joqer.Jobs.CharacterName(character.id), text), coords = GetEntityCoords(GetPlayerPed(src)), from = src })
        Joqer.Notify(src, count > 0 and '~g~Votre appel est transmis.' or '~o~Personne n\'est en service pour le moment.', nil, 8000)
        Joqer.Log('dispatch', '%s : appel %s : %s', src, service, text)
    end
end

RegisterCommand('911', callCommand('Police', 'Appel citoyen'), false)
RegisterCommand('912', callCommand('Medecins', 'Appel citoyen'), false)

AddEventHandler('joqer:vehicules:lockpicked', function(src, vehicle, plate)
    if not DoesEntityExist(vehicle) or (Joqer.Monde and not Joqer.Monde.Actif('alarme_police')) then return end
    Joqer.Dispatch.Send('Police', { title = 'Alarme de véhicule', text = 'Plaque ' .. plate, coords = GetEntityCoords(vehicle), automatique = true })
end)
