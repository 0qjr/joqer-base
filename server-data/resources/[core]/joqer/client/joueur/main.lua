Joqer.Joueur = Joqer.Joueur or {}

function Joqer.Joueur.Spawn(character)
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do
        Wait(0)
    end
    local appearance = type(character.appearance) == 'table' and character.appearance or {}
    Joqer.Joueur.SetModel(appearance.model or JoqerConfig.Joueur.Models[character.sex] or JoqerConfig.Joueur.Models.m)
    local position = character.position
    local x, y, z, h
    if type(position) == 'table' and position.x then
        x, y, z, h = position.x + 0.0, position.y + 0.0, position.z + 0.0, (position.h or 0.0) + 0.0
    else
        x, y, z, h = JoqerConfig.Spawn.x, JoqerConfig.Spawn.y, JoqerConfig.Spawn.z, JoqerConfig.Spawn.w
    end
    RequestCollisionAtCoord(x, y, z)
    NetworkResurrectLocalPlayer(x, y, z, h, true, false)
    local ped = PlayerPedId()
    Joqer.Joueur.ApplySkin(ped, appearance.skin)
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, h)
    FreezeEntityPosition(ped, true)
    local timeout = GetGameTimer() + 5000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < timeout do
        Wait(0)
    end
    Joqer.FermerChargement()
    FreezeEntityPosition(ped, false)
    SetEntityInvincible(ped, false)
    SetEntityVisible(ped, true, false)
    ClearPedTasksImmediately(ped)
    DoScreenFadeIn(500)
    if character.isDead then
        SetTimeout(JoqerConfig.Joueur.DeathRestoreDelayMs, function()
            SetEntityHealth(PlayerPedId(), 0)
        end)
    end
end

function Joqer.Joueur.GetNeeds()
    local state = LocalPlayer.state
    local character = Joqer.PlayerData.character or {}
    return state.hunger or character.hunger or 100.0, state.thirst or character.thirst or 100.0
end

function Joqer.Joueur.OpenSelection()
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityInvincible(ped, true)
    Joqer.FermerChargement()
    DoScreenFadeIn(500)
    Joqer.Hud.OpenSelection()
end

function Joqer.Joueur.StartCreation()
    if not Joqer.TriggerCallback('joqer:joueur:startCreate') then return Joqer.Notify('Aucun emplacement libre.', 'error') end
    local ped = PlayerPedId()
    SetEntityVisible(ped, true, false)
    SetEntityInvincible(ped, false)
    Joqer.Hud.CloseSelection()
    Joqer.Joueur.OpenCreator()
end

RegisterNetEvent('joqer:core:session', function()
    local result = Joqer.TriggerCallback('joqer:joueur:select')
    if type(result) ~= 'table' then return end
    if result.choose then Joqer.OnNUIReady(Joqer.Joueur.OpenSelection) end
end)

RegisterNetEvent('joqer:joueur:enter', function(character)
    Joqer.Hud.CloseSelection()
    Joqer.Joueur.Spawn(character)
end)

RegisterNetEvent('joqer:joueur:choose', function()
    Joqer.OnNUIReady(Joqer.Joueur.OpenSelection)
end)

RegisterNetEvent('joqer:core:characterUnloaded', function()
    Joqer.CloseMenu()
    Joqer.Inventaire.Close()
    local ped = PlayerPedId()
    if GetVehiclePedIsIn(ped, false) ~= 0 then TaskLeaveAnyVehicle(ped, 0, 16) end
    RemoveAllPedWeapons(ped, true)
    ClearPedTasksImmediately(ped)
    ClearTimecycleModifier()
end)

RegisterNetEvent('joqer:joueur:heal', function()
    SetEntityHealth(PlayerPedId(), 200)
end)

local INJURED_CLIPSET = 'move_m@injured'
local needsEffect = false

local function updateNeedsEffect(hunger, thirst)
    local lowest = math.min(hunger, thirst)
    local threshold = JoqerConfig.Joueur.NeedsEffectBelow
    local ped = PlayerPedId()
    if lowest >= threshold or Joqer.Joueur.IsDead() then
        if needsEffect then
            needsEffect = false
            ClearTimecycleModifier()
            ResetPedMovementClipset(ped, 0.0)
        end
        return
    end
    local ratio = (threshold - lowest) / threshold
    SetTimecycleModifier('damage')
    SetTimecycleModifierStrength(0.05 + 0.65 * ratio * ratio)
    RequestAnimSet(INJURED_CLIPSET)
    if HasAnimSetLoaded(INJURED_CLIPSET) then
        SetPedMovementClipset(ped, INJURED_CLIPSET, 0.5)
    end
    needsEffect = true
end

CreateThread(function()
    local announced = false
    while true do
        Wait(JoqerConfig.Joueur.StarvingTickMs)
        if Joqer.IsLoaded() then
            local hunger, thirst = Joqer.Joueur.GetNeeds()
            local ped = PlayerPedId()
            local alive = not Joqer.Joueur.IsDead() and not IsEntityDead(ped)
            local starving, thirsty = hunger <= 0, thirst <= 0
            updateNeedsEffect(hunger, thirst)
            if not alive or not (starving or thirsty) then
                announced = false
            else
                ShakeGameplayCam('VIBRATE_SHAKE', 1.0)
                if GetEntityHealth(ped) > JoqerConfig.Joueur.StarvingMinHealth then
                    ApplyDamageToPed(ped, JoqerConfig.Joueur.StarvingDamage, false)
                else
                    if not announced then
                        announced = true
                        Joqer.Me(thirsty and 'La personne meurt de soif' or 'La personne meurt de faim')
                    end
                    SetEntityHealth(ped, 0)
                end
            end
        end
    end
end)
