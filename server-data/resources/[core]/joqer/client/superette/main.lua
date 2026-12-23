local Config = JoqerConfig.Superette
local OWNER = 'superette'
local MONEY_TYPE = '$'
local SHOP_OPEN = '3765aea304380fff27c66b29e6ebc9da49c1b2384ed6e84ed00abb366a25e56e'
local SHOP_CLOSE = '8b4cf63654c0ee4c2244dde2f84cec3857c955ba08deb85e4177279e64efdc70'
local SHOP_UPDATE = '17486c2602a40421ae1402cb00f9a60d2364a8d1d58aae6a31e4233dbea6abfe'
local SHOP_PAY = '8dd289201ede59f9769b57d1fc2f30779c514e201bda0c22a0b024f0a5d0b190'

local opened = false

local function release()
    opened = false
    Joqer.SetFocus(OWNER, false)
    TriggerServerEvent('joqer:superette:closed')
end

RegisterNetEvent('joqer:superette:open', function(name, items, money)
    opened = true
    Joqer.SetFocus(OWNER, true, true)
    Joqer.SendNUI(SHOP_OPEN, { shopName = name, shopItems = items, playerMoney = money })
end)

RegisterNetEvent('joqer:superette:close', function()
    if not opened then return end
    Joqer.SendNUI(SHOP_CLOSE, {})
    release()
end)

Joqer.RegisterNUI(SHOP_CLOSE, function()
    if opened then release() end
end)

Joqer.RegisterNUI(SHOP_PAY, function(data)
    local basket = {}
    for _, row in pairs(type(data) == 'table' and type(data.basketItems) == 'table' and data.basketItems or {}) do
        basket[#basket + 1] = { tradeId = row.tradeId, count = row.count, item = row.item }
    end
    return Joqer.TriggerCallback('joqer:superette:buy', basket, data.payWithCard == true) or {}
end)

AddEventHandler('joqer:core:money', function(money)
    if opened then Joqer.SendNUI(SHOP_UPDATE, { playerMoney = { [MONEY_TYPE] = money.cash or 0 } }) end
end)

CreateThread(function()
    for _, keeper in ipairs(Config.Keepers) do
        local blip = AddBlipForCoord(keeper.x, keeper.y, keeper.z)
        SetBlipSprite(blip, Config.Blip.Sprite)
        SetBlipColour(blip, Config.Blip.Color)
        SetBlipScale(blip, Config.Blip.Scale)
        SetBlipDisplay(blip, Config.Blip.Display)
        Joqer.SetBlipName(blip, Config.Name)
    end
    while true do
        local sleep = 500
        if Joqer.IsLoaded() and not opened then
            local position = GetEntityCoords(PlayerPedId())
            for index, counter in ipairs(Config.Counters) do
                local distance = #(position - counter)
                if distance < Config.MarkerDistance then
                    sleep = 0
                    DrawMarker(23, counter.x, counter.y, counter.z + 0.02, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.5, 0.5, 0.5, 255, 255, 255, 100, false, false, 2, false, nil, nil, false)
                    if distance <= Config.Radius and Joqer.Elements.Prompting() ~= 'braquage' then
                        Joqer.Hud.ShowHelp(('Appuyez sur ~%d~ pour %s'):format(Config.InteractControl, Config.Prompt))
                        if IsControlJustPressed(0, Config.InteractControl) and not Joqer.HasFocus() and not Joqer.Joueur.IsDead() then
                            TriggerServerEvent('joqer:superette:open', index)
                        end
                    end
                end
            end
        end
        Wait(sleep)
    end
end)
