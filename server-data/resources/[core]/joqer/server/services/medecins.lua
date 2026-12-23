Joqer.Medecins = {}

local Config = JoqerConfig.Medecins
local PARTS = { haut = 'haut du corps', bas = 'bas du corps' }

local function onDuty(src)
    return Joqer.Jobs.Can(src, 'knowledge.medic', true)
end

function Joqer.Medecins.Available(except)
    for _, src in ipairs(Joqer.Dispatch.OnDuty('Medecins')) do
        if src ~= except and not Joqer.Joueur.IsDead(src) then return true end
    end
    return false
end

local function sync(src, character)
    local now, view = os.time(), {}
    for part in pairs(PARTS) do
        local until_ = character.meta.blessures and tonumber(character.meta.blessures[part])
        if until_ and until_ > now then view[part] = until_ - now end
    end
    Player(src).state:set('blessures', next(view) and view or nil, true)
end

function Joqer.Medecins.SetInjury(target, part, seconds)
    local character = Joqer.GetCharacter(target)
    if not character or not PARTS[part] then return false end
    character.meta.blessures = type(character.meta.blessures) == 'table' and character.meta.blessures or {}
    character.meta.blessures[part] = seconds > 0 and os.time() + seconds or nil
    sync(target, character)
    return true
end

function Joqer.Medecins.ClearInjuries(target)
    local character = Joqer.GetCharacter(target)
    if not character then return end
    character.meta.blessures = nil
    sync(target, character)
end

function Joqer.Medecins.Injuries(src)
    return Player(src).state.blessures or {}
end

RegisterNetEvent('joqer:medecins:hurt', function(part)
    local src = source
    if not Config.BlessuresAuto or not PARTS[part] or not Joqer.GetCharacter(src) or Joqer.Admin.HasBypass(src) then return end
    if Joqer.Medecins.Injuries(src)[part] then return end
    Joqer.Medecins.SetInjury(src, part, Config.BlessureMinutes * 60)
    Joqer.Notify(src, part == 'bas' and '~o~Vous êtes blessé à la jambe.' or '~o~Vous êtes blessé au bras.', nil, 7000)
end)

AddEventHandler('joqer:core:characterLoaded', function(src, character) sync(src, character) end)

CreateThread(function()
    while true do
        Wait(10000)
        for src, player in pairs(Joqer.GetPlayers()) do
            if player.character and player.character.meta.blessures then sync(src, player.character) end
        end
    end
end)

local function revive(src, target)
    if not onDuty(src) then return Joqer.Notify(src, '~r~Seul un médecin en service peut réanimer.') end
    local function possible(player)
        return onDuty(player) ~= nil and Joqer.Joueur.IsDead(target) and not Joqer.Joueur.IsDead(player) and Joqer.IsNear(player, target, Config.DistanceSoin + 1.0) and Joqer.Inventaire.GetCount(player, 'kit_soin') > 0
    end
    if not possible(src) then return Joqer.Notify(src, '~r~Il faut une trousse de soin, à côté du blessé.') end
    Joqer.Action(src, Config.ReanimerMs, { label = 'Réanimation...', canCancel = true, anim = { dict = 'mini@cpr@char_a@cpr_str', clip = 'cpr_pumpchest', flag = 1 } }, possible, function(player)
        if not Joqer.Inventaire.RemoveItem(player, 'kit_soin', 1) then return end
        Joqer.Joueur.Revive(target)
        Joqer.Notify(player, '~g~La personne est réanimée.')
        Joqer.Log('medecins', '%s : réanime %s', player, Joqer.Admin.Who(target))
    end)
end

local function heal(src, target, item)
    local care = Config.Soins[item]
    if not care then return end
    local function possible(player)
        return Joqer.Inventaire.GetCount(player, item) > 0 and not Joqer.Joueur.IsDead(target) and (player == target or Joqer.IsNear(player, target, Config.DistanceSoin + 1.0))
    end
    if not possible(src) then return Joqer.Notify(src, '~r~Soin impossible.') end
    Joqer.Action(src, care.duree, { label = 'Soin en cours...', canCancel = true, anim = { dict = 'amb@medic@standing@tendtodead@idle_a', clip = 'idle_a', flag = 49 } }, possible, function(player)
        if not Joqer.Inventaire.RemoveItem(player, item, 1) then return end
        TriggerClientEvent('joqer:medecins:healed', target, care.soin, care.calmeSecondes)
        if care.repare then Joqer.Medecins.ClearInjuries(target) end
        if target ~= player then Joqer.Notify(target, '~g~On vous a soigné.') end
        Joqer.Log('medecins', '%s : soigne %s (%s)', player, Joqer.Admin.Who(target), item)
    end)
end

RegisterNetEvent('joqer:medecins:act', function(action, target, extra)
    local src = source
    target = math.tointeger(tonumber(target))
    if not target or not Joqer.GetCharacter(src) or not Joqer.GetCharacter(target) or Joqer.Joueur.IsDead(src) or not Joqer.IsNear(src, target, Config.DistanceSoin + 1.0) then return end
    if action == 'reanimer' then return revive(src, target) end
    if action == 'soigner' then
        local item = Joqer.Inventaire.GetCount(src, 'kit_soin') > 0 and 'kit_soin' or 'bandage'
        return heal(src, target, item)
    end
    if action == 'arret_haut' or action == 'arret_bas' then
        if not onDuty(src) and not Joqer.Jobs.Can(src, 'knowledge.addata', true) then return end
        local minutes = math.floor(tonumber(extra) or 0)
        if minutes < 0 or minutes > Config.ArretMinutesMax then return end
        local part = action == 'arret_haut' and 'haut' or 'bas'
        Joqer.Medecins.SetInjury(target, part, minutes * 60)
        Joqer.Notify(src, minutes > 0 and ('~g~Arrêt de %d min (%s).'):format(minutes, PARTS[part]) or '~g~Arrêt levé.')
        Joqer.Notify(target, minutes > 0 and ('~o~Un médecin vous arrête %d min (%s).'):format(minutes, PARTS[part]) or '~g~Votre arrêt est levé.')
        Joqer.Log('medecins', '%s : arrêt %s de %d min pour %s', src, part, minutes, Joqer.Admin.Who(target))
    end
end)

Joqer.RegisterCallback('joqer:medecins:diagnose', function(src, target)
    target = math.tointeger(tonumber(target))
    if not onDuty(src) or not target or not Joqer.GetCharacter(target) or not Joqer.IsNear(src, target, 5.0) then return nil end
    local death = Joqer.Joueur.GetLastDeath(target)
    local character = Joqer.GetCharacter(target)
    local traits = type(character.meta.joueur) == 'table' and character.meta.joueur.medicTraits or nil
    return {
        name = Joqer.Jobs.CharacterName(character.id), dead = character.isDead, health = GetEntityHealth(GetPlayerPed(target)),
        injuries = Joqer.Medecins.Injuries(target), weapon = character.isDead and death and death.weapon or nil, minutes = character.isDead and death and (os.time() - death.at) // 60 or nil, traits = traits
    }
end)

function Joqer.Medecins.Call(src, details)
    local character = Joqer.GetCharacter(src)
    local count = Joqer.Dispatch.Send('Medecins', {
        title = 'Personne inconsciente',
        text = Joqer.CleanText(details, 64) or ('%s ne répond plus'):format(Joqer.Jobs.CharacterName(character.id)),
        coords = GetEntityCoords(GetPlayerPed(src)), from = src
    })
    return count > 0
end

CreateThread(function()
    Joqer.Inventaire.RegisterAction('soin', function(src, entry)
        if entry.name == 'kit_soin' then
            local target = Joqer.NearestPlayer(src, Config.DistanceSoin, Joqer.Joueur.IsDead)
            if target and onDuty(src) then return revive(src, target) end
        end
        heal(src, src, entry.name)
    end)
end)
