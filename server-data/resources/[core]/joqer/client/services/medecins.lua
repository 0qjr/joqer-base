Joqer.Medecins = {}

local Config = JoqerConfig.Medecins
local LIMP = 'move_m@injured'
local LEG_BONES = { [58271] = true, [63931] = true, [14201] = true, [2108] = true, [51826] = true, [36864] = true, [52301] = true, [20781] = true }
local ARM_BONES = { [18905] = true, [57005] = true, [61163] = true, [28252] = true, [40269] = true, [45509] = true, [22711] = true, [2992] = true }
local FALL_DAMAGE, SHOT_DAMAGE = 30, 8
local ARROW = '→→→'

local relievedUntil = 0
local limping = false
local limpAt = 0

function Joqer.Medecins.Injuries()
    return LocalPlayer.state.blessures or {}
end

RegisterNetEvent('joqer:medecins:healed', function(amount, relief)
    local ped = PlayerPedId()
    if amount and amount > 0 and not IsEntityDead(ped) then SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + amount)) end
    if relief then relievedUntil = GetGameTimer() + relief * 1000 end
    ClearPedBloodDamage(ped)
end)

CreateThread(function()
    while true do
        local injuries = Joqer.IsLoaded() and GetGameTimer() > relievedUntil and Joqer.Medecins.Injuries() or {}
        if injuries.bas or injuries.haut then
            local ped = PlayerPedId()
            if injuries.bas then
                if not limping then
                    limping = true
                    RequestAnimSet(LIMP)
                    while not HasAnimSetLoaded(LIMP) do Wait(0) end
                end
                if GetGameTimer() > limpAt then
                    limpAt = GetGameTimer() + 400
                    SetPedMovementClipset(ped, LIMP, 0.5)
                end
                DisableControlAction(0, 21, true)
                DisableControlAction(0, 22, true)
            end
            if injuries.haut then
                DisablePlayerFiring(PlayerId(), true)
                for _, control in ipairs({ 24, 25, 140, 141, 142, 257, 263 }) do DisableControlAction(0, control, true) end
            end
            Wait(0)
        else
            if limping then
                limping = false
                ResetPedMovementClipset(PlayerPedId(), 0.5)
                TriggerEvent('joqer:animations:refreshWalk')
            end
            Wait(500)
        end
    end
end)

if Config.BlessuresAuto then
    CreateThread(function()
        local last = 0
        while true do
            Wait(200)
            local ped = PlayerPedId()
            local health = GetEntityHealth(ped)
            local lost = last - health
            if Joqer.IsLoaded() and not Joqer.Joueur.IsDead() and lost > 0 and health > 0 then
                local _, bone = GetPedLastDamageBone(ped)
                if HasEntityBeenDamagedByWeapon(ped, 0, 2) and lost >= SHOT_DAMAGE then
                    if LEG_BONES[bone] then
                        TriggerServerEvent('joqer:medecins:hurt', 'bas')
                    elseif ARM_BONES[bone] then
                        TriggerServerEvent('joqer:medecins:hurt', 'haut')
                    end
                elseif HasEntityBeenDamagedByWeapon(ped, joaat('WEAPON_FALL'), 0) and lost >= FALL_DAMAGE then
                    TriggerServerEvent('joqer:medecins:hurt', 'bas')
                end
                ClearPedLastDamageBone(ped)
                ClearEntityLastWeaponDamage(ped)
            end
            last = health
        end
    end)
end

function Joqer.Medecins.Act(action, target, extra)
    TriggerServerEvent('joqer:medecins:act', action, target, extra)
end

function Joqer.Medecins.AskStop(target, part)
    CreateThread(function()
        local minutes = tonumber(Joqer.Input(('Arrêt en minutes (0 pour lever, %d maximum)'):format(Config.ArretMinutesMax), '30'))
        if minutes then Joqer.Medecins.Act('arret_' .. part, target, minutes) end
    end)
end

local function diagnosisMenu(target, parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Examen', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local data = Joqer.TriggerCallback('joqer:medecins:diagnose', target)
        local items = {}
        if not data then
            items[1] = { type = 'button', name = 'Personne hors de portée', locked = true }
        else
            items[#items + 1] = { type = 'button', name = data.name, rightLabel = data.dead and 'Inconscient' or ('%d %%'):format(math.max(0, math.min(100, data.health - 100))) }
            if data.minutes then items[#items + 1] = { type = 'button', name = 'Au sol depuis', rightLabel = data.minutes .. ' min' } end
            for part, seconds in pairs(data.injuries) do
                items[#items + 1] = { type = 'button', name = part == 'bas' and 'Blessure à la jambe' or 'Blessure au bras', rightLabel = ('%d min'):format(math.ceil(seconds / 60)) }
            end
            if type(data.traits) == 'table' then
                for key, value in pairs(data.traits) do
                    if type(value) ~= 'table' then items[#items + 1] = { type = 'button', name = tostring(key), rightLabel = tostring(value) } end
                end
            end
        end
        menu.items = items
        Joqer.RefreshMenu()
    end)
    return menu
end

local function onNearest(fn)
    return function()
        local target = Joqer.ClosestPlayer(Config.DistanceSoin + 1.0)
        if not target then return Joqer.Notify('~r~Aucune personne proche.') end
        fn(target)
    end
end

function Joqer.Medecins.Menu(parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Secours', parent = parent }
    menu.items = {
        { type = 'subtitle', name = 'Personne proche' },
        { type = 'button', name = 'Examiner', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.OpenMenu(diagnosisMenu(target, menu)) end) },
        { type = 'button', name = 'Réanimer', description = 'Il faut une trousse de soin.', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.Medecins.Act('reanimer', target) end) },
        { type = 'button', name = 'Soigner', description = 'Utilise une trousse de soin, sinon un bandage.', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.Medecins.Act('soigner', target) end) },
        { type = 'button', name = 'Arrêt haut du corps', description = 'Empêche de se battre et de tirer.', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.Medecins.AskStop(target, 'haut') end) },
        { type = 'button', name = 'Arrêt bas du corps', description = 'Empêche de courir.', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.Medecins.AskStop(target, 'bas') end) },
        { type = 'button', name = 'Porter / lâcher', rightLabel = ARROW, onSelect = onNearest(function(target) Joqer.Contraintes.Act('porter', target) end) },
        { type = 'button', name = 'Faire une facture', rightLabel = ARROW, onSelect = onNearest(function(target)
            Joqer.CloseMenu()
            Joqer.Factures.OpenCreation(target)
        end) },
        { type = 'subtitle', name = 'Service' },
        { type = 'button', name = 'Appels en cours', rightLabel = ARROW, submenu = function() return Joqer.Dispatch.Menu('Medecins', menu) end },
        { type = 'button', name = 'Demander du renfort', rightLabel = ARROW, onSelect = function() Joqer.Dispatch.Backup('Medecins') end }
    }
    return menu
end
