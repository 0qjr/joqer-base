Joqer.Admin = Joqer.Admin or {}

local PLACE_KEYS = { { 'Z/S/Q/D', 'déplacer' }, { 'A/E', 'monter / descendre' }, { 'Molette', 'tourner' }, { 'Entrée', 'valider' }, { 'Retour', 'annuler' } }

local COMPONENTS = { masks = 1, torsos = 3, pants = 4, bags = 5, shoes = 6, necks = 7, undershirts = 8, vests = 9, decals = 10, jackets = 11 }
local PROPS = { hats = 0, glasses = 1, earrings = 2, watches = 6, bracelets = 7 }

RegisterNetEvent('joqer:tenues:montrer', function(pieces)
    local ped = PlayerPedId()
    if pieces == 'aleatoire' then
        SetPedRandomComponentVariation(ped, 0)
        SetPedRandomProps(ped)
        return
    end
    if pieces == 'nu' then
        pieces = {}
        local naked = JoqerConfig.Inventaire.NakedComponents[GetEntityModel(ped) == joaat('mp_f_freemode_01') and 'mp_f_freemode_01' or 'mp_m_freemode_01']
        for category in pairs(COMPONENTS) do pieces[category] = { id = naked[category] or 0, tex = 0 } end
        ClearAllPedProps(ped)
    end
    for category, piece in pairs(pieces) do
        if COMPONENTS[category] then
            SetPedComponentVariation(ped, COMPONENTS[category], piece.id, piece.tex, 0)
        elseif PROPS[category] then
            if piece.id < 0 then ClearPedProp(ped, PROPS[category]) else SetPedPropIndex(ped, PROPS[category], piece.id, piece.tex, true) end
        end
    end
end)

RegisterNetEvent('joqer:tenues:copier', function(appearance, target)
    if type(appearance) ~= 'table' then return end
    local other = GetPlayerPed(GetPlayerFromServerId(target))
    local model = appearance.model
    if model and GetEntityModel(PlayerPedId()) ~= joaat(model) then Joqer.Joueur.SetModel(model) end
    if other ~= 0 then ClonePedToTarget(other, PlayerPedId()) elseif appearance.skin then Joqer.Joueur.ApplySkin(PlayerPedId(), appearance.skin) end
end)

local redMessage = 0
RegisterNetEvent('joqer:admin:redMessage', function(text)
    redMessage = redMessage + 1
    local token = redMessage
    PlaySoundFrontend(-1, 'CHECKPOINT_MISSED', 'HUD_MINI_GAME_SOUNDSET', true)
    CreateThread(function()
        local deadline = GetGameTimer() + 12000
        while token == redMessage and GetGameTimer() < deadline do
            DrawRect(0.5, 0.16, 1.0, 0.09, 120, 8, 40, 190)
            SetTextFont(4)
            SetTextScale(0.0, 0.62)
            SetTextColour(255, 255, 255, 255)
            SetTextCentre(true)
            SetTextOutline()
            BeginTextCommandDisplayText('STRING')
            AddTextComponentSubstringPlayerName(text)
            EndTextCommandDisplayText(0.5, 0.14)
            Wait(0)
        end
    end)
end)

local blipsOn = false
local blips = {}

local function clearBlips()
    for _, blip in pairs(blips) do RemoveBlip(blip) end
    blips = {}
end

function Joqer.Admin.PlayerBlips(state)
    if state == nil or state == blipsOn then return blipsOn end
    blipsOn = state
    if not state then
        clearBlips()
        return false
    end
    CreateThread(function()
        while blipsOn do
            local list = Joqer.Admin.IsStaffMode() and Joqer.TriggerCallback('joqer:admin:blips')
            if not list then
                blipsOn = false
                break
            end
            local seen = {}
            for _, player in ipairs(list) do
                seen[player.id] = true
                local blip = blips[player.id]
                if not blip then
                    blip = AddBlipForCoord(player.x, player.y, player.z)
                    SetBlipScale(blip, 0.8)
                    SetBlipCategory(blip, 7)
                    ShowHeadingIndicatorOnBlip(blip, false)
                    blips[player.id] = blip
                end
                SetBlipCoords(blip, player.x, player.y, player.z)
                SetBlipSprite(blip, player.inVehicle and 225 or 1)
                SetBlipColour(blip, 48)
                Joqer.SetBlipName(blip, player.name)
            end
            for id, blip in pairs(blips) do
                if not seen[id] then
                    RemoveBlip(blip)
                    blips[id] = nil
                end
            end
            Wait(1500)
        end
        clearBlips()
    end)
    return true
end

function Joqer.Admin.FillVehicle(vehicle)
    for seat = -1, GetVehicleModelNumberOfSeats(GetEntityModel(vehicle)) - 2 do
        if IsVehicleSeatFree(vehicle, seat) then
            local ped = CreateRandomPedAsDriver and seat == -1 and CreateRandomPedAsDriver(vehicle, true) or 0
            if ped == 0 then
                local model = Joqer.LoadModel(({ 'a_m_y_business_01', 'a_f_y_business_01', 'a_m_y_hipster_01', 'a_f_y_hipster_01' })[math.random(4)])
                if model then ped = CreatePedInsideVehicle(vehicle, 4, model, seat, true, false) end
            end
            if ped ~= 0 then SetPedAsNoLongerNeeded(ped) end
        end
    end
end

AddStateBagChangeHandler('poingsRenforces', ('player:%s'):format(GetPlayerServerId(PlayerId())), function(_, _, enabled)
    SetWeaponDamageModifier(joaat('WEAPON_UNARMED'), enabled and 5.0 or 1.0)
end)

CreateThread(function()
    local hidden = {}
    while true do
        Wait(1000)
        local mine = GetPlayerServerId(PlayerId())
        for _, player in ipairs(GetActivePlayers()) do
            local serverId = GetPlayerServerId(player)
            local only = serverId ~= mine and Player(serverId).state.seulVisible == true
            if only and not hidden[serverId] then
                hidden[serverId] = true
                CreateThread(function()
                    while hidden[serverId] and NetworkIsPlayerActive(player) do
                        local ped = GetPlayerPed(player)
                        SetEntityLocallyInvisible(ped)
                        SetEntityNoCollisionEntity(PlayerPedId(), ped, true)
                        Wait(0)
                    end
                    hidden[serverId] = nil
                end)
            elseif not only then
                hidden[serverId] = nil
            end
        end
    end
end)

Joqer.Admin.PlaceKeys = PLACE_KEYS
