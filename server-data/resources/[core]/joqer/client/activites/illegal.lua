Joqer.Activites = {}

local Rue = JoqerConfig.Activites.Rue
local TITLE = JoqerConfig.ServerName
local MISSION = 7

local robbing = false

function Joqer.Activites.IsRobbing()
    return robbing
end

RegisterNetEvent('joqer:braquage:start', function(id, name, seconds)
    if robbing then return end
    robbing = true
    local finish = GetGameTimer() + seconds * 1000
    PlaySoundFrontend(-1, 'Event_Start_Text', 'GTAO_FM_Events_Soundset', true)
    CreateThread(function()
        while robbing do
            local left = math.max(0, math.ceil((finish - GetGameTimer()) / 1000))
            Joqer.Hud.ShowHelp(('~r~%s~s~ : encore %d s, ne vous éloignez pas'):format(name, left))
            Wait(100)
        end
    end)
end)

RegisterNetEvent('joqer:braquage:stop', function() robbing = false end)

function Joqer.Activites.SellableItems()
    local list = {}
    for name in pairs(Rue.Prix) do
        local count = Joqer.Inventaire.Count(name)
        if count > 0 then list[#list + 1] = { name = name, label = ('%s (%d)'):format(JoqerConfig.Items[name].label, count) } end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function Joqer.Activites.CanSellTo(ped)
    return not IsPedAPlayer(ped) and IsPedHuman(ped) and not IsPedDeadOrDying(ped, true) and not IsPedInAnyVehicle(ped, false) and NetworkGetEntityIsNetworked(ped)
        and GetEntityPopulationType(ped) ~= MISSION and #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(ped)) <= 4.0
end

function Joqer.Activites.SellTo(ped, item)
    if not DoesEntityExist(ped) or not Joqer.Activites.CanSellTo(ped) then return Joqer.Notify('~r~Trop loin...') end
    TriggerServerEvent('joqer:rue:sell', PedToNet(ped), item)
end

RegisterNetEvent('joqer:rue:reaction', function(netId, accepted)
    local ped = Joqer.EntityFromNet(netId)
    if not ped or not Joqer.TakeControl(ped) then return end
    local me = PlayerPedId()
    ClearPedTasks(ped)
    if not accepted then
        PlayPedAmbientSpeechNative(ped, 'GENERIC_NO', 'SPEECH_PARAMS_FORCE')
        TaskSmartFleePed(ped, me, 40.0, 15000, false, false)
        return
    end
    TaskTurnPedToFaceEntity(ped, me, 1500)
    PlayPedAmbientSpeechNative(ped, 'GENERIC_HI', 'SPEECH_PARAMS_FORCE')
    Wait(1200)
    if Joqer.LoadAnim('mp_common') then TaskPlayAnim(ped, 'mp_common', 'givetake1_b', 8.0, -8.0, Rue.DureeMs, 49, 0.0, false, false, false) end
    Wait(Rue.DureeMs)
    if DoesEntityExist(ped) and Joqer.TakeControl(ped) then
        ClearPedTasks(ped)
        TaskWanderStandard(ped, 10.0, 10)
    end
end)

RegisterNetEvent('joqer:marche:open', function(id, name, articles, money, dirty)
    local menu = { title = TITLE, items = {} }
    local function subtitle() menu.subtitle = ('%s · %d $ %s'):format(name, money, dirty and 'sales' or 'sur vous') end
    subtitle()
    for index, article in ipairs(articles) do
        menu.items[index] = {
            type = 'button', name = article.label, rightLabel = article.price .. ' $', description = article.single and 'Numéro de série limé pour les armes' or 'Le nombre est demandé ensuite',
            onSelect = function()
                CreateThread(function()
                    local count = 1
                    if not article.single then
                        count = tonumber(Joqer.Input(article.label, 'Combien ?', '1'))
                        if not count then return end
                    end
                    local left = Joqer.TriggerCallback('joqer:marche:buy', id, article.item, math.floor(count))
                    if not left then return end
                    money = left
                    subtitle()
                    Joqer.RefreshMenu()
                end)
            end
        }
    end
    if #articles == 0 then menu.items[1] = { type = 'button', name = 'Rien à vendre aujourd\'hui', locked = true } end
    Joqer.OpenMenu(menu)
end)

Joqer.RegisterClientCallback('joqer:peche:water', function()
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) or IsPedSwimming(ped) then return false end
    for distance = 3.0, 12.0, 3.0 do
        local from, to = GetOffsetFromEntityInWorldCoords(ped, 0.0, distance, 1.0), GetOffsetFromEntityInWorldCoords(ped, 0.0, distance, -12.0)
        local hit = TestProbeAgainstWater(from.x, from.y, from.z, to.x, to.y, to.z)
        if hit == true or hit == 1 then return true end
    end
    return false
end)
