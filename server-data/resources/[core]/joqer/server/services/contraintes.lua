Joqer.Contraintes = {}

local Config = JoqerConfig.Contraintes
local KINDS = { police = 'menottes', rose = 'menottes', serflex = 'serflex' }
local CUFF_ANIM = { dict = 'mp_arresting', clip = 'a_uncuff', flag = 49 }

local heldBy = {}
local holding = {}
local carryRequests = {}
local lastTackle = {}

local function state(src)
    return Player(src).state
end

function Joqer.Contraintes.Cuffed(src)
    return state(src).menotte
end

function Joqer.Contraintes.IsHelpless(target)
    return Joqer.Joueur.IsDead(target) or state(target).menotte ~= nil or state(target).mainsEnLair == true or heldBy[target] ~= nil
end

function Joqer.Contraintes.SetCuffed(target, kind)
    local character = Joqer.GetCharacter(target)
    if not character or (kind and not KINDS[kind]) then return end
    character.meta.menotte = kind
    state(target):set('menotte', kind, true)
    if kind then Joqer.Voix.SetRadio(target, 0) end
end

function Joqer.Contraintes.SetHood(target, enabled, secret)
    local character = Joqer.GetCharacter(target)
    if not character then return end
    character.meta.cagoule = enabled or nil
    state(target):set('cagoule', enabled and (secret and 'staff' or 'objet') or nil, true)
end

local function release(src, silent)
    local current = holding[src]
    if not current then return end
    holding[src] = nil
    if heldBy[current.target] == src then heldBy[current.target] = nil end
    if GetPlayerName(tostring(current.target)) then
        state(current.target):set('porte', nil, true)
        if not silent then TriggerClientEvent('joqer:contraintes:released', current.target) end
    end
    if GetPlayerName(tostring(src)) then state(src):set('porteur', nil, true) end
end
Joqer.Contraintes.Release = release

local function hold(src, target, mode)
    release(src, true)
    if heldBy[target] then release(heldBy[target], true) end
    if holding[target] then release(target) end
    holding[src] = { target = target, mode = mode }
    heldBy[target] = src
    state(target):set('porte', { par = src, mode = mode }, true)
    state(src):set('porteur', { cible = target, mode = mode }, true)
end

local function targetOf(src, target, distance)
    target = math.tointeger(tonumber(target))
    if not target or target == src or not Joqer.GetCharacter(src) or not Joqer.GetCharacter(target) then return nil end
    if Joqer.Joueur.IsDead(src) or state(src).menotte or not Joqer.IsNear(src, target, distance or Config.Distance) then return nil end
    return target
end
Joqer.Contraintes.TargetOf = targetOf

local function isPolice(src)
    return Joqer.Jobs.Can(src, 'knowledge.police', true) ~= nil
end
Joqer.Contraintes.IsPolice = isPolice

local function cuff(src, target, item, kind, duration)
    if state(target).menotte then return Joqer.Notify(src, '~o~Cette personne est déjà attachée.') end
    local function possible(player)
        return targetOf(player, target) ~= nil and not state(target).menotte and Joqer.Inventaire.GetCount(player, item) > 0
            and GetVehiclePedIsIn(GetPlayerPed(target), false) == 0 and (kind == 'police' and isPolice(player) or Joqer.Contraintes.IsHelpless(target))
    end
    if not possible(src) then
        return Joqer.Notify(src, kind == 'police' and '~r~La personne doit être à côté de vous, hors d\'un véhicule.' or '~r~La personne doit lever les mains ou être au sol.')
    end
    TriggerClientEvent('joqer:contraintes:beingCuffed', target, src, duration)
    Joqer.Action(src, duration, { label = 'Vous attachez la personne...', canCancel = true, anim = { dict = 'mp_arrest_paired', clip = 'cop_p2_back_right', flag = 49 } }, possible, function(player)
        if not Joqer.Inventaire.RemoveItem(player, item, 1) then return end
        Joqer.Contraintes.SetCuffed(target, kind)
        Joqer.Notify(target, '~r~Vous êtes attaché.')
        Joqer.Log('contraintes', '%s : attache %s (%s)', player, Joqer.Admin.Who(target), kind)
    end)
end

local function uncuff(src, target)
    local kind = state(target).menotte
    if not kind then return Joqer.Notify(src, '~o~Cette personne n\'est pas attachée.') end
    local needsKey = kind ~= 'serflex'
    local function possible(player)
        return targetOf(player, target) ~= nil and state(target).menotte == kind and (not needsKey or Joqer.Inventaire.GetCount(player, 'cle_menottes') > 0 or isPolice(player))
    end
    if not possible(src) then return Joqer.Notify(src, needsKey and '~r~Il faut une clé de menottes.' or '~r~Trop loin...') end
    Joqer.Action(src, needsKey and Config.DemenotterMs or Config.CouperSerflexMs, { label = 'Vous détachez la personne...', canCancel = true, anim = CUFF_ANIM }, possible, function(player)
        Joqer.Contraintes.SetCuffed(target, nil)
        if needsKey then Joqer.Inventaire.AddItem(player, 'menottes', 1) end
        Joqer.Notify(target, '~g~Vous êtes détaché.')
        Joqer.Log('contraintes', '%s : détache %s', player, Joqer.Admin.Who(target))
    end)
end

local function toggleHood(src, target)
    if state(target).cagoule then
        local function possible(player) return targetOf(player, target) ~= nil and state(target).cagoule ~= nil end
        return Joqer.Action(src, Config.CagouleMs, { label = 'Vous retirez la cagoule...', canCancel = true, anim = CUFF_ANIM }, possible, function(player)
            local fromItem = state(target).cagoule == 'objet'
            Joqer.Contraintes.SetHood(target, false)
            if fromItem then Joqer.Inventaire.AddItem(player, 'cagoule', 1) end
        end)
    end
    local function possible(player)
        return targetOf(player, target) ~= nil and Joqer.Contraintes.IsHelpless(target) and Joqer.Inventaire.GetCount(player, 'cagoule') > 0
    end
    if not possible(src) then return Joqer.Notify(src, '~r~Il faut une cagoule, et une personne attachée ou mains en l\'air.') end
    Joqer.Action(src, Config.CagouleMs, { label = 'Vous mettez la cagoule...', canCancel = true, anim = CUFF_ANIM }, possible, function(player)
        if not Joqer.Inventaire.RemoveItem(player, 'cagoule', 1) then return end
        Joqer.Contraintes.SetHood(target, true)
        Joqer.Log('contraintes', '%s : met une cagoule à %s', player, Joqer.Admin.Who(target))
    end)
end

local ACTIONS = {
    menotter = function(src, target) cuff(src, target, 'menottes', 'police', Config.MenotterMs) end,
    serflex = function(src, target) cuff(src, target, 'serflex', 'serflex', Config.SerflexMs) end,
    detacher = uncuff,
    cagoule = toggleHood,
    escorter = function(src, target)
        if holding[src] and holding[src].target == target then return release(src) end
        if not state(target).menotte and not (isPolice(src) and Joqer.Contraintes.IsHelpless(target)) then return Joqer.Notify(src, '~r~La personne doit être attachée.') end
        if GetVehiclePedIsIn(GetPlayerPed(target), false) ~= 0 then return end
        hold(src, target, 'escorte')
    end,
    porter = function(src, target)
        if holding[src] then return release(src) end
        if heldBy[target] or GetVehiclePedIsIn(GetPlayerPed(target), false) ~= 0 or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return end
        if Joqer.Contraintes.IsHelpless(target) then return hold(src, target, 'porter') end
        carryRequests[target] = { from = src, at = os.time() }
        Joqer.Notify(src, 'Demande envoyée.')
        TriggerClientEvent('joqer:contraintes:carryRequest', target, Joqer.Jobs.CharacterName(Joqer.GetCharacter(src).id))
    end,
    fouiller = function(src, target)
        if not isPolice(src) and not Joqer.Contraintes.IsHelpless(target) then return Joqer.Notify(src, '~r~La personne doit lever les mains, être attachée ou au sol.') end
        local function possible(player)
            return targetOf(player, target, Config.Distance + 1.0) ~= nil and (isPolice(player) or Joqer.Contraintes.IsHelpless(target))
        end
        if Joqer.Monde and not Joqer.Monde.Actif('fouille_anim') then
            Joqer.Notify(target, '~o~On vous fouille.')
            return Joqer.Coffres.OpenBag(src, target, { label = 'Fouille', check = possible })
        end
        Joqer.Action(src, Config.FouilleMs, { label = 'Vous fouillez la personne...', canCancel = true, anim = { dict = 'anim@gangops@facility@servers@bodysearch@', clip = 'player_search', flag = 49 } }, possible, function(player)
            Joqer.Notify(target, '~o~On vous fouille.')
            Joqer.Coffres.OpenBag(player, target, { label = 'Fouille', check = possible })
        end)
    end,
    plaquer = function(src, target)
        if not isPolice(src) or os.time() - (lastTackle[src] or 0) < Config.PlaquerDelaiSecondes then return end
        if GetVehiclePedIsIn(GetPlayerPed(target), false) ~= 0 then return end
        lastTackle[src] = os.time()
        TriggerClientEvent('joqer:contraintes:tackle', src)
        TriggerClientEvent('joqer:contraintes:tackled', target, Config.PlaquerDureeMs)
        Joqer.Log('contraintes', '%s : plaque %s', src, Joqer.Admin.Who(target))
    end,
    masque = function(src, target)
        if not Joqer.Contraintes.IsHelpless(target) and not isPolice(src) then return Joqer.Notify(src, '~r~La personne doit lever les mains ou être attachée.') end
        local function possible(player) return targetOf(player, target) ~= nil end
        Joqer.Action(src, 2000, { label = 'Vous retirez le masque...', canCancel = true, anim = CUFF_ANIM }, possible, function()
            Joqer.Inventaire.WearPieces(target, { masks = false })
        end)
    end,
    relever = function(src, target)
        if Joqer.Joueur.IsDead(target) then return end
        TriggerClientEvent('joqer:contraintes:helpUp', target)
    end
}

RegisterNetEvent('joqer:contraintes:act', function(action, target, extra)
    local src = source
    local fn = type(action) == 'string' and ACTIONS[action]
    if not fn then return end
    local distance = action == 'plaquer' and Config.PlaquerDistance + 1.0 or Config.Distance + 1.0
    local id = targetOf(src, target, distance)
    if not id then return Joqer.Notify(src, '~r~Trop loin...') end
    fn(src, id, extra)
end)

RegisterNetEvent('joqer:contraintes:carryAnswer', function(accepted)
    local src = source
    local request = carryRequests[src]
    carryRequests[src] = nil
    if not request or os.time() - request.at > 20 or not Joqer.GetCharacter(request.from) then return end
    if accepted ~= true then return Joqer.Notify(request.from, '~r~La personne a refusé.') end
    if targetOf(request.from, src) and not holding[request.from] and not heldBy[src] then hold(request.from, src, 'porter') end
end)

RegisterNetEvent('joqer:contraintes:release', function()
    local src = source
    if holding[src] then return release(src) end
    local holder = heldBy[src]
    if holder and holding[holder] and holding[holder].mode == 'porter' and not state(src).menotte and not Joqer.Joueur.IsDead(src) then release(holder) end
end)

RegisterNetEvent('joqer:contraintes:handsUp', function(up)
    local src = source
    if Joqer.GetCharacter(src) then state(src):set('mainsEnLair', up == true or nil, true) end
end)

RegisterNetEvent('joqer:contraintes:putInVehicle', function(netId)
    local src = source
    local current = holding[src]
    local vehicle = Joqer.NearEntity(src, netId, 2, 6.0)
    if not current or not vehicle or GetVehicleDoorLockStatus(vehicle) == 2 then return end
    local target = current.target
    release(src, true)
    TriggerClientEvent('joqer:contraintes:enterVehicle', target, netId)
end)

RegisterNetEvent('joqer:contraintes:pullOut', function(netId, target)
    local src = source
    target = math.tointeger(tonumber(target))
    local vehicle = Joqer.NearEntity(src, netId, 2, 6.0)
    if not vehicle or not target or not Joqer.GetCharacter(target) or Joqer.Joueur.IsDead(src) then return end
    if GetVehiclePedIsIn(GetPlayerPed(target), false) ~= vehicle or #GetEntityVelocity(vehicle) > 1.5 then return end
    local allowed = Joqer.Jobs.Can(src, 'knowledge.pulloutvehicle', true) or Joqer.Jobs.Can(src, 'knowledge.medic', true) or isPolice(src) or state(target).menotte
    if not allowed or (GetVehicleDoorLockStatus(vehicle) == 2 and not isPolice(src)) then return end
    TriggerClientEvent('joqer:menus:leaveVehicle', target)
    Joqer.Log('contraintes', '%s : fait sortir %s du véhicule', src, Joqer.Admin.Who(target))
end)

CreateThread(function()
    local function onNearest(action)
        return function(src)
            local target = Joqer.NearestPlayer(src, Config.Distance)
            if not target or not targetOf(src, target) then return Joqer.Notify(src, '~r~Aucune personne proche.') end
            ACTIONS[action](src, target)
        end
    end
    Joqer.Inventaire.RegisterAction('menottes', function(src)
        local target = Joqer.NearestPlayer(src, Config.Distance)
        if not target or not targetOf(src, target) then return Joqer.Notify(src, '~r~Aucune personne proche.') end
        cuff(src, target, 'menottes', isPolice(src) and 'police' or 'rose', Config.MenotterMs)
    end)
    Joqer.Inventaire.RegisterAction('serflex', onNearest('serflex'))
    Joqer.Inventaire.RegisterAction('cle_menottes', onNearest('detacher'))
    Joqer.Inventaire.RegisterAction('cagoule', onNearest('cagoule'))
    while true do
        Wait(1000)
        for src, current in pairs(holding) do
            if not Joqer.GetCharacter(current.target) or not Joqer.GetCharacter(src) or Joqer.Joueur.IsDead(src) or not Joqer.IsNear(src, current.target, 12.0) then release(src) end
        end
    end
end)

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    state(src):set('menotte', character.meta.menotte, true)
    state(src):set('cagoule', character.meta.cagoule and 'objet' or nil, true)
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    release(src)
    if heldBy[src] then release(heldBy[src], true) end
    carryRequests[src], lastTackle[src] = nil, nil
end)
