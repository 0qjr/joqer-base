local Config = JoqerConfig.Superette
local MONEY_TYPE = '$'

local Opened = {}

local Lines = {}

local Catalogue = {}

for index, line in ipairs(Config.Items) do
    local def = JoqerConfig.Items[line.item]
    if def then
        Lines[index] = line
        Catalogue[#Catalogue + 1] = {
            tradeId = index,
            item = line.item,
            itemName = def.label,
            img = def.image,
            category = line.category,
            tradeType = 'buy',
            itemPrice = line.price,
            itemAmount = 1,
            moneyType = MONEY_TYPE,
            canSelectBankAccount = Config.CardPayment,
            disableCash = false
        }
    else
        Joqer.Log('superette', "objet '%s' absent du catalogue, ligne ignorée", line.item)
    end
end

local function atCounter(src, index)
    local counter = Config.Counters[index]
    local ped = GetPlayerPed(src)
    if not counter or not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - counter) <= Config.MaxDistance
end

local function cardAccountOf(src, charId)
    local cards = { [JoqerConfig.Banque.CardItem] = true, [JoqerConfig.Banque.PublicCardItem] = true, [JoqerConfig.Banque.BusinessCardItem] = true }
    for _, entry in ipairs(Joqer.Inventaire.Get(src) or {}) do
        local id = cards[entry.name] and type(entry.vars) == 'table' and tonumber(entry.vars.accountId)
        local account = id and Joqer.Banque.Get(id)
        if account and tonumber(account.character_id) == charId then return account end
    end
    return nil
end

local function refund(src, account, amount)
    if amount <= 0 then return end
    if account then
        local balance = Joqer.Banque.Credit(account.id, amount)
        if balance then Joqer.Banque.AddTransaction(account.id, 'deposit', amount, balance, nil, 'remboursement achat') end
    else
        Joqer.AddMoney(src, 'cash', amount)
    end
end

local function close(src)
    Opened[src] = nil
    TriggerClientEvent('joqer:superette:close', src)
end

RegisterNetEvent('joqer:superette:open', function(index)
    local src = source
    local character = Joqer.GetCharacter(src)
    index = tonumber(index)
    if not character or not index or character.isDead or not atCounter(src, index) then return end
    if #Catalogue == 0 then
        Joqer.Notify(src, 'Cette boutique n\'a rien à proposer')
        return
    end
    Opened[src] = index
    TriggerClientEvent('joqer:superette:open', src, Config.Name, Catalogue, { [MONEY_TYPE] = Joqer.GetMoney(src, 'cash') })
end)

RegisterNetEvent('joqer:superette:closed', function()
    Opened[source] = nil
end)

AddEventHandler('playerDropped', function()
    Opened[source] = nil
end)

CreateThread(function()
    while true do
        Wait(1000)
        for src, index in pairs(Opened) do
            local character = Joqer.GetCharacter(src)
            if not character or character.isDead or not atCounter(src, index) then close(src) end
        end
    end
end)

Joqer.RegisterCallback('joqer:superette:buy', function(src, basket, payWithCard)
    local character = Joqer.GetCharacter(src)
    if not character or not Opened[src] or type(basket) ~= 'table' then return {} end

    local total, wanted, done = 0, {}, {}
    for _, row in pairs(basket) do
        local line = type(row) == 'table' and Lines[tonumber(row.tradeId) or 0] or nil
        local count = line and math.floor(tonumber(row.count) or 0) or 0
        if not line or count ~= count or count < 1 or count > Config.MaxCount or (row.item and row.item ~= line.item) then
            Joqer.Log('superette', '%s : panier refusé, ligne %s invalide', src, tostring(type(row) == 'table' and row.tradeId or '?'))
            return {}
        end
        if payWithCard and not Config.CardPayment then
            Joqer.Notify(src, 'Un article du panier ne se paie pas par carte')
            return {}
        end
        total = total + line.price * count
        wanted[#wanted + 1] = { item = line.item, count = count, price = line.price * count }
        done[#done + 1] = tonumber(row.tradeId)
    end
    if total <= 0 then return {} end

    local account
    if payWithCard then
        account = Joqer.Banque and cardAccountOf(src, character.id)
        if not account then
            Joqer.Notify(src, 'Il faut une carte bancaire')
            return {}
        end
        if Joqer.Banque.LockReason(account) then
            Joqer.Notify(src, 'Ce compte est verrouillé')
            return {}
        end
        local balance = Joqer.Banque.Debit(account.id, total)
        if not balance then
            Joqer.Notify(src, ('Solde insuffisant, il faut %d $'):format(total))
            return {}
        end
        Joqer.Banque.AddTransaction(account.id, 'withdraw', total, balance, nil, 'achat magasin')
    elseif not Joqer.RemoveMoney(src, 'cash', total) then
        Joqer.Notify(src, ('Pas assez de liquide, il faut %d $'):format(total))
        return {}
    end

    for _, line in ipairs(wanted) do
        if not Joqer.Inventaire.AddItem(src, line.item, line.count) then
            refund(src, account, line.price)
            Joqer.Log('superette', '%s : %s x%d payé mais non remis, inventaire plein ?', src, line.item, line.count)
            Joqer.Notify(src, ('Impossible de recevoir %s, inventaire plein : remboursé'):format(JoqerConfig.Items[line.item].label))
        end
    end

    Joqer.Log('superette', '%s : %d achat(s) pour %d $ (carte=%s)', src, #wanted, total, tostring(payWithCard == true))
    Joqer.Notify(src, ('Achat réglé : %d $%s'):format(total, account and (' (compte %s)'):format(tostring(account.iban)) or ''))
    return done
end)
