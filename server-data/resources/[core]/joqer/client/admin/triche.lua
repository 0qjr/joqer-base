Joqer.Admin = Joqer.Admin or {}
Joqer.Admin.Triche = Joqer.Admin.Triche or {}

local Triche = Joqer.Admin.Triche
local TITLE, ARROW = 'Admin', '→→→'
local BLIP_SPRITES = 920
local GUARD_WEAPONS = { { 'WEAPON_UNARMED', 'Sans arme' }, { 'WEAPON_PISTOL', 'Pistolet' }, { 'WEAPON_CARBINERIFLE', 'Fusil d\'assaut' }, { 'WEAPON_STUNGUN', 'Taser' } }
local GUARD_MODELS = { { 's_m_m_bouncer_01', 'Videur' }, { 's_m_m_highsec_01', 'Costume' }, { 's_m_y_blackops_01', 'Commando' }, { 'a_c_rottweiler', 'Chien' } }
local STYLES = { { 'Tranquille', 786603, 14.0 }, { 'Normal', 786603, 22.0 }, { 'Rapide', 1074528293, 35.0 }, { 'Sans règles', 786468, 55.0 } }

local active = {}

function Triche.IsOn(key)
    return active[key] == true
end

local function async(fn)
    return function(item) CreateThread(function() fn(item) end) end
end

local function loop(key, enabled, step, stop)
    if active[key] == enabled then return end
    active[key] = enabled or nil
    if not enabled then return end
    CreateThread(function()
        while active[key] and Joqer.Admin.IsStaffMode() do Wait(step() or 0) end
        active[key] = nil
        if stop then stop() end
    end)
end

local function drivenVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    return vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped and vehicle or 0
end

function Triche.Drift(enabled)
    local last = 0
    loop('drift', enabled, function()
        local vehicle = drivenVehicle()
        if last ~= 0 and last ~= vehicle and DoesEntityExist(last) then SetVehicleReduceGrip(last, false) end
        last = vehicle
        if vehicle ~= 0 then SetVehicleReduceGrip(vehicle, IsControlPressed(0, 21)) end
    end, function() if last ~= 0 and DoesEntityExist(last) then SetVehicleReduceGrip(last, false) end end)
end

function Triche.Turbo(enabled)
    loop('turbo', enabled, function()
        local vehicle = drivenVehicle()
        if vehicle ~= 0 then SetVehicleCheatPowerIncrease(vehicle, IsControlPressed(0, 21) and 6.0 or 2.0) end
    end)
end

function Triche.Driveby(enabled)
    loop('driveby', enabled, function()
        SetPlayerCanDoDriveBy(PlayerId(), true)
        SetPedConfigFlag(PlayerPedId(), 184, true)
    end)
end

local function setBlipsRange(shortRange, touched)
    for sprite = 1, BLIP_SPRITES do
        local blip = GetFirstBlipInfoId(sprite)
        while DoesBlipExist(blip) do
            if shortRange then
                if touched[blip] then SetBlipAsShortRange(blip, true) end
            elseif IsBlipShortRange(blip) then
                touched[blip] = true
                SetBlipAsShortRange(blip, false)
            end
            blip = GetNextBlipInfoId(sprite)
        end
    end
end

function Triche.FarBlips(enabled)
    local touched = {}
    loop('blips', enabled, function()
        setBlipsRange(false, touched)
        return 3000
    end, function() setBlipsRange(true, touched) end)
end

function Triche.Frames(enabled)
    loop('cadres', enabled, function()
        local here = GetEntityCoords(PlayerPedId())
        for _, player in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(player)
            local coords = GetEntityCoords(ped)
            if player ~= PlayerId() and #(coords - here) < 300.0 then
                local topOn, topX, topY = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z + 1.0)
                local lowOn, _, lowY = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z - 1.0)
                if topOn and lowOn then
                    local height = math.abs(lowY - topY)
                    local width, middle = height * 0.28, (topY + lowY) / 2
                    DrawRect(topX, topY, width, 0.0015, 255, 46, 126, 220)
                    DrawRect(topX, lowY, width, 0.0015, 255, 46, 126, 220)
                    DrawRect(topX - width / 2, middle, 0.001, height, 255, 46, 126, 220)
                    DrawRect(topX + width / 2, middle, 0.001, height, 255, 46, 126, 220)
                end
            end
        end
    end)
end

function Triche.LocalPeds(mode)
    Triche.PedMode = mode
    loop('peds', mode ~= 1, function()
        local density = Triche.PedMode == 3 and 3.0 or 0.0
        SetPedDensityMultiplierThisFrame(density)
        SetScenarioPedDensityMultiplierThisFrame(density, density)
        SetVehicleDensityMultiplierThisFrame(density)
        SetRandomVehicleDensityMultiplierThisFrame(density)
    end)
end

AddStateBagChangeHandler('transparence', '', function(bagName, _, value)
    local player = GetPlayerFromStateBagName(bagName)
    if player == 0 then return end
    local ped = GetPlayerPed(player)
    if value then SetEntityAlpha(ped, math.floor(value * 2.55), false) else ResetEntityAlpha(ped) end
end)

CreateThread(function()
    while true do
        Wait(2000)
        for _, player in ipairs(GetActivePlayers()) do
            local value = Player(GetPlayerServerId(player)).state.transparence
            local ped = GetPlayerPed(player)
            if value and GetEntityAlpha(ped) == 255 then SetEntityAlpha(ped, math.floor(value * 2.55), false) end
        end
    end
end)

local guards = {}
local guardModel, guardWeapon = 1, 2

RegisterNetEvent('joqer:admin:guard', function(netId, weapon)
    local ped = Joqer.EntityFromNet(netId, 5000)
    if not ped or ped == 0 or not Joqer.TakeControl(ped) then return end
    guards[#guards + 1] = netId
    local group = GetPedGroupIndex(PlayerPedId())
    SetPedAsGroupLeader(PlayerPedId(), group)
    SetPedAsGroupMember(ped, group)
    SetPedNeverLeavesGroup(ped, true)
    SetGroupFormation(group, 1)
    SetPedRelationshipGroupHash(ped, GetPedRelationshipGroupHash(PlayerPedId()))
    SetPedCombatAbility(ped, 2)
    SetPedCombatAttributes(ped, 46, true)
    SetPedCombatAttributes(ped, 5, true)
    SetPedKeepTask(ped, true)
    SetEntityMaxHealth(ped, 400)
    SetEntityHealth(ped, 400)
    SetPedArmour(ped, 100)
    if weapon and weapon ~= 'WEAPON_UNARMED' then
        GiveWeaponToPed(ped, joaat(weapon), 500, false, true)
        SetPedInfiniteAmmo(ped, true, joaat(weapon))
        SetPedDropsWeaponsWhenDead(ped, false)
    end
end)

function Triche.GuardsMenu()
    local models, weapons = {}, {}
    for index, entry in ipairs(GUARD_MODELS) do models[index] = entry[2] end
    for index, entry in ipairs(GUARD_WEAPONS) do weapons[index] = entry[2] end
    return {
        title = TITLE, subtitle = 'Gardes du corps',
        items = {
            { type = 'list', name = 'Apparence', options = models, index = guardModel, onChange = function(_, index) guardModel = index end },
            { type = 'list', name = 'Arme', options = weapons, index = guardWeapon, onChange = function(_, index) guardWeapon = index end },
            { type = 'button', name = 'Appeler un garde', description = 'Il vous suit, monte dans votre véhicule et vous défend (6 au maximum)', onSelect = function()
                TriggerServerEvent('joqer:admin:addGuard', GUARD_MODELS[guardModel][1], GUARD_WEAPONS[guardWeapon][1])
            end },
            { type = 'button', name = 'Renvoyer les gardes', onSelect = function()
                guards = {}
                TriggerServerEvent('joqer:admin:clearGuards')
            end }
        }
    }
end

local style = 2

function Triche.DrivingMenu()
    local labels = {}
    for index, entry in ipairs(STYLES) do labels[index] = entry[1] end
    local function drive(fn)
        return function()
            local vehicle = drivenVehicle()
            if vehicle == 0 then return Joqer.Notify('~r~Vous devez être au volant.') end
            fn(PlayerPedId(), vehicle, STYLES[style])
        end
    end
    return {
        title = TITLE, subtitle = 'Conduite automatique',
        items = {
            { type = 'list', name = 'Style', options = labels, index = style, onChange = function(_, index)
                style = index
                local vehicle = drivenVehicle()
                if vehicle ~= 0 then
                    SetDriveTaskDrivingStyle(PlayerPedId(), STYLES[index][2])
                    SetDriveTaskCruiseSpeed(PlayerPedId(), STYLES[index][3])
                end
            end },
            { type = 'button', name = 'Conduire jusqu\'au point GPS', onSelect = drive(function(ped, vehicle, choice)
                local blip = GetFirstBlipInfoId(8)
                if not DoesBlipExist(blip) then return Joqer.Notify('~r~Aucun point posé sur la carte.') end
                local coords = GetBlipInfoIdCoord(blip)
                TaskVehicleDriveToCoordLongrange(ped, vehicle, coords.x, coords.y, coords.z, choice[3], choice[2], 10.0)
            end) },
            { type = 'button', name = 'Se promener', onSelect = drive(function(ped, vehicle, choice) TaskVehicleDriveWander(ped, vehicle, choice[3], choice[2]) end) },
            { type = 'button', name = 'Reprendre le volant', onSelect = function() ClearPedTasks(PlayerPedId()) end }
        }
    }
end

local function modelMenu(model, parent)
    local menu = { title = TITLE, subtitle = 'Véhicule ' .. model, parent = parent, items = {} }
    local function send(key, value)
        TriggerServerEvent('joqer:vehicules:setReglage', model, key, value)
        Wait(300)
        menu.rebuild()
        Joqer.RefreshMenu()
    end
    local function field(label, key, current, description, unit)
        return { type = 'button', name = label, description = description, rightLabel = current and (('%.3f'):format(current):gsub('%.?0+$', '') .. unit) or 'Valeur du jeu', onSelect = async(function()
            local text = Joqer.Input(label .. ' (vide : valeur du jeu)', nil, current and tostring(current) or nil)
            if text == nil then return end
            local value = tonumber((text:gsub(',', '.')))
            if text ~= '' and not value then return Joqer.Notify('~r~Nombre invalide.') end
            send(key, value)
        end) }
    end
    function menu.rebuild()
        local entry = Joqer.Vehicules.Reglages()[model] or {}
        local driven = drivenVehicle()
        if driven ~= 0 and GetEntityModel(driven) ~= joaat(model) then driven = 0 end
        local items = {
            field('Vitesse maximale', 'vitesse', entry.vitesse, 'Bride le véhicule à cette vitesse', ' km/h'),
            field('Poids du coffre', 'poids', entry.poids, 'Poids maximum rangé dans le coffre', ' kg'),
            field('Cases du coffre', 'slots', entry.slots, '60 cases au plus', ''),
            { type = 'subtitle', name = 'Conduite' }
        }
        for _, definition in ipairs(JoqerConfig.Vehicules.Conduite) do
            local value = entry.conduite and entry.conduite[definition.key]
            local now = driven ~= 0 and (' En ce moment : %.3f.'):format(Joqer.Vehicules.GetHandling(driven, definition.key)) or ''
            items[#items + 1] = field(definition.label, definition.key, value, ('De %s à %s.%s'):format(definition.min, definition.max, now), '')
        end
        items[#items + 1] = { type = 'button', name = '~r~Remettre les valeurs du jeu', onSelect = async(function()
            TriggerServerEvent('joqer:vehicules:resetReglages', model)
            Wait(300)
            menu.rebuild()
            Joqer.RefreshMenu()
        end) }
        menu.items = items
    end
    menu.rebuild()
    return menu
end

local function currentModel()
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    local name = vehicle ~= 0 and GetEntityArchetypeName(vehicle)
    return name and name ~= '' and name:lower() or nil
end

function Triche.HandlingMenu(parent)
    local model = currentModel()
    return model and modelMenu(model, parent) or nil
end

function Joqer.Admin.VehicleConfigMenu(parent)
    local menu = { title = TITLE, subtitle = '🚙 Config véhicules', parent = parent, items = {} }
    local model = currentModel()
    menu.items[1] = { type = 'button', name = 'Le véhicule où je suis', rightLabel = model or 'Aucun', locked = not model, submenu = model and function() return modelMenu(model, menu) end or nil }
    menu.items[2] = { type = 'button', name = 'Choisir un modèle', rightLabel = ARROW, onSelect = async(function()
        local text = Joqer.Input('Modèle du véhicule (ex : sultan)')
        if not text or text == '' then return end
        text = text:lower():gsub('%s', '')
        if not IsModelInCdimage(joaat(text)) or not IsModelAVehicle(joaat(text)) then return Joqer.Notify('~r~Modèle inconnu.') end
        Joqer.OpenMenu(modelMenu(text, menu))
    end) }
    menu.items[3] = { type = 'subtitle', name = 'Modèles réglés' }
    local names = {}
    for name in pairs(Joqer.Vehicules.Reglages()) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        menu.items[#menu.items + 1] = { type = 'button', name = name, rightLabel = ARROW, submenu = function() return modelMenu(name, menu) end }
    end
    if #names == 0 then menu.items[4] = { type = 'button', name = 'Aucun : tous les véhicules ont les valeurs du jeu' } end
    return menu
end
