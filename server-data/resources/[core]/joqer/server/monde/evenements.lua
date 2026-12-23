Joqer.Evenements = {}

local Config = JoqerConfig.Evenements

local crates = {}
local nextId = 0
local soleil = nil

local function announce(message)
    TriggerClientEvent('joqer:core:notify', -1, message, nil, 15000, 'Événement')
end

local function crateView(crate)
    return { id = crate.id, kind = crate.kind, x = crate.x, y = crate.y, z = crate.z }
end

local function removeCrate(id)
    if not crates[id] then return end
    crates[id] = nil
    TriggerClientEvent('joqer:evenements:crateGone', -1, id)
end

function Joqer.Evenements.Drop(kind, position)
    local definition = Config.Largages[kind]
    if not definition or (definition.illegal and not Joqer.Monde.Actif('evenements_illegaux')) then return nil end
    position = position or Config.LieuxLargage[math.random(#Config.LieuxLargage)]
    nextId = nextId + 1
    local crate = { id = nextId, kind = kind, x = position.x + 0.0, y = position.y + 0.0, z = position.z + 0.0, endsAt = os.time() + definition.minutes * 60 }
    crates[nextId] = crate
    TriggerClientEvent('joqer:evenements:crate', -1, crateView(crate), true)
    if definition.illegal then
        Joqer.Dispatch.Send('Police', { title = 'Largage suspect', text = 'Un avion non identifié a largué une caisse.', coords = vector3(crate.x, crate.y, crate.z), automatique = true })
    else
        announce(('~p~%s~s~ : une caisse vient de tomber, elle est sur la carte.'):format(definition.nom))
    end
    return nextId
end

local function atCrate(src, crate)
    local ped = GetPlayerPed(src)
    return crates[crate.id] ~= nil and ped ~= 0 and GetPlayerRoutingBucket(src) == 0 and not Joqer.Joueur.IsDead(src) and #(GetEntityCoords(ped) - vector3(crate.x, crate.y, crate.z)) <= 3.5
end

RegisterNetEvent('joqer:evenements:open', function(id)
    local src = source
    local crate = crates[math.tointeger(tonumber(id)) or -1]
    if not crate or not Joqer.GetCharacter(src) or not atCrate(src, crate) then return end
    local definition = Config.Largages[crate.kind]
    Joqer.Action(src, definition.ouverture * 1000, { label = 'Ouverture de la caisse...', canCancel = true, anim = { dict = 'anim@gangops@facility@servers@bodysearch@', clip = 'player_search', flag = 1 } }, function(player)
        return atCrate(player, crate)
    end, function(player)
        removeCrate(crate.id)
        local given = {}
        for _, reward in ipairs(definition.objets) do
            if math.random(100) <= reward[4] then
                local count = math.random(reward[2], reward[3])
                if Joqer.Inventaire.AddItem(player, reward[1], count) then given[#given + 1] = ('%dx %s'):format(count, reward[1]) end
            end
        end
        if definition.argent then
            local amount = math.random(definition.argent[1], definition.argent[2])
            Joqer.AddMoney(player, 'cash', amount)
            given[#given + 1] = amount .. ' $'
        end
        if definition.sale and Joqer.Inventaire.AddItem(player, 'argent_sale', math.random(definition.sale[1], definition.sale[2])) then given[#given + 1] = 'argent sale' end
        Joqer.Notify(player, '~g~Caisse vidée.')
        Joqer.Log('evenements', '%s : ouvre %s (%s)', player, definition.nom, table.concat(given, ', '))
    end)
end)

AddEventHandler('joqer:core:characterLoaded', function(src)
    for _, crate in pairs(crates) do TriggerClientEvent('joqer:evenements:crate', src, crateView(crate), false) end
end)

CreateThread(function()
    local lastAuto = os.time()
    while true do
        Wait(15000)
        local now = os.time()
        for id, crate in pairs(crates) do
            if now >= crate.endsAt then removeCrate(id) end
        end
        if Config.AutomatiqueHeures > 0 and now - lastAuto >= Config.AutomatiqueHeures * 3600 then
            lastAuto = now
            if #GetPlayers() >= Config.AutomatiqueJoueursMini and #Joqer.Dispatch.OnDuty('Police') >= Config.AutomatiquePoliciersMini and Joqer.Evenements.Drop('illegal') then
                Joqer.Log('evenements', 'largage illégal automatique')
            end
        end
    end
end)

local command = Joqer.Admin.Command

local function placeOf(src)
    local ped = GetPlayerPed(src)
    return GetEntityCoords(ped), GetEntityHeading(ped)
end

command('largage', function(src, args)
    local kind = args[1] or 'civil'
    local position = args[2] ~= 'hasard' and placeOf(src) or nil
    local id = Joqer.Evenements.Drop(kind, position and { x = position.x, y = position.y, z = position.z - 1.0 } or nil)
    if not id then return Joqer.Admin.Say(src, '~r~Largage impossible (type inconnu ou événements illégaux désactivés).') end
    local crate = crates[id]
    Joqer.Admin.Say(src, ('~g~Caisse n°%d en %d, %d.'):format(id, math.floor(crate.x), math.floor(crate.y)))
end, { hidden = true })

command('stoplargages', function(src)
    local count = 0
    for id in pairs(crates) do
        removeCrate(id)
        count = count + 1
    end
    Joqer.Admin.Say(src, ('%d caisse(s) retirée(s).'):format(count))
end, { hidden = true })

command('tornade', function(src, args)
    if args[1] == '0' then
        GlobalState.Tornade = false
        return Joqer.Admin.Say(src, 'Tornade arrêtée.')
    end
    local here, heading = placeOf(src)
    local angle = math.rad(heading)
    GlobalState.Tornade = { x = here.x, y = here.y, z = here.z, dx = -math.sin(angle), dy = math.cos(angle), start = os.time(), stop = os.time() + math.floor(Config.Tornade.Minutes * 60) }
    announce('~o~Alerte météo : une tornade se forme, mettez-vous à l\'abri.')
end, { hidden = true })

command('feudartifice', function(src)
    local here = placeOf(src)
    TriggerClientEvent('joqer:evenements:fireworks', -1, here.x, here.y, here.z)
end, { hidden = true })

command('grandmessage', function(_, args)
    local title = Joqer.CleanText(args[1], 60)
    local text = Joqer.CleanText(args[2], 160)
    if title then TriggerClientEvent('joqer:evenements:bigMessage', -1, title, text or '', math.max(3, math.min(30, tonumber(args[3]) or 8))) end
end, { hidden = true })

command('stopsons', function()
    TriggerClientEvent('joqer:evenements:stopSounds', -1)
end, { hidden = true })

command('sandywater', function(src, args)
    local water = JoqerConfig.Monde.EauSandy
    local level = math.max(water.Mini, math.min(water.Maxi, tonumber(args[1]) or water.Normal)) + 0.0
    GlobalState.SandyWater = level
    Joqer.KV.Set('eau-sandy', level)
    Joqer.Log('monde', '%s : eau de Sandy -> %.1f', src, level)
end, { hidden = true })

Joqer.OnDatabaseReady(function()
    GlobalState.SandyWater = Joqer.KV.Get('eau-sandy', JoqerConfig.Monde.EauSandy.Normal)
    GlobalState.Tornade = false
end)

local function soleilSignal(src, text, red)
    TriggerClientEvent('joqer:evenements:soleil', src, text, red)
end

local function signalAll(text, red)
    for id in pairs(soleil and soleil.players or {}) do soleilSignal(id, text, red) end
end

local function endSoleil(winner)
    if not soleil then return end
    for id in pairs(soleil.players) do TriggerClientEvent('joqer:evenements:soleilEnd', id) end
    soleil = nil
    if winner then
        local name = Joqer.Jobs.CharacterName(Joqer.GetCharacter(winner).id)
        announce(('~p~123 Soleil~s~ : %s remporte la partie !'):format(name))
        Joqer.Log('evenements', '%s : gagne 123 Soleil', winner)
    end
end

local function positionIn(game, id)
    local ped = Joqer.GetCharacter(id) and GetPlayerPed(id) or 0
    if ped == 0 then
        game.players[id] = nil
        return nil
    end
    return GetEntityCoords(ped)
end

local function runSoleil(game)
    while soleil == game and os.time() < game.endsAt and next(game.players) do
        signalAll('1, 2, 3...', false)
        local greenUntil = GetGameTimer() + math.random(2200, 5200)
        while soleil == game and GetGameTimer() < greenUntil do
            for id, state in pairs(game.players) do
                local at = positionIn(game, id)
                if at and (at.x - state.start.x) * game.direction.x + (at.y - state.start.y) * game.direction.y >= Config.Soleil.Longueur then return endSoleil(id) end
            end
            Wait(200)
        end
        if soleil ~= game then return end
        signalAll('SOLEIL !', true)
        Wait(700)
        for id, state in pairs(game.players) do state.last = positionIn(game, id) or state.last end
        local redUntil = GetGameTimer() + math.random(2000, 4200)
        while soleil == game and GetGameTimer() < redUntil do
            for id, state in pairs(game.players) do
                local at = positionIn(game, id)
                if at and #(at - state.last) > Config.Soleil.Tolerance then
                    Joqer.Admin.Teleport(id, state.start.x, state.start.y, state.start.z)
                    Joqer.Notify(id, '~r~Vous avez bougé : retour au départ.')
                    state.last = state.start
                end
            end
            Wait(250)
        end
    end
    if soleil == game then
        endSoleil()
        announce('~p~123 Soleil~s~ : partie terminée, pas de gagnant.')
    end
end

command('123soleil', function(src, args)
    if args[1] == '0' then return endSoleil() end
    if soleil then return Joqer.Admin.Say(src, '~o~Une partie est déjà en cours.') end
    local here, heading = placeOf(src)
    local angle, players, count = math.rad(heading), {}, 0
    local direction = vector3(-math.sin(angle), math.cos(angle), 0.0)
    for _, id in ipairs(Joqer.Admin.PlayersAround(src, Config.Soleil.Rayon)) do
        if id ~= src or args[2] == '1' then
            local at = GetEntityCoords(GetPlayerPed(id))
            players[id] = { start = at, last = at }
            count = count + 1
        end
    end
    if count == 0 then return Joqer.Admin.Say(src, ('~r~Aucun joueur à moins de %d m.'):format(math.floor(Config.Soleil.Rayon))) end
    soleil = { direction = direction, players = players, endsAt = os.time() + Config.Soleil.Minutes * 60 }
    for id in pairs(players) do Joqer.Notify(id, ('~p~123 Soleil~s~ : avancez de %d m dans la direction du staff, sans bouger au rouge !'):format(math.floor(Config.Soleil.Longueur)), nil, 12000) end
    local game = soleil
    SetTimeout(5000, function()
        if soleil == game then CreateThread(function() runSoleil(game) end) end
    end)
end, { hidden = true })

AddEventHandler('joqer:core:playerDropped', function(src)
    if soleil then soleil.players[src] = nil end
end)

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin')
end

Joqer.RegisterCallback('joqer:evenements:status', function(src)
    if not isStaff(src) then return nil end
    local count = 0
    for _ in pairs(crates) do count = count + 1 end
    return { caisses = count, tornade = type(GlobalState.Tornade) == 'table', soleil = soleil ~= nil }
end)

RegisterNetEvent('joqer:monde:afkKick', function()
    local src = source
    if JoqerConfig.Monde.Afk.ExpulsionMinutes <= 0 or GlobalState.DisableAfk or Joqer.HasGroup(src, 'helper') then return end
    Joqer.Log('monde', '%s : expulsé pour inactivité', src)
    DropPlayer(tostring(src), 'Expulsé pour inactivité.')
end)

local lastSnowball = {}
RegisterNetEvent('joqer:monde:snowball', function()
    local src = source
    local now = GetGameTimer()
    if not Joqer.GetCharacter(src) or GlobalState.DisableSnowballs or Joqer.Joueur.IsDead(src) or Player(src).state.menotte or now - (lastSnowball[src] or 0) < 1500 then return end
    local weather = tostring(GlobalState.Weather or '')
    if not (weather:find('SnowLayer') or weather:find('Xmas') or weather:find('Snowlight') or weather:find('Blizzard')) then return end
    lastSnowball[src] = now
    if Joqer.Inventaire.GetCount(src, 'weapon_snowball') >= 10 then return Joqer.Notify(src, '~o~Vos mains sont pleines.') end
    Joqer.Action(src, 1900, { label = 'Vous formez une boule de neige...', canCancel = true, anim = { dict = 'anim@mp_snowball', clip = 'pickup_snowball', flag = 0 } }, nil, function(player)
        Joqer.Inventaire.AddItem(player, 'weapon_snowball', 1)
    end)
end)

RegisterNetEvent('joqer:monde:carjack', function(netId)
    local src = source
    if not Joqer.GetCharacter(src) or not Joqer.Monde.Actif('vol_vehicule') then return end
    local vehicle = Joqer.NearEntity(src, netId, 2, 12.0)
    if not vehicle or Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src) or not Joqer.Dispatch.Cooldown(src, 'carjack', 60) or math.random(100) > 60 then return end
    Joqer.Dispatch.Send('Police', { title = 'Vol de véhicule', text = 'Plaque ' .. (Joqer.PlateOf(vehicle) or '?'), coords = GetEntityCoords(vehicle), automatique = true })
end)

AddEventHandler('joqer:core:playerDropped', function(src) lastSnowball[src] = nil end)

AddEventHandler('explosionEvent', function(_, data)
    if type(data) ~= 'table' or not Joqer.Monde.Actif('explosion_ouvre') or not data.posX then return end
    TriggerEvent('joqer:portes:explosion', vector3(data.posX + 0.0, data.posY + 0.0, data.posZ + 0.0))
end)
