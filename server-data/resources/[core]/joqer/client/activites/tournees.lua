local General = JoqerConfig.Activites.TourneesGeneral
local TITLE = JoqerConfig.ServerName
local USE_CONTROL = 38
local PINK = { 255, 46, 126 }

local tour
local routeBlip
local depotBlips = {}

local function clearRoute()
    if routeBlip then RemoveBlip(routeBlip) end
    routeBlip = nil
end

RegisterNetEvent('joqer:tournee:state', function(state)
    tour = state
    clearRoute()
    if not tour then return end
    local target = tour.cible
    routeBlip = AddBlipForCoord(target.x, target.y, target.z)
    SetBlipSprite(routeBlip, tour.retour and 38 or 1)
    SetBlipColour(routeBlip, 48)
    SetBlipRoute(routeBlip, true)
    SetBlipRouteColour(routeBlip, 48)
    Joqer.SetBlipName(routeBlip, tour.retour and 'Retour au dépôt' or ('Arrêt %d sur %d'):format(tour.step, tour.total))
end)

CreateThread(function()
    while true do
        local sleep = 500
        if tour and not tour.retour then
            local ped = PlayerPedId()
            local target = vector3(tour.cible.x, tour.cible.y, tour.cible.z)
            local distance = #(GetEntityCoords(ped) - target)
            if distance < 60.0 then
                sleep = 0
                local size = tour.auVolant and 5.0 or 1.2
                DrawMarker(1, target.x, target.y, target.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, 1.0, PINK[1], PINK[2], PINK[3], 130, false, false, 2, false, nil, nil, false)
                local reach = tour.auVolant and General.DistanceBus or General.DistanceArret
                local ready = tour.auVolant == (GetVehiclePedIsIn(ped, false) ~= 0)
                if distance <= reach and ready and not Joqer.HasFocus() and not Joqer.Joueur.IsDead() then
                    Joqer.Hud.ShowHelp(('Appuyez sur ~%d~ pour %s'):format(USE_CONTROL, tour.action))
                    if IsControlJustPressed(0, USE_CONTROL) then
                        TriggerServerEvent('joqer:tournee:stop')
                        Wait(500)
                    end
                end
            end
        end
        Wait(sleep)
    end
end)

RegisterNetEvent('joqer:tournee:menu', function(markerId, info)
    local menu = { title = TITLE, subtitle = info.nom, items = {} }
    if info.ailleurs then
        menu.items[1] = { type = 'button', name = 'Vous avez déjà une tournée ailleurs', locked = true }
    elseif info.encours then
        menu.items[1] = {
            type = 'button', name = info.terminee and '~g~Finir la tournée' or 'Arrêter la tournée', rightLabel = info.terminee and ('+ %d $'):format(info.prime) or nil,
            description = info.terminee and 'Le véhicule doit être au dépôt. La caution est rendue avec la prime.' or 'Le véhicule doit être au dépôt. La caution est rendue, sans la prime.',
            onSelect = function() Joqer.CloseMenu() TriggerServerEvent('joqer:tournee:finish', markerId) end
        }
    else
        menu.items[1] = {
            type = 'button', name = '~g~Commencer', rightLabel = ('Caution %d $'):format(info.caution),
            description = ('%s\n%d arrêts, véhicule prêté pour %d minutes. Prime à la fin : %d $.'):format(info.description, info.arrets, info.minutes, info.prime),
            onSelect = function() Joqer.CloseMenu() TriggerServerEvent('joqer:tournee:start', markerId) end
        }
    end
    Joqer.OpenMenu(menu)
end)

local function refreshDepots()
    for _, blip in ipairs(depotBlips) do RemoveBlip(blip) end
    depotBlips = {}
    for _, marker in pairs(Joqer.Markers.All()) do
        local job = marker.action == 'tournee' and type(marker.actionDetails) == 'table' and JoqerConfig.Activites.Tournees[marker.actionDetails.tournee]
        if job then
            local blip = AddBlipForCoord(marker.position.x, marker.position.y, marker.position.z)
            SetBlipSprite(blip, job.blip)
            SetBlipScale(blip, 0.75)
            SetBlipColour(blip, 48)
            SetBlipAsShortRange(blip, true)
            Joqer.SetBlipName(blip, 'Travail : ' .. job.nom)
            depotBlips[#depotBlips + 1] = blip
        end
    end
end

local pending = false
AddEventHandler('joqer:markers:changed', function()
    if pending then return end
    pending = true
    SetTimeout(500, function()
        pending = false
        refreshDepots()
    end)
end)
