Joqer.Banque = Joqer.Banque or {}
Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Banque
local OWNER = 'banque'
local BANK_VISIBILITY = 'a141c3d78399ea1fc0f9fbc2dab7f9dc664c909d5588428bd177692a2013ef01'
local BANK_ACCOUNTS = '7eea59891d82f0c833264c27f3a64f7d01e0619948513c307682d15dbcd1cf65'
local BANK_POCKET_MONEY = 'b63a5f33e45da11c75ada3c2052a5e131bfe28b79eb43a8bec359cd9812ae4d9'
local BANK_ACCOUNT_UPDATE = 'ce6b911eb5f7cde478159f6e01dad9b205f3a5795862177f6bb5f785d7b966b7'
local BANK_FETCH_HISTORY = 'b41113062847b85b9498968efcc66f811e715608ea3515710d5e94ccd70256c8'
local BANK_FETCH_DAY_HISTORY = '557dbf7d0ac9df8176b3cdcf7a175dcc2d593eb29b7e259b884620f6045b9be5'
local BANK_FETCH_STATS = '1491792b360a04d95ddeb1a0e6ce235ae624011114a377879836809539cbfb23'
local BANK_ACCOUNT_SELECTED = '35f39a679361809a18a37253e9f0d39acec89143922ece028de37bc5880faad6'
local BANK_CLOSE = '2f7c6dc7820ef9d0b74898d163607fce8b6ab9accc5e4b5086629d1713cfbb60'
local BANK_VALIDATE_PIN = '21e1871adb1a3c66632c09fa479192a958d11ea90c6cad999be13046159370f0'
local BANK_TRANSFER = 'dffd65f6b4420f3b4366034d19e98a52033a213b70b1a014de91af7c846d103a'
local BANK_DEPOSIT = '6645a4207fed4bc60ad3090bef984c8d9df5728b05d1c198c4a0dc89712da2d9'
local BANK_WITHDRAW = '49c903c851a2c8aac0937226e57e76cd9e64cd377709b6961725365de9a1d203'
local BANK_FAST_ACTION = '95e231216e509a22533a8a95793a036fea61254331286c1d4caa73092e6d5558'
local BANK_CHANGE_IBAN = 'a6eb941d388f835306cc6593a0c406596a12ea87c9cd782e849a2bdac3e23209'
local BANK_CHANGE_PIN = '79bcec26c171456b24a61b3b5e3956ddab3043480427730247094d3e0e00d9a8'
local INVALID_AMOUNT = '~r~Montant invalide'

local opened = false
local selectedAccount = nil

local function pocketMoney()
    Joqer.SendNUI(BANK_POCKET_MONEY, Joqer.PlayerData.money.cash or 0)
end

local function close()
    Joqer.SendNUI(BANK_VISIBILITY, { visibility = false })
    Joqer.SetFocus(OWNER, false)
    opened = false
end

local function forceVisible(visible)
    Joqer.SendNUI(BANK_VISIBILITY, { visibility = visible, force = true })
end

local function amountOf(value)
    value = tonumber(value)
    if not value or value <= 0 then return nil end
    return math.floor(value)
end

local function askAmount(data, event)
    forceVisible(false)
    local value = amountOf(data.value or Joqer.Input('Montant'))
    forceVisible(true)
    if not value then return Joqer.Notify(INVALID_AMOUNT) end
    TriggerServerEvent(event, data.accountId, value)
end

RegisterNetEvent('joqer:banque:open', function(accounts)
    opened = true
    Joqer.SetFocus(OWNER, true, true)
    Joqer.SendNUI(BANK_VISIBILITY, { visibility = true })
    Joqer.SendNUI(BANK_ACCOUNTS, accounts)
    pocketMoney()
end)

RegisterNetEvent('joqer:banque:close', close)

RegisterNetEvent('joqer:banque:updateAccount', function(accountId, data)
    Joqer.SendNUI(BANK_ACCOUNT_UPDATE, { accountId = accountId, data = data })
end)

AddEventHandler('joqer:core:money', function()
    if opened then pocketMoney() end
end)

Joqer.RegisterNUI(BANK_CLOSE, close)

Joqer.RegisterNUI(BANK_VALIDATE_PIN, function(data)
    local result = Joqer.TriggerCallback('joqer:banque:checkPin', data.accountId, tostring(data.code or '')) or { ok = false }
    if result.locked then
        Joqer.Notify(('~r~Carte bloquee apres trop de codes faux. Reessayez dans %d min.'):format(math.ceil(result.locked / 60)))
    end
    return result.ok == true
end)

Joqer.RegisterNUI(BANK_FETCH_HISTORY, function(data)
    return Joqer.TriggerCallback('joqer:banque:history', data.accountId, data.page) or {}
end)

Joqer.RegisterNUI(BANK_FETCH_DAY_HISTORY, function(data)
    return Joqer.TriggerCallback('joqer:banque:dayHistory', data.accountId, data.day, data.month, data.year) or {}
end)

Joqer.RegisterNUI(BANK_FETCH_STATS, function(data)
    return Joqer.TriggerCallback('joqer:banque:weekHistory', data.accountId, data.page) or {}
end)

Joqer.RegisterNUI(BANK_CHANGE_IBAN, function(data)
    TriggerServerEvent('joqer:banque:setIban', data.accountId, data.iban)
end)

Joqer.RegisterNUI(BANK_CHANGE_PIN, function(data)
    TriggerServerEvent('joqer:banque:changePin', data.accountId, data.pin)
end)

Joqer.RegisterNUI(BANK_DEPOSIT, function(data)
    askAmount(data, 'joqer:banque:deposit')
end)

Joqer.RegisterNUI(BANK_WITHDRAW, function(data)
    askAmount(data, 'joqer:banque:withdraw')
end)

Joqer.RegisterNUI(BANK_TRANSFER, function(data)
    local fromForm = data.iban ~= nil and data.value ~= nil
    if not fromForm then forceVisible(false) end
    local function reshow()
        if not fromForm then forceVisible(true) end
    end
    local iban = data.iban or Joqer.Input('IBAN Cible')
    if not iban or iban == '' then
        Joqer.Notify('~r~IBAN invalide (#bea2a35e)')
        return reshow()
    end
    local value = amountOf(data.value or Joqer.Input('Montant'))
    if not value then
        Joqer.Notify(INVALID_AMOUNT)
        return reshow()
    end
    local reference
    if fromForm then
        reference = data.reason ~= '' and data.reason or nil
    else
        reference = Joqer.Input('Libellé (optionnel)')
    end
    TriggerServerEvent('joqer:banque:transfer', data.accountId, iban, value, reference)
    reshow()
end)

Joqer.RegisterNUI(BANK_FAST_ACTION, function(data)
    local value = tonumber(data.value) or 0
    if value < 0 then
        TriggerServerEvent('joqer:banque:withdraw', data.accountId, math.abs(value))
    elseif value > 0 then
        TriggerServerEvent('joqer:banque:deposit', data.accountId, value)
    end
end)

Joqer.RegisterNUI(BANK_ACCOUNT_SELECTED, function(data)
    if data.accountId then
        TriggerServerEvent('joqer:banque:selectAccount', data.accountId)
    elseif selectedAccount then
        TriggerServerEvent('joqer:banque:unselectAccount')
    end
    selectedAccount = data.accountId
end)

local function isAtm(model)
    if model > 0x7FFFFFFF then model = model - 0x100000000 end
    return Config.AtmModels[model] == true
end

local function goToAtm(entity)
    local ped = PlayerPedId()
    local target = GetOffsetFromEntityInWorldCoords(entity, 0.0, -1.0, 0.0)
    if #(GetEntityCoords(ped) - target) <= 1.0 then return end
    TaskGoStraightToCoord(ped, target.x, target.y, target.z, 1.0, 10000, GetEntityHeading(entity), 0.1)
    local deadline = GetGameTimer() + 10000
    while #(GetEntityCoords(ped) - target) > 1.0 and GetGameTimer() < deadline do Wait(100) end
end

function Joqer.Banque.AtmItems(ctx, list)
    local entity = ctx.entity
    if not entity or entity == 0 or not IsEntityAnObject(entity) or not isAtm(ctx.model or GetEntityModel(entity)) then return end
    if IsPedFatallyInjured(PlayerPedId()) then return end
    if #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(entity)) > Config.AtmContextDistance then return end
    list[#list + 1] = { type = 'button', text = 'Intéragir avec le distributeur', icon = 'atm', onClick = function()
        if GlobalState.Blackout then return Joqer.Notify('~r~Les ATM sont hors service (blackout)') end
        if GetVehiclePedIsIn(PlayerPedId(), false) ~= 0 then return Joqer.Notify('~r~Impossible dans un véhicule') end
        CreateThread(function()
            goToAtm(entity)
            TriggerServerEvent('joqer:banque:openAtm', nil, GetEntityCoords(entity))
        end)
    end }
end

local function selfAccountsMenu(accounts, canCreate, actionId)
    table.sort(accounts, function(a, b) return a.accountId < b.accountId end)
    local items = {}
    if #accounts > 0 then items[#items + 1] = { type = 'subtitle', name = 'Vos comptes' } end
    for _, account in ipairs(accounts) do
        local actions = { account.lockedReason == 'Inutilisé' and 'unlock' or 'take' }
        if not account.lockedReason then
            actions[#actions + 1] = 'change_code'
            actions[#actions + 1] = 'oppose'
        end
        local labels = { unlock = 'Déverrouiller', take = 'Prendre carte', change_code = 'Changer le code', oppose = 'Faire opposition' }
        local options = {}
        for index, action in ipairs(actions) do options[index] = labels[action] end
        items[#items + 1] = { type = 'list', name = ('Compte %s N°%d'):format(account.groupId and 'entreprise' or 'personnel', account.accountId), options = options, index = 1, onSelect = function(item)
            local action = actions[item.index or 1]
            local accountId = account.accountId
            if action == 'unlock' then
                TriggerServerEvent('joqer:banque:unlockAccount', accountId)
            elseif action == 'take' then
                TriggerServerEvent('joqer:banque:requestCard', accountId)
            elseif action == 'change_code' then
                CreateThread(function()
                    local code = Joqer.Input('Code')
                    if not code or #code ~= 4 then return end
                    TriggerServerEvent('joqer:banque:changePin', accountId, code)
                end)
            elseif action == 'oppose' then
                CreateThread(function()
                    if Joqer.Prompt({ title = 'Opposition', description = ('Bloquer toutes les cartes du compte n%d et en recevoir une nouvelle ?'):format(accountId) }) ~= 2 then
                        return Joqer.Notify('~o~Action annulée')
                    end
                    TriggerServerEvent('joqer:banque:opposeCards', accountId)
                end)
            end
        end }
    end
    items[#items + 1] = { type = 'subtitle', name = 'Actions' }
    if canCreate then
        items[#items + 1] = { type = 'button', name = 'Créer un compte bancaire', description = 'Créer un nouveau compte bancaire', onSelect = function()
            TriggerServerEvent('joqer:banque:createAccount', actionId)
        end }
    end
    Joqer.OpenMenu({ title = 'Banque', subtitle = 'Comptes bancaires', items = items })
end

RegisterNetEvent('joqer:banque:selfAccounts', function(data)
    selfAccountsMenu(data.accounts or {}, data.canCreate == true, data.actionId)
end)
