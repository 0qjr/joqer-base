Joqer.Admin = Joqer.Admin or {}

Joqer.Admin.Triche = Joqer.Admin.Triche or {}
local Triche = Joqer.Admin.Triche
local ARROW = '→→→'
local TITLE = 'Admin'
local SUBTITLE = 'Options de triches'
local FAST_MULTIPLIER = 1.49
local REGEN_PER_SECOND = 2
local CLEAN_RADIUS = 100.0

local PED_MODES = { 'Normal', 'Aucun', 'Beaucoup' }
local RANKS = { { 'helper', 'Helper' }, { 'moderator', 'Modérateur' }, { 'admin', 'Admin' }, { 'owner', 'Superadmin' } }

local alpha, uniformRank, uniformOn, hiddenFromStaff = 100, #RANKS, false, false
local cheats = {}
local looping = false

local function run(name, ...)
    Joqer.TriggerCallback('joqer:admin:run', name, { ... })
end

local function staffCheck()
    if Joqer.Admin.IsStaffMode() then return true end
    Joqer.Notify('~r~Vous devez activer le mode staff')
    return false
end

local function myVehicle()
    return GetVehiclePedIsIn(PlayerPedId(), false)
end

local function staffAction(fn)
    return function()
        if not staffCheck() then return end
        CreateThread(fn)
    end
end

local function resetCheats()
    local ped, player = PlayerPedId(), PlayerId()
    SetEntityInvincible(ped, false)
    SetEntityVisible(ped, true, false)
    SetPedInfiniteAmmoClip(ped, false)
    SetPedCanBeKnockedOffVehicle(ped, 0)
    SetPedCanRagdoll(ped, true)
    SetRunSprintMultiplierForPlayer(player, 1.0)
    SetSwimMultiplierForPlayer(player, 1.0)
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then
        SetEntityInvincible(vehicle, false)
        SetVehicleCanBeVisiblyDamaged(vehicle, true)
    end
end

local function cheatLoop()
    local nextRegen = 0
    while next(cheats) and Joqer.Admin.IsStaffMode() do
        local ped, player = PlayerPedId(), PlayerId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if cheats.godmode then SetEntityInvincible(ped, true) end
        if cheats.invisible then SetEntityVisible(ped, false, false) end
        if cheats.ammo then SetPedInfiniteAmmoClip(ped, true) end
        if cheats.knock then SetPedCanBeKnockedOffVehicle(ped, 1) end
        if cheats.vehicleGodmode and vehicle ~= 0 then
            SetEntityInvincible(vehicle, true)
            SetVehicleCanBeVisiblyDamaged(vehicle, false)
        end
        if cheats.stamina then RestorePlayerStamina(player, 1.0) end
        SetRunSprintMultiplierForPlayer(player, cheats.fastRun and FAST_MULTIPLIER or 1.0)
        SetSwimMultiplierForPlayer(player, cheats.fastSwim and FAST_MULTIPLIER or 1.0)
        if cheats.superJump then SetSuperJumpThisFrame(player) end
        if cheats.noRagdoll then SetPedCanRagdoll(ped, false) end
        if cheats.regen and GetGameTimer() >= nextRegen then
            local health = GetEntityHealth(ped)
            if health > 0 then SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), health + REGEN_PER_SECOND)) end
            nextRegen = GetGameTimer() + 1000
        end
        Wait(0)
    end
    looping = false
    resetCheats()
end

local function cheatToggle(key, name)
    return { type = 'checkbox', name = name, checked = cheats[key] == true, onChange = function(item, checked)
        if not staffCheck() then
            item.checked = not checked
            return
        end
        cheats[key] = checked or nil
        if not checked then resetCheats() end
        if next(cheats) and not looping then
            looping = true
            CreateThread(cheatLoop)
        end
    end }
end

local function toolToggle(key, name, set, description)
    return { type = 'checkbox', name = name, description = description, checked = Triche.IsOn(key), onChange = function(item, checked)
        if not staffCheck() then
            item.checked = not checked
            return
        end
        set(checked == true)
    end }
end

local function askPed(effectName)
    return staffAction(function()
        local model = Joqer.Input('Modèle du ped')
        if model and model ~= '' then run('effect', 'me', effectName, model) end
    end)
end

local function buildPedMenu()
    return {
        title = TITLE,
        subtitle = SUBTITLE,
        items = {
            { type = 'subtitle', name = 'Apparence' },
            { type = 'button', name = 'Modifier mon skin', locked = not Joqer.Admin.IsStaffMode(), onSelect = staffAction(function() run('skin') end) },
            { type = 'button', name = 'Changer de ped définitivement', onSelect = askPed('defped') },
            { type = 'button', name = 'Changer de ped temporairement', description = 'Jusqu\'à la prochaine connexion', onSelect = askPed('tmpped') },
            { type = 'subtitle', name = 'Armure et munitions' },
            { type = 'button', name = 'Prendre de l\'armure', locked = not Joqer.Admin.IsStaffMode(), onSelect = staffAction(function() run('armor', 'me', 100) end) },
            { type = 'button', name = 'Retirer l\'armure', locked = not Joqer.Admin.IsStaffMode(), onSelect = staffAction(function() run('armor', 'me', 0) end) },
            cheatToggle('ammo', 'Munitions illimitées'),
            { type = 'subtitle', name = 'Protection' },
            cheatToggle('godmode', 'Godmode'),
            cheatToggle('knock', 'Jamais expulsé du véhicule en tombant'),
            cheatToggle('vehicleGodmode', 'Véhicule en Godmode'),
            { type = 'subtitle', name = 'Visibilité' },
            cheatToggle('invisible', 'Invisible'),
            { type = 'slider', name = 'Transparence', description = '100 : visible, 0 : invisible', value = alpha, min = 0, max = 100, step = 10, onChange = function(item, value)
                if not staffCheck() then return end
                alpha = tonumber(value) or item.value or 100
                TriggerServerEvent('joqer:admin:alpha', alpha)
            end },
            { type = 'subtitle', name = 'Capacités' },
            cheatToggle('regen', 'Régénération'),
            cheatToggle('stamina', 'Stamina illimité'),
            cheatToggle('fastRun', 'Fast run'),
            cheatToggle('fastSwim', 'Fast swim'),
            cheatToggle('superJump', 'Super jump'),
            cheatToggle('noRagdoll', 'No ragdoll'),
            { type = 'subtitle', name = 'Soins et état' },
            { type = 'button', name = 'Heal', onSelect = staffAction(function() run('heal') end) },
            { type = 'button', name = 'Revive', onSelect = staffAction(function() run('revive') end) },
            { type = 'button', name = 'Menotter', onSelect = staffAction(function() run('effect', 'me', 'cuff', 'police') end) },
            { type = 'button', name = 'Enlever les menottes', onSelect = staffAction(function() run('effect', 'me', 'uncuff') end) },
            { type = 'button', name = 'Kill', onSelect = staffAction(function() run('suicide') end) }
        }
    }
end

local function buildVehicleMenu()
    local vehicle = myVehicle()
    return {
        title = TITLE,
        subtitle = SUBTITLE,
        items = {
            { type = 'subtitle', name = 'Apparition' },
            { type = 'button', name = 'Faire apparaître une voiture', locked = not Joqer.Admin.IsStaffMode(), onSelect = staffAction(function()
                local model = Joqer.Input('Modèle')
                if not model or model == '' then return end
                run('car', model)
            end) },
            { type = 'subtitle', name = 'Conduite' },
            toolToggle('drift', 'Mode drift admin', Triche.Drift, 'Maintenir Maj pour glisser'),
            toolToggle('turbo', 'Mode turbo admin', Triche.Turbo, 'Moteur plus puissant, encore plus avec Maj'),
            { type = 'subtitle', name = 'Entretien' },
            { type = 'button', name = 'Retourner son véhicule', onSelect = function()
                if not staffCheck() then return end
                local current = myVehicle()
                if current == 0 then return end
                local coords = GetEntityCoords(current)
                SetEntityCoords(current, coords.x, coords.y, coords.z, false, false, false, false)
                SetVehicleOnGroundProperly(current)
            end },
            { type = 'button', name = 'Réparer son véhicule', onSelect = staffAction(function() run('repair') end) },
            { type = 'button', name = 'Essence pleine', onSelect = staffAction(function() run('fullfuel') end) },
            { type = 'checkbox', name = 'Freeze son véhicule', checked = vehicle ~= 0 and IsEntityPositionFrozen(vehicle), onChange = function(item, checked)
                local current = myVehicle()
                if not staffCheck() or current == 0 then
                    item.checked = not checked
                    return
                end
                FreezeEntityPosition(current, checked == true)
            end },
            { type = 'subtitle', name = 'Temporaire et suppression' },
            { type = 'button', name = 'Rendre le véhicule temporaire', description = 'Le véhicule reste là mais n\'est plus enregistré : il disparaîtra au redémarrage', locked = vehicle == 0, onSelect = staffAction(function()
                if Joqer.Prompt({ description = 'Retirer ce véhicule de la base (son propriétaire le perd) ?' }) ~= 2 then return Joqer.Notify('~o~Action annulée') end
                run('tempvehicle')
            end) },
            { type = 'button', name = 'Supprimer son véhicule (temporaire)', description = 'Supprime l\'instance courante du véhicule', onSelect = staffAction(function() run('dv') end) },
            { type = 'button', name = 'Supprimer son véhicule (persistant)', description = 'Supprime le véhicule persistant définitivement', locked = vehicle == 0, onSelect = staffAction(function()
                if Joqer.Prompt({ description = 'Voulez-vous supprimer ceci (IRREVERSIBLE) ?' }) ~= 2 then return Joqer.Notify('~o~Suppression annulée') end
                run('deletevehiclehere')
            end) },
            { type = 'subtitle', name = 'PNJ' },
            { type = 'list', name = 'Spawn local peds', description = 'Passants et circulation autour de vous seulement', options = PED_MODES, index = Triche.PedMode or 1, onChange = function(_, index) Triche.LocalPeds(index) end },
            { type = 'subtitle', name = 'Personnalisation' },
            { type = 'button', name = 'Customisation de véhicule', description = 'Atelier gratuit', rightLabel = ARROW, locked = vehicle == 0, onSelect = staffAction(function() run('custom') end) },
            { type = 'button', name = 'Modification du handling', description = 'Réglages enregistrés pour tous les véhicules de ce modèle', rightLabel = ARROW, locked = vehicle == 0, submenu = vehicle ~= 0 and function() return Triche.HandlingMenu() end or nil }
        }
    }
end

local function buildAdvancedMenu()
    local owner = Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner
    local rankLabels = {}
    for index, rank in ipairs(RANKS) do rankLabels[index] = rank[2] end
    return {
        title = TITLE,
        subtitle = SUBTITLE,
        items = {
            { type = 'subtitle', name = 'Noms des joueurs' },
            { type = 'checkbox', name = 'Noms complets', checked = Joqer.Admin.CompleteGamertags(), onChange = function(_, checked)
                Joqer.Admin.SetCompleteGamertags(checked)
            end },
            { type = 'subtitle', name = 'Reports' },
            Joqer.Admin.ReportOption('staff'),
            Joqer.Admin.ReportOption('chat'),
            Joqer.Admin.ReportOption('x'),
            Joqer.Admin.ReportOption('y'),
            { type = 'subtitle', name = 'Tenue staff' },
            { type = 'checkbox', name = 'Porter la tenue staff', description = 'Tenue de votre rang, par-dessus vos vêtements : votre sac ne change pas', checked = uniformOn, onChange = function(item, checked)
                if not staffCheck() then
                    item.checked = not checked
                    return
                end
                uniformOn = checked == true
                TriggerServerEvent('joqer:tenues:uniform', uniformOn)
            end },
            { type = 'list', name = 'Tenue staff : rang', options = rankLabels, index = uniformRank, locked = not owner, onChange = function(_, index) uniformRank = index end },
            { type = 'button', name = 'Tenue staff : enregistrer ma tenue', description = 'Ce que vous portez devient la tenue du rang choisi', locked = not owner, onSelect = function() TriggerServerEvent('joqer:tenues:uniformSave', RANKS[uniformRank][1]) end },
            { type = 'button', name = 'Tenue staff : revenir à la tenue de la config', locked = not owner, onSelect = function() TriggerServerEvent('joqer:tenues:uniformReset', RANKS[uniformRank][1]) end },
            { type = 'subtitle', name = 'Vision et discrétion' },
            toolToggle('cadres', 'Afficher les joueurs à travers les murs', Triche.Frames),
            { type = 'checkbox', name = 'Mode caché extra', description = 'Vous n\'apparaissez plus dans les listes, les noms et les points des autres membres du staff', locked = not Joqer.Admin.Can('vanish'), checked = hiddenFromStaff, onChange = function(item, checked)
                if not staffCheck() then
                    item.checked = not checked
                    return
                end
                hiddenFromStaff = checked == true
                CreateThread(function() run('vanish') end)
            end },
            toolToggle('driveby', 'Driveby', Triche.Driveby, 'Tirer depuis un véhicule, même si le serveur l\'interdit'),
            toolToggle('blips', 'Voir les blips en bord de map', Triche.FarBlips),
            { type = 'checkbox', name = 'Voir tous les joueurs sur la carte', checked = Joqer.Admin.PlayerBlips(), onChange = function(item, checked)
                if not staffCheck() then
                    item.checked = not checked
                    return
                end
                Joqer.Admin.PlayerBlips(checked == true)
            end },
            { type = 'subtitle', name = 'Outils' },
            { type = 'button', name = 'Nettoyer la rue', onSelect = function()
                local coords = GetEntityCoords(PlayerPedId())
                ClearAreaLeaveVehicleHealth(coords.x, coords.y, coords.z, CLEAN_RADIUS, false, false, false, false)
            end }
        }
    }
end

function Joqer.Admin.BuildCheatMenu()
    return {
        title = TITLE,
        subtitle = SUBTITLE,
        items = {
            { type = 'button', name = 'Ped/Personnage', rightLabel = ARROW, submenu = buildPedMenu },
            { type = 'button', name = 'Voiture', rightLabel = ARROW, submenu = buildVehicleMenu },
            { type = 'button', name = 'Gardes du corps', rightLabel = ARROW, submenu = Triche.GuardsMenu },
            { type = 'button', name = 'Conduite', rightLabel = ARROW, submenu = Triche.DrivingMenu },
            { type = 'button', name = 'Options avancées', rightLabel = ARROW, submenu = buildAdvancedMenu }
        }
    }
end
