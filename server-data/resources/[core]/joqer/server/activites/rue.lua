local Config = JoqerConfig.Activites.Rue
local HUMAN_MISSION = 7

local clients = {}

local function clientPed(src, netId)
    local ped = Joqer.NearEntity(src, netId, 1, 4.0)
    if not ped or IsPedAPlayer(ped) or GetEntityHealth(ped) <= 0 or GetVehiclePedIsIn(ped, false) ~= 0 or GetEntityPopulationType(ped) == HUMAN_MISSION then return nil end
    return ped
end

RegisterNetEvent('joqer:rue:sell', function(netId, item)
    local src = source
    local price = type(item) == 'string' and Config.Prix[item]
    netId = math.tointeger(tonumber(netId))
    if not price or not netId or not Joqer.GetCharacter(src) or Joqer.Joueur.IsDead(src) or Player(src).state.menotte or Joqer.IsBusy(src) then return end
    if not Joqer.Monde.Actif('vente') then return Joqer.Notify(src, '~o~La vente est fermée pour le moment.') end
    if Joqer.Activites.Refused(src, Config.PoliciersMini) then return end
    if Joqer.Inventaire.GetCount(src, item, true) < 1 then return Joqer.Notify(src, '~r~Vous n\'en avez pas sur vous.') end
    if not clientPed(src, netId) then return end
    if (clients[netId] or 0) > os.time() then return Joqer.Notify(src, '~o~Cette personne ne veut plus rien.') end
    if not Joqer.Dispatch.Cooldown(src, 'rue', Config.DelaiSecondes) then return Joqer.Notify(src, '~o~Attendez un peu avant d\'aborder quelqu\'un d\'autre.') end
    clients[netId] = os.time() + Config.PassantMinutes * 60
    if math.random(100) <= Config.RefusPourcent then
        TriggerClientEvent('joqer:rue:reaction', src, netId, false)
        Joqer.Notify(src, '~r~« Ça ne m\'intéresse pas. »')
        return Joqer.Activites.Alert(src, Config.AlertePourcent * 2, 'Vente de drogue')
    end
    TriggerClientEvent('joqer:rue:reaction', src, netId, true)
    Joqer.Action(src, Config.DureeMs, { label = 'Vente en cours...', canCancel = true, anim = { dict = 'mp_common', clip = 'givetake1_a', flag = 49 } }, function(player)
        return clientPed(player, netId) ~= nil and Joqer.Inventaire.GetCount(player, item, true) > 0
    end, function(player)
        local count = math.min(Joqer.Inventaire.GetCount(player, item, true), math.random(Config.QuantiteMax))
        if not Joqer.Inventaire.RemoveItem(player, item, count, true) then return end
        local total = 0
        for _ = 1, count do total = total + math.random(price[1], price[2]) end
        total = Joqer.Territoires.Sale(player, GetEntityCoords(GetPlayerPed(player)), total)
        Joqer.Inventaire.AddItem(player, 'argent_sale', total)
        Joqer.Notify(player, ('~g~%d x %s vendu(s) : %d $ (argent sale).'):format(count, Joqer.Activites.Label(item), total))
        Joqer.Log('illegal', '%s : vend %d x %s à un passant pour %d', player, count, item, total)
        Joqer.Activites.Alert(player, Config.AlertePourcent, 'Vente de drogue')
    end)
end)

CreateThread(function()
    while true do
        Wait(300000)
        local now = os.time()
        for netId, untilTime in pairs(clients) do
            if untilTime <= now then clients[netId] = nil end
        end
    end
end)
