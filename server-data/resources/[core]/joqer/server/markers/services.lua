local Config = JoqerConfig.Vehicules.AtelierRapide

local function managesWardrobe(src, marker)
    return Joqer.HasGroup(src, 'admin') and Joqer.Admin.IsStaffMode(src) or Joqer.Coffres.ManagesLockers(src, marker)
end

local function wardrobe(src, id)
    local marker = Joqer.Markers.Get(id)
    if not marker or marker.action ~= 'set_clothes' or not Joqer.GetCharacter(src) or not Joqer.Markers.IsNear(src, marker) or not Joqer.Markers.IsAllowed(src, marker) then return nil end
    return marker
end

local function openWardrobe(src, marker)
    local list = {}
    for _, outfit in ipairs(Joqer.Tenues.List('marqueur', marker.markerId, Joqer.Tenues.ModelOf(src))) do list[#list + 1] = { id = outfit.id, name = outfit.name } end
    TriggerClientEvent('joqer:markers:wardrobe', src, marker.markerId, marker.name or 'Vestiaire', list, managesWardrobe(src, marker))
end

RegisterNetEvent('joqer:markers:wardrobeWear', function(markerId, outfitId)
    local src = source
    local marker = wardrobe(src, markerId)
    local outfit = marker and Joqer.Tenues.Get(math.tointeger(tonumber(outfitId)) or -1)
    if not outfit or outfit.kind ~= 'marqueur' or outfit.ref ~= marker.markerId or not Joqer.Dispatch.Cooldown(src, 'vestiaire', 2) then return end
    if Joqer.Tenues.Wear(src, outfit.id) then Joqer.Notify(src, ('~g~Tenue enfilée : %s'):format(outfit.name)) end
end)

RegisterNetEvent('joqer:markers:wardrobeSave', function(markerId, name)
    local src = source
    local marker = wardrobe(src, markerId)
    if not marker or not managesWardrobe(src, marker) then return end
    local outfit = Joqer.Tenues.Save(src, name, 'marqueur', marker.markerId)
    if not outfit then return Joqer.Notify(src, '~r~Tenue non enregistrée : habillez-vous d\'abord.') end
    Joqer.Log('markers', '%s : tenue \'%s\' ajoutée au vestiaire #%d', src, outfit.name, marker.markerId)
    openWardrobe(src, marker)
end)

RegisterNetEvent('joqer:markers:wardrobeDelete', function(markerId, outfitId)
    local src = source
    local marker = wardrobe(src, markerId)
    local outfit = marker and managesWardrobe(src, marker) and Joqer.Tenues.Get(math.tointeger(tonumber(outfitId)) or -1)
    if not outfit or outfit.kind ~= 'marqueur' or outfit.ref ~= marker.markerId then return end
    Joqer.Tenues.Delete(outfit.id)
    Joqer.Log('markers', '%s : tenue \'%s\' retirée du vestiaire #%d', src, outfit.name, marker.markerId)
    openWardrobe(src, marker)
end)

local function quickRepair(src, marker)
    local ped = GetPlayerPed(src)
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 or GetPedInVehicleSeat(vehicle, -1) ~= ped then return Joqer.Notify(src, '~r~Venez au volant du véhicule à réparer.') end
    local details = type(marker.actionDetails) == 'table' and marker.actionDetails or {}
    local price = math.max(0, math.floor(tonumber(details.prix) or Config.Prix))
    if (Joqer.GetMoney(src, 'cash') or 0) < price then return Joqer.Notify(src, ('~r~Il faut %d$ en liquide.'):format(price)) end
    Joqer.Action(src, Config.DureeMs, { label = 'Réparation du véhicule...', canCancel = true }, function(player)
        return DoesEntityExist(vehicle) and GetVehiclePedIsIn(GetPlayerPed(player), false) == vehicle and Joqer.Markers.IsNear(player, marker)
    end, function(player)
        if price > 0 and not Joqer.RemoveMoney(player, 'cash', price) then return Joqer.Notify(player, '~r~Vous n\'avez plus assez d\'argent.') end
        local owner = NetworkGetEntityOwner(vehicle)
        TriggerClientEvent('joqer:admin:repairVehicle', owner and owner > 0 and owner or player, NetworkGetNetworkIdFromEntity(vehicle))
        Joqer.Notify(player, ('~g~Véhicule réparé%s.'):format(price > 0 and (' : -%d$'):format(price) or ''))
        Joqer.Log('vehicules', '%s : répare %s à l\'atelier rapide #%d (%d$)', player, Joqer.PlateOf(vehicle), marker.markerId, price)
    end)
end

CreateThread(function()
    Joqer.Markers.RegisterAction('set_clothes', openWardrobe)
    Joqer.Markers.RegisterAction('repair_vehicle', quickRepair)
end)
