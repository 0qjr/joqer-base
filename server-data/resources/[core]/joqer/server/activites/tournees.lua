local Config = JoqerConfig.Activites.Tournees
local General = JoqerConfig.Activites.TourneesGeneral

local tours = {}

local function push(src, tour)
    if not tour then return TriggerClientEvent('joqer:tournee:state', src, nil) end
    local target = tour.stops[tour.step]
    TriggerClientEvent('joqer:tournee:state', src, {
        nom = tour.job.nom, action = tour.job.action, auVolant = tour.job.auVolant == true, step = tour.step, total = #tour.stops,
        cible = target or tour.depot, retour = target == nil, vehicule = NetworkGetNetworkIdFromEntity(tour.vehicle), gagne = tour.earned
    })
end

local function vehicleOk(tour)
    return DoesEntityExist(tour.vehicle) and GetVehicleEngineHealth(tour.vehicle) > -3000.0
end

local function finish(src, refund)
    local tour = tours[src]
    if not tour then return end
    tours[src] = nil
    if refund and Joqer.GetCharacter(src) == tour.character then Joqer.AddMoney(src, 'cash', tour.job.caution) end
    if DoesEntityExist(tour.vehicle) then DeleteEntity(tour.vehicle) end
    push(src, nil)
    Joqer.Log('metiers', '%s : fin de tournée %s, gagné %d, caution %s', src, tour.id, tour.earned, refund and 'rendue' or 'perdue')
end

local function pickStops(job)
    local pool, stops = {}, {}
    for index, point in ipairs(job.points) do pool[index] = point end
    while #pool > job.arrets do table.remove(pool, math.random(#pool)) end
    local here = job.depot
    while #pool > 0 do
        local best, bestDistance = 1, math.huge
        for index, point in ipairs(pool) do
            local distance = #(point - here)
            if distance < bestDistance then best, bestDistance = index, distance end
        end
        here = table.remove(pool, best)
        stops[#stops + 1] = here
    end
    return stops
end

local function depotOf(src, markerId)
    local marker = Joqer.Markers.Get(markerId)
    if not marker or marker.action ~= 'tournee' or not Joqer.GetCharacter(src) or Joqer.Joueur.IsDead(src) then return nil end
    if not Joqer.Markers.IsNear(src, marker) or not Joqer.Markers.IsAllowed(src, marker) then return nil end
    local id = type(marker.actionDetails) == 'table' and marker.actionDetails.tournee
    return Config[id] and marker or nil, id
end

Joqer.Markers.RegisterAction('tournee', function(src, marker)
    local id = type(marker.actionDetails) == 'table' and marker.actionDetails.tournee
    local job = Config[id]
    if not job then return Joqer.Notify(src, '~r~Cette tournée n\'est pas réglée.') end
    local tour = tours[src]
    TriggerClientEvent('joqer:tournee:menu', src, marker.markerId, {
        nom = job.nom, description = job.description, caution = job.caution, arrets = math.min(job.arrets, #job.points), minutes = General.DureeMinutes,
        encours = tour ~= nil and tour.id == id, ailleurs = tour ~= nil and tour.id ~= id, terminee = tour ~= nil and tour.step > #tour.stops, prime = job.prime
    })
end)

local function isFree(position)
    for _, vehicle in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(vehicle) == 0 and #(GetEntityCoords(vehicle) - vector3(position.x, position.y, position.z)) < 4.0 then return false end
    end
    return true
end

RegisterNetEvent('joqer:tournee:start', function(markerId)
    local src = source
    local marker, id = depotOf(src, markerId)
    if not marker or tours[src] or not Joqer.Dispatch.Cooldown(src, 'tournee', 5) then return end
    if not Joqer.Admin.IsStaffMode(src) and Joqer.Activites.IsPolice(src) then return Joqer.Notify(src, '~r~Pas pendant votre service.') end
    local job, character = Config[id], Joqer.GetCharacter(src)
    local depot = vector3(marker.position.x, marker.position.y, marker.position.z)
    local place = #(depot - job.depot) < 100.0 and job.sortie or vector4(depot.x + 4.0, depot.y, depot.z, marker.position.w or 0.0)
    if not isFree(place) then return Joqer.Notify(src, '~o~La sortie du dépôt est bloquée par un véhicule.') end
    local account = Joqer.GetMoney(src, 'cash') >= job.caution and 'cash' or 'bank'
    if job.caution > 0 and not Joqer.RemoveMoney(src, account, job.caution) then return Joqer.Notify(src, ('~r~Il faut %d $ de caution.'):format(job.caution)) end
    local vehicle, plate = Joqer.Vehicules.SpawnTemporary(job.vehicule, place, character.id)
    if not vehicle or Joqer.GetCharacter(src) ~= character or tours[src] then
        if vehicle then DeleteEntity(vehicle) end
        if job.caution > 0 and Joqer.GetCharacter(src) == character then Joqer.AddMoney(src, account, job.caution) end
        return Joqer.Notify(src, '~r~Le véhicule n\'a pas pu sortir, réessayez.')
    end
    tours[src] = {
        id = id, job = job, character = character, vehicle = vehicle, plate = plate, stops = pickStops(job), step = 1, depot = depot,
        lastAt = os.time(), lastCoords = depot, endsAt = os.time() + General.DureeMinutes * 60, earned = 0
    }
    push(src, tours[src])
    Joqer.Notify(src, ('~g~C\'est parti. Le véhicule %s est dehors, à rendre dans les %d minutes.'):format(plate, General.DureeMinutes), nil, 10000)
    Joqer.Log('metiers', '%s : commence la tournée %s (%s)', src, id, plate)
end)

RegisterNetEvent('joqer:tournee:finish', function(markerId)
    local src = source
    local marker, id = depotOf(src, markerId)
    local tour = tours[src]
    if not marker or not tour or tour.id ~= id or Joqer.IsBusy(src) then return end
    local back = vehicleOk(tour) and #(GetEntityCoords(tour.vehicle) - tour.depot) <= General.DistanceRetour
    if not back then return Joqer.Notify(src, '~r~Ramenez d\'abord le véhicule au dépôt.') end
    if tour.step > #tour.stops then
        tour.earned = tour.earned + tour.job.prime
        Joqer.AddMoney(src, 'cash', tour.job.prime)
        Joqer.Notify(src, ('~g~Tournée finie : %d $ gagnés, prime comprise. Caution rendue.'):format(tour.earned), nil, 10000)
    else
        Joqer.Notify(src, '~o~Tournée arrêtée, sans prime. Caution rendue.')
    end
    finish(src, true)
end)

local function stopProblem(src, tour)
    local stop = tour.stops[tour.step]
    if tours[src] ~= tour or not stop or Joqer.Joueur.IsDead(src) then return '' end
    if not vehicleOk(tour) then return '~r~Votre véhicule n\'est plus là.' end
    local ped = GetPlayerPed(src)
    local here, vehicle = GetEntityCoords(ped), GetVehiclePedIsIn(ped, false)
    if tour.job.auVolant then
        if vehicle ~= tour.vehicle or GetPedInVehicleSeat(vehicle, -1) ~= ped then return '~r~Restez au volant.' end
        if #(here - stop) > General.DistanceBus then return '' end
        return #(GetEntityVelocity(vehicle)) > 2.0 and '~r~Arrêtez-vous complètement.' or nil
    end
    if vehicle ~= 0 then return '~r~Descendez du véhicule.' end
    if #(here - stop) > General.DistanceArret + 1.5 then return '' end
    return #(GetEntityCoords(tour.vehicle) - stop) > General.DistanceVehicule and '~r~Votre véhicule est trop loin.' or nil
end

RegisterNetEvent('joqer:tournee:stop', function()
    local src = source
    local tour = tours[src]
    if not tour or Joqer.IsBusy(src) then return end
    local problem = stopProblem(src, tour)
    if problem then return problem ~= '' and Joqer.Notify(src, problem) end
    local stop = tour.stops[tour.step]
    if os.time() - tour.lastAt < math.max(3, #(stop - tour.lastCoords) / General.VitesseMax) then return Joqer.Notify(src, '~o~Doucement, le client n\'est pas prêt.') end
    Joqer.Action(src, tour.job.duree * 1000, { label = tour.job.nom .. ' : au travail...', canCancel = true, anim = tour.job.anim }, function(player)
        return stopProblem(player, tour) == nil
    end, function(player)
        local pay = math.random(tour.job.paye[1], tour.job.paye[2])
        tour.lastAt, tour.lastCoords, tour.step, tour.earned = os.time(), stop, tour.step + 1, tour.earned + pay
        Joqer.AddMoney(player, 'cash', pay)
        if tour.job.objet then Joqer.Inventaire.AddItem(player, tour.job.objet[1], tour.job.objet[2]) end
        Joqer.Notify(player, tour.step > #tour.stops and ('~g~+ %d $. Dernier arrêt fait, retournez au dépôt.'):format(pay) or ('~g~+ %d $. Arrêt %d sur %d.'):format(pay, tour.step, #tour.stops))
        Joqer.Log('metiers', '%s : arrêt %d/%d de %s, %d', player, tour.step - 1, #tour.stops, tour.id, pay)
        push(player, tour)
    end)
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    local tour = tours[src]
    if tour then finish(src, vehicleOk(tour)) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src, tour in pairs(tours) do
        finish(src, vehicleOk(tour))
        Joqer.SaveCharacter(src)
    end
end)

CreateThread(function()
    while true do
        Wait(5000)
        for src, tour in pairs(tours) do
            if not vehicleOk(tour) then
                finish(src, false)
                Joqer.Notify(src, '~r~Le véhicule de travail est perdu : la tournée s\'arrête et la caution est gardée.', nil, 10000)
            elseif os.time() >= tour.endsAt then
                finish(src, false)
                Joqer.Notify(src, '~r~Trop tard : le dépôt a repris le véhicule et garde la caution.', nil, 10000)
            end
        end
    end
end)
