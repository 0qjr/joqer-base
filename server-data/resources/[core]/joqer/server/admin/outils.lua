local Admin = Joqer.Admin
local say, command, who = Admin.Say, Admin.Command, Admin.Who
local effect = Admin.RegisterEffect
local ATA_SECONDS = 30 * 60

local options = {}

local function number(value, default)
    return math.floor(tonumber(value) or default)
end

effect('hood', function(_, target) Joqer.Contraintes.SetHood(target, true, true) end)
effect('unhood', function(_, target) Joqer.Contraintes.SetHood(target, false) end)
effect('hoodtoggle', function(_, target) Joqer.Contraintes.SetHood(target, Player(target).state.cagoule == nil, true) end)
effect('cuff', function(_, target, kind) Joqer.Contraintes.SetCuffed(target, kind or 'police') end)
effect('uncuff', function(_, target) Joqer.Contraintes.SetCuffed(target, nil) end)
effect('atahaut', function(_, target, minutes) Joqer.Medecins.SetInjury(target, 'haut', minutes and number(minutes, 0) * 60 or ATA_SECONDS) end)
effect('atabas', function(_, target, minutes) Joqer.Medecins.SetInjury(target, 'bas', minutes and number(minutes, 0) * 60 or ATA_SECONDS) end)
effect('clearata', function(_, target) Joqer.Medecins.ClearInjuries(target) end)
effect('me', function(_, target, text) if text then Joqer.Me(target, text) end end)
effect('texte', function(_, target, text) Joqer.Interactions.SetPersonText(target, text) end)
effect('nu', function(_, target) TriggerClientEvent('joqer:tenues:montrer', target, 'nu') end)
effect('tenuealeatoire', function(_, target) TriggerClientEvent('joqer:tenues:montrer', target, 'aleatoire') end)
effect('rhabiller', function(_, target) Joqer.Inventaire.RefreshClothes(target) end)
effect('tenue', function(src, target, id)
    local outfit = Joqer.Tenues.Get(number(id, 0))
    if not outfit then return say(src, '~r~Tenue introuvable.') end
    TriggerClientEvent('joqer:tenues:montrer', target, outfit.pieces)
end)
effect('defped', function(src, target, model)
    if not model or not Joqer.Joueur.SetPed(target, model, true) then say(src, '~r~Modèle invalide.') end
end)
effect('tmpped', function(src, target, model)
    if not model or not Joqer.Joueur.SetPed(target, model, false) then say(src, '~r~Modèle invalide.') end
end)
effect('volerskin', function(src, target)
    local character = Joqer.GetCharacter(target)
    if src == target or not character then return end
    TriggerClientEvent('joqer:tenues:copier', src, character.appearance, target)
end)
effect('messagerouge', function(_, target, text)
    if text then TriggerClientEvent('joqer:admin:redMessage', target, text) end
end)

function Admin.PlayerOptions(target)
    return options[target] or {}
end

local function playerOption(key, apply)
    return function(src, args)
        local target = Admin.OnlineTarget(src, args[1])
        if not target then return end
        options[target] = options[target] or {}
        options[target][key] = not options[target][key] or nil
        apply(target, options[target][key] == true)
        say(src, ('~g~%s : %s.'):format(who(target), options[target][key] and 'activé' or 'désactivé'))
    end
end

command('boostpoings', playerOption('boosted', function(target, enabled) Player(target).state:set('poingsRenforces', enabled or nil, true) end), { hidden = true })
command('seulpourlui', playerOption('onlyHim', function(target, enabled) Player(target).state:set('seulVisible', enabled or nil, true) end), { hidden = true, group = 'owner' })

local SANCTIONS = {
    mutevoice = { kind = 'mute_voice', label = 'voix coupée', lifted = 'voix rendue' },
    mutechat = { kind = 'mute_chat', label = 'chat coupé', lifted = 'chat rendu' },
    banillegal = { kind = 'illegal', label = 'banni de l\'illégal', lifted = 'illégal de nouveau autorisé' },
    banarmes = { kind = 'weapons', label = 'banni des armes', lifted = 'armes de nouveau autorisées' },
    mortrp = { kind = 'mort_rp', label = 'attend une mort RP', lifted = 'n\'attend plus de mort RP' }
}
for name, definition in pairs(SANCTIONS) do
    command(name, function(src, args)
        if not args[1] then return say(src, ('~r~Usage : /%s <id perso> [durée] [raison]'):format(name)) end
        local charId, target, fullName, license, group = Admin.CharacterTarget(src, args[1])
        if not charId or not license then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
        if target ~= src and not Admin.Outranks(src, group) then return say(src, '~r~Rang égal ou supérieur au vôtre.') end
        if Joqer.Sanctions.Summary(license).flags[definition.kind] then
            Joqer.Sanctions.Lift(license, definition.kind)
            if target then Joqer.Notify(target, '~g~Staff : ' .. definition.lifted .. '.') end
            return say(src, ('~g~%s : %s.'):format(fullName, definition.lifted))
        end
        local seconds = args[2] and Admin.ParseDuration(args[2]) or 0
        local reason = table.concat(args, ' ', args[2] and Admin.ParseDuration(args[2]) and 3 or 2)
        Joqer.Sanctions.Add(license, definition.kind, { seconds = seconds, reason = reason, author = src, charId = charId })
        local duration = seconds > 0 and (' pendant ' .. Admin.DurationLabel(seconds)) or ''
        if target then Joqer.Notify(target, ('~r~Staff : %s%s. %s'):format(definition.label, duration, reason), nil, 12000) end
        say(src, ('~g~%s : %s%s.'):format(fullName, definition.label, duration))
    end, { console = true })
end

command('avertir', function(src, args)
    local silent = args[2] == 'discret'
    local reason = table.concat(args, ' ', silent and 3 or 2)
    if not args[1] or reason == '' then return say(src, '~r~Usage : /avertir <id perso> [discret] <raison>') end
    local charId, target, name, license, group = Admin.CharacterTarget(src, args[1])
    if not charId or not license then return say(src, ('~r~Personnage %s introuvable.'):format(args[1])) end
    if target ~= src and not Admin.Outranks(src, group) then return say(src, '~r~Rang égal ou supérieur au vôtre.') end
    Joqer.Sanctions.Add(license, 'warn', { reason = reason, author = src, charId = charId })
    if target and not silent then TriggerClientEvent('joqer:admin:redMessage', target, 'Avertissement du staff : ' .. reason) end
    say(src, ('~g~%s averti%s.'):format(name, silent and ' (discrètement)' or ''))
end, { console = true })

local function vehicleOf(src, netId)
    return Joqer.NearEntity(src, netId, 2, 50.0)
end

command('ejectvehicle', function(src, args)
    local vehicle = vehicleOf(src, args[1])
    if not vehicle then return end
    for id in pairs(Joqer.GetPlayers()) do
        if GetVehiclePedIsIn(GetPlayerPed(id), false) == vehicle then TriggerClientEvent('joqer:admin:eject', id) end
    end
end, { hidden = true })

command('purgevehicle', function(src, args)
    local vehicle = vehicleOf(src, args[1])
    if not vehicle then return end
    local plate = Joqer.PlateOf(vehicle)
    DeleteEntity(vehicle)
    Joqer.Vehicules.Untrack(plate)
    local removed = MySQL.update.await('DELETE FROM `joqer_vehicles` WHERE `plate` = ?', { plate }) or 0
    if removed > 0 then TriggerEvent('joqer:vehicules:deleted', plate) end
    say(src, removed > 0 and ('~g~Véhicule %s supprimé de la base.'):format(plate) or '~o~Véhicule supprimé (il n\'était pas enregistré).')
end, { hidden = true, group = 'admin' })

Joqer.RegisterCallback('joqer:admin:staffOnDuty', function(src)
    if not Joqer.HasGroup(src, 'owner') then return nil end
    local list = {}
    for id, player in pairs(Joqer.GetPlayers()) do
        if Joqer.HasGroup(id, 'helper') then
            list[#list + 1] = { source = id, name = player.name, group = player.group, onDuty = Admin.IsStaffMode(id) and not Joqer.HasGroup(id, 'owner') or Admin.IsStaffMode(id) }
        end
    end
    table.sort(list, function(a, b) return Joqer.GroupRank(a.group) > Joqer.GroupRank(b.group) end)
    return list
end)

Joqer.RegisterCallback('joqer:admin:blips', function(src)
    if not Joqer.HasGroup(src, 'admin') or not Admin.IsStaffMode(src) then return nil end
    local bucket, list = GetPlayerRoutingBucket(src), {}
    for id, player in pairs(Joqer.GetPlayers()) do
        if id ~= src and player.character and GetPlayerRoutingBucket(id) == bucket then
            local coords = GetEntityCoords(GetPlayerPed(id))
            list[#list + 1] = { id = id, name = ('%s %s'):format(player.character.firstname, player.character.lastname), x = coords.x, y = coords.y, z = coords.z, inVehicle = GetVehiclePedIsIn(GetPlayerPed(id), false) ~= 0 }
        end
    end
    return list
end)

command('tempvehicle', function(src)
    local vehicle = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if vehicle == 0 then return end
    local plate = Joqer.PlateOf(vehicle)
    if (MySQL.update.await('DELETE FROM `joqer_vehicles` WHERE `plate` = ?', { plate }) or 0) == 0 then return say(src, '~o~Ce véhicule est déjà temporaire.') end
    Joqer.Vehicules.Untrack(plate)
    TriggerEvent('joqer:vehicules:deleted', plate)
    Joqer.Log('admin', '%s : véhicule %s rendu temporaire', src, plate)
    say(src, ('~g~Le véhicule %s est maintenant temporaire.'):format(plate))
end, { hidden = true, group = 'admin' })

RegisterNetEvent('joqer:admin:alpha', function(value)
    local src = source
    value = math.floor(tonumber(value) or 100)
    if not Joqer.HasGroup(src, 'admin') or not Admin.IsStaffMode(src) then return end
    Player(src).state:set('transparence', value < 100 and math.max(0, value) or nil, true)
end)

local GUARD_MODELS = { s_m_m_bouncer_01 = true, s_m_m_highsec_01 = true, s_m_y_blackops_01 = true, a_c_rottweiler = true }
local GUARD_WEAPONS = { WEAPON_UNARMED = true, WEAPON_PISTOL = true, WEAPON_CARBINERIFLE = true, WEAPON_STUNGUN = true }
local MAX_GUARDS = 6
local guards = {}

local function clearGuards(src)
    for _, ped in ipairs(guards[src] or {}) do
        if DoesEntityExist(ped) then DeleteEntity(ped) end
    end
    guards[src] = nil
end

RegisterNetEvent('joqer:admin:addGuard', function(model, weapon)
    local src = source
    if not Joqer.HasGroup(src, 'admin') or not Admin.IsStaffMode(src) or not GUARD_MODELS[model] or not GUARD_WEAPONS[weapon] then return end
    local list = {}
    for _, ped in ipairs(guards[src] or {}) do
        if DoesEntityExist(ped) then list[#list + 1] = ped end
    end
    guards[src] = list
    if #list >= MAX_GUARDS then return say(src, ('~r~%d gardes au maximum.'):format(MAX_GUARDS)) end
    local coords = GetEntityCoords(GetPlayerPed(src))
    local ped = CreatePed(4, GetHashKey(model), coords.x + 1.5, coords.y + 1.5, coords.z, 0.0, true, true)
    local deadline = GetGameTimer() + 3000
    while not DoesEntityExist(ped) and GetGameTimer() < deadline do Wait(50) end
    if not DoesEntityExist(ped) then return say(src, '~r~Garde impossible à créer ici.') end
    SetEntityRoutingBucket(ped, GetPlayerRoutingBucket(src))
    list[#list + 1] = ped
    TriggerClientEvent('joqer:admin:guard', src, NetworkGetNetworkIdFromEntity(ped), weapon)
    Joqer.Log('admin', '%s : garde du corps %s', src, model)
end)

RegisterNetEvent('joqer:admin:clearGuards', function() clearGuards(source) end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(guards) do clearGuards(src) end
end)

AddEventHandler('joqer:core:playerDropped', function(src)
    options[src] = nil
    clearGuards(src)
end)
