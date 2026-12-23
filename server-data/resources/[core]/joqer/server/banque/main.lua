Joqer.Banque = Joqer.Banque or {}

local Config = JoqerConfig.Banque
local UNUSED_REASON = 'Inutilisé'
local REFERENCE_MAX = 64
local WITHDRAW_STORE = 'bank-withdrawals'
local SERIAL_STORE = 'bank-card-serials'
local DAY_SECONDS = 86400

local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS `joqer_accounts` (
        `id` INT NOT NULL AUTO_INCREMENT,
        `character_id` INT NOT NULL DEFAULT 0,
        `iban` VARCHAR(24) NOT NULL,
        `pin` VARCHAR(12) NULL DEFAULT NULL,
        `balance` BIGINT NOT NULL DEFAULT 0,
        `is_default` TINYINT NOT NULL DEFAULT 0,
        `label` VARCHAR(48) NULL DEFAULT NULL,
        `holder_firstname` VARCHAR(32) NULL DEFAULT NULL,
        `holder_lastname` VARCHAR(32) NULL DEFAULT NULL,
        `locked_at` TIMESTAMP NULL DEFAULT NULL,
        `locked_reason` VARCHAR(64) NULL DEFAULT NULL,
        `overdraft` BIGINT NOT NULL DEFAULT 0,
        `money_type` VARCHAR(16) NULL DEFAULT NULL,
        `account_type` VARCHAR(24) NULL DEFAULT NULL,
        `bank_type` INT NULL DEFAULT NULL,
        `group_id` INT NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        UNIQUE KEY `iban` (`iban`),
        KEY `character_id` (`character_id`),
        KEY `group_id` (`group_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_transactions` (
        `id` INT NOT NULL AUTO_INCREMENT,
        `account_id` INT NOT NULL,
        `type` VARCHAR(16) NOT NULL,
        `amount` BIGINT NOT NULL,
        `balance_after` BIGINT NOT NULL,
        `counterparty` VARCHAR(48) NULL DEFAULT NULL,
        `reference` VARCHAR(64) NULL DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `account_id` (`account_id`),
        KEY `created_at` (`created_at`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS `joqer_bank_stores` (
        `name` VARCHAR(64) NOT NULL,
        `data` LONGTEXT NULL DEFAULT NULL,
        PRIMARY KEY (`name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]
}

local TX_TYPE = { deposit = 'deposit', withdraw = 'withdraw', transfer_out = 'transfer', transfer_in = 'transfer' }
local TX_DEBIT = { withdraw = true, transfer_out = true, bill_out = true }
local TX_CREDIT = { deposit = true, transfer_in = true, bill_in = true }
local TX_LABEL = { deposit = 'Depot', withdraw = 'Retrait', transfer_out = 'Virement emis', transfer_in = 'Virement reçu' }

local ready = false
local Sessions = {}
local CreatingDefault = {}
local OpeningGroup = {}
local PinFailures = {}
local Withdrawals
local CardSerials

local function session(src)
    Sessions[src] = Sessions[src] or { unlocked = {}, cardAccess = {} }
    return Sessions[src]
end

local function charIdOf(src)
    local character = Joqer.GetCharacter(src)
    return character and character.id
end

local function isStaff(src)
    return Joqer.HasGroup(src, 'admin')
end

local function toAmount(value)
    value = math.tointeger(math.floor(tonumber(value) or 0))
    if not value or value < 1 then return nil end
    return value
end

local function makeIban(id)
    return ('Joqer%05d'):format(id)
end

local function loadStore(name)
    local data = MySQL.scalar.await('SELECT `data` FROM `joqer_bank_stores` WHERE `name` = ?', { name })
    local ok, decoded = pcall(json.decode, data or '{}')
    return ok and type(decoded) == 'table' and decoded or {}
end

local function saveStore(name, data)
    MySQL.query('INSERT INTO `joqer_bank_stores` (`name`, `data`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `data` = VALUES(`data`)', { name, json.encode(data) })
end

function Joqer.Banque.Get(accountId)
    accountId = tonumber(accountId)
    if not accountId then return nil end
    return MySQL.single.await('SELECT * FROM `joqer_accounts` WHERE `id` = ?', { accountId })
end

function Joqer.Banque.GetByIban(iban)
    return MySQL.single.await('SELECT * FROM `joqer_accounts` WHERE `iban` = ?', { iban })
end

function Joqer.Banque.ListOf(charId)
    return MySQL.query.await('SELECT * FROM `joqer_accounts` WHERE `character_id` = ? ORDER BY `is_default` DESC, `id`', { charId }) or {}
end

function Joqer.Banque.GroupAccounts(groupId)
    groupId = tonumber(groupId)
    if not groupId then return {} end
    return MySQL.query.await('SELECT * FROM `joqer_accounts` WHERE `group_id` = ? ORDER BY `id`', { groupId }) or {}
end

function Joqer.Banque.Create(charId, opts)
    opts = opts or {}
    charId = tonumber(charId) or (opts.groupId and 0) or nil
    if not charId then return nil end
    local id = MySQL.insert.await('INSERT INTO `joqer_accounts` (`character_id`, `iban`, `balance`, `is_default`, `account_type`, `bank_type`, `group_id`) VALUES (?, ?, ?, ?, ?, ?, ?)', {
        charId, ('TMP%d_%d_%d'):format(charId, os.time(), math.random(1000, 9999)), opts.balance or 0, opts.default and 1 or 0, opts.accountType, opts.bankType, opts.groupId
    })
    if not id then return nil end
    MySQL.update.await('UPDATE `joqer_accounts` SET `iban` = ? WHERE `id` = ?', { makeIban(id), id })
    return Joqer.Banque.Get(id)
end

function Joqer.Banque.Default(charId, initial)
    while CreatingDefault[charId] do Wait(0) end
    CreatingDefault[charId] = true
    local row = MySQL.single.await('SELECT * FROM `joqer_accounts` WHERE `character_id` = ? AND `is_default` = 1 ORDER BY `id` LIMIT 1', { charId })
    if not row then
        row = Joqer.Banque.Create(charId, { default = true, balance = math.max(0, math.floor(tonumber(initial) or 0)) })
    end
    CreatingDefault[charId] = nil
    return row
end

function Joqer.Banque.EnsureGroup(groupId)
    while OpeningGroup[groupId] do Wait(50) end
    local accounts = Joqer.Banque.GroupAccounts(groupId)
    if #accounts > 0 then return accounts end
    OpeningGroup[groupId] = true
    local account = Joqer.Banque.Create(nil, { groupId = groupId, accountType = 'checking' })
    OpeningGroup[groupId] = nil
    return account and { account } or accounts
end

local function balanceOf(accountId)
    return tonumber(MySQL.scalar.await('SELECT `balance` FROM `joqer_accounts` WHERE `id` = ?', { accountId })) or 0
end

local function syncMirror(account, balance)
    if tonumber(account.is_default) ~= 1 then return end
    local player = Joqer.GetPlayerByCharId(tonumber(account.character_id))
    local character = player and player.character
    if not character then return end
    character.bank = balance
    local money = { cash = character.cash, bank = balance }
    TriggerEvent('joqer:core:money', player.source, money)
    TriggerClientEvent('joqer:core:money', player.source, money)
end

function Joqer.Banque.Credit(accountId, amount)
    if (MySQL.update.await('UPDATE `joqer_accounts` SET `balance` = `balance` + ? WHERE `id` = ?', { amount, accountId }) or 0) <= 0 then return nil end
    local account = Joqer.Banque.Get(accountId)
    local balance = account and tonumber(account.balance) or balanceOf(accountId)
    if account then syncMirror(account, balance) end
    return balance
end

function Joqer.Banque.Debit(accountId, amount)
    if (MySQL.update.await('UPDATE `joqer_accounts` SET `balance` = `balance` - ? WHERE `id` = ? AND `balance` + `overdraft` >= ?', { amount, accountId, amount }) or 0) <= 0 then return nil end
    local account = Joqer.Banque.Get(accountId)
    local balance = account and tonumber(account.balance) or balanceOf(accountId)
    if account then syncMirror(account, balance) end
    return balance
end

function Joqer.Banque.Synced(accountId, balance)
    local account = Joqer.Banque.Get(accountId)
    if account then syncMirror(account, balance) end
end

function Joqer.Banque.AddTransaction(accountId, kind, amount, balanceAfter, counterparty, reference)
    MySQL.insert('INSERT INTO `joqer_transactions` (`account_id`, `type`, `amount`, `balance_after`, `counterparty`, `reference`) VALUES (?, ?, ?, ?, ?, ?)', {
        accountId, kind, amount, balanceAfter, counterparty and tostring(counterparty):sub(1, 48), reference and tostring(reference):sub(1, REFERENCE_MAX)
    })
end

function Joqer.Banque.SetFields(accountId, fields)
    local allowed = { holder_firstname = true, holder_lastname = true, locked_at = true, locked_reason = true, overdraft = true, money_type = true, account_type = true, group_id = true, iban = true, pin = true, character_id = true, is_default = true, balance = true }
    local sets, params = {}, {}
    for column, value in pairs(fields) do
        if allowed[column] then
            if value == false then
                sets[#sets + 1] = ('`%s` = NULL'):format(column)
            elseif column == 'locked_at' then
                sets[#sets + 1] = '`locked_at` = FROM_UNIXTIME(?)'
                params[#params + 1] = value
            else
                sets[#sets + 1] = ('`%s` = ?'):format(column)
                params[#params + 1] = value
            end
        end
    end
    if #sets == 0 then return false end
    params[#params + 1] = accountId
    return (MySQL.update.await('UPDATE `joqer_accounts` SET ' .. table.concat(sets, ', ') .. ' WHERE `id` = ?', params) or 0) > 0
end

function Joqer.Banque.LockReason(account)
    if not account or not account.locked_at then return nil end
    return account.locked_reason or 'Verrouille'
end

function Joqer.Banque.MayUse(charId, account)
    if not charId or not account then return false end
    if tonumber(account.character_id) == charId then return true end
    local groupId = tonumber(account.group_id)
    return groupId ~= nil and Joqer.Jobs.HasPermission(groupId, charId, 'bank.access')
end

function Joqer.Banque.GroupAccountsOf(charId)
    local out = {}
    for groupId, g in pairs(Joqer.Groupes.All()) do
        if g.members[charId] then
            for _, account in ipairs(Joqer.Banque.EnsureGroup(groupId)) do
                if Joqer.Banque.MayUse(charId, account) then out[#out + 1] = account end
            end
        end
    end
    return out
end

local function mainAccount(character)
    local state = type(character.meta.banque) == 'table' and character.meta.banque or {}
    local account = Joqer.Banque.Default(character.id, not state.migrated and character.bank or 0)
    if account and not state.migrated then
        state.migrated = true
        character.meta.banque = state
    end
    return account
end

function Joqer.Banque.PayCharacter(charId, amount, counterparty, reference)
    local player = Joqer.GetPlayerByCharId(charId)
    local account = player and player.character and mainAccount(player.character) or Joqer.Banque.Default(charId)
    if not account then return nil end
    local balance = Joqer.Banque.Credit(account.id, amount)
    if balance then Joqer.Banque.AddTransaction(account.id, 'deposit', amount, balance, counterparty, reference) end
    return balance
end

function Joqer.Banque.BillDestination(b)
    if b.from_group_id and Joqer.Groupes.Get(b.from_group_id) then
        return Joqer.Banque.EnsureGroup(b.from_group_id)[1]
    end
    if b.from_character_id then return Joqer.Banque.Default(b.from_character_id) end
    return nil
end

function Joqer.Banque.PayBill(charId, b)
    local account = Joqer.Banque.Default(charId)
    local balance = account and Joqer.Banque.Debit(account.id, b.amount)
    if not balance then return nil end
    local destination = Joqer.Banque.BillDestination(b)
    Joqer.Banque.AddTransaction(account.id, 'bill_out', b.amount, balance, destination and destination.iban, 'facture #' .. b.id)
    return account.iban
end

function Joqer.Banque.SetMainBalance(src, character, amount)
    if not ready then return false end
    if amount == character.bank then return true end
    local account = mainAccount(character)
    if not account then return false end
    local delta = amount - (tonumber(character.bank) or 0)
    local balance
    if delta > 0 then
        balance = Joqer.Banque.Credit(account.id, delta)
    else
        balance = Joqer.Banque.Debit(account.id, -delta)
    end
    if not balance then return false end
    Joqer.Banque.AddTransaction(account.id, delta > 0 and 'deposit' or 'withdraw', math.abs(delta), balance)
    return true
end

local function groupName(groupId)
    local g = groupId and Joqer.Groupes.Get(groupId)
    return g and g.name or nil
end

local function txDate(value)
    local epoch = tonumber(value)
    if not epoch then return nil end
    if epoch < 1e11 then epoch = epoch * 1000 end
    return math.floor(epoch)
end

local function buildTransaction(row, accountId)
    local kind = row.type or 'deposit'
    local tx = {
        historyId = row.id,
        type = TX_TYPE[kind] or kind,
        value = math.abs(tonumber(row.amount) or 0),
        reason = row.reference or TX_LABEL[kind] or 'Operation',
        date = txDate(row.created_at)
    }
    if TX_DEBIT[kind] then
        tx.accountIdFrom, tx.accountIdTo = accountId, row.counterparty
    else
        tx.accountIdTo, tx.accountIdFrom = accountId, row.counterparty
    end
    return tx
end

local function buildTransactions(accountId, rows)
    local out = {}
    for i, row in ipairs(rows or {}) do out[i] = buildTransaction(row, accountId) end
    return out
end

function Joqer.Banque.Transactions(accountId, limit, offset)
    return MySQL.query.await('SELECT * FROM `joqer_transactions` WHERE `account_id` = ? ORDER BY `id` DESC LIMIT ? OFFSET ?', { accountId, limit, offset }) or {}
end

function Joqer.Banque.HolderOf(account)
    if account.holder_firstname then return account.holder_firstname, account.holder_lastname or '' end
    local charId = tonumber(account.character_id)
    local full = charId and charId > 0 and Joqer.Jobs.CharacterName(charId)
    if type(full) == 'string' then
        local first, last = full:match('^(%S+)%s+(.*)$')
        if first then return first, last end
    end
    local name = groupName(tonumber(account.group_id))
    if name then return name, '' end
    return nil, nil
end

function Joqer.Banque.MoneySign(moneyType)
    for _, entry in ipairs(Config.MoneyTypes) do
        if entry.key == moneyType then return entry.label end
    end
    return Config.MoneySign
end

local function buildAccountData(account, withTransactions)
    local firstName, lastName = Joqer.Banque.HolderOf(account)
    local hasPin = account.pin ~= nil and account.pin ~= ''
    local data = {
        accountId = account.id,
        iban = account.iban,
        firstName = firstName,
        lastName = lastName,
        moneySign = Joqer.Banque.MoneySign(account.money_type),
        value = tonumber(account.balance) or 0,
        hasPincode = hasPin,
        unlocked = not hasPin
    }
    if withTransactions then
        data.transactions = buildTransactions(account.id, Joqer.Banque.Transactions(account.id, Config.HistoryPageSize, 0))
    end
    return data
end

local function pushAccount(src, account)
    TriggerClientEvent('joqer:banque:updateAccount', src, account.id, buildAccountData(account, false))
end

local function resolveOwned(src, accountId, allowAdmin)
    local charId = charIdOf(src)
    if not charId then return nil, 'no_char' end
    local account = Joqer.Banque.Get(accountId)
    if not account then return nil, 'no_account' end
    if allowAdmin and isStaff(src) then return account, nil end
    if not Joqer.Banque.MayUse(charId, account) then return nil, 'not_owner' end
    if Joqer.Banque.LockReason(account) then return nil, 'locked' end
    return account, nil
end

local function isUnlocked(src, account)
    if not account.pin or account.pin == '' then return true end
    return session(src).unlocked[account.id] == true
end

local function resolveUnlocked(src, accountId, ownerOnly)
    local account, err = resolveOwned(src, accountId, false)
    local id = tonumber(accountId)
    if not account and err == 'not_owner' and not ownerOnly and id and session(src).cardAccess[id] then
        account = Joqer.Banque.Get(id)
        if account and Joqer.Banque.LockReason(account) then account = nil end
        err = not account and 'locked' or nil
    end
    if not account then return nil, err end
    if not isStaff(src) and not isUnlocked(src, account) then return nil, 'locked_pin' end
    return account, nil
end

local function isCardItem(name)
    return name == Config.CardItem or name == Config.PublicCardItem or name == Config.BusinessCardItem
end

local function cardSerials()
    CardSerials = CardSerials or loadStore(SERIAL_STORE)
    return CardSerials
end

local function cardValid(vars)
    local want = cardSerials()[tostring(vars.accountId)]
    return want == nil or vars.cardSerial == want
end

local function carriedCardAccounts(src)
    local out = {}
    for _, entry in ipairs(Joqer.Inventaire.Get(src) or {}) do
        local vars = type(entry.vars) == 'table' and entry.vars or nil
        local id = vars and tonumber(vars.accountId)
        if id and isCardItem(entry.name) and cardValid(vars) then out[id] = true end
    end
    return out
end

local function near(src, key)
    local at = Sessions[src] and Sessions[src][key]
    return at ~= nil and #(GetEntityCoords(GetPlayerPed(src)) - at) <= Config.PlaceDistance
end

function Joqer.Banque.Open(src, accountId, withoutCard, place)
    local character = Joqer.GetCharacter(src)
    if not character then
        Joqer.Notify(src, 'aucun personnage charge : banque indisponible')
        return
    end
    mainAccount(character)
    local s = session(src)
    local accounts = Joqer.Banque.ListOf(character.id)
    for _, account in ipairs(Joqer.Banque.GroupAccountsOf(character.id)) do accounts[#accounts + 1] = account end
    s.cardAccess = {}
    if Config.CardRequired and not withoutCard then
        local cards = carriedCardAccounts(src)
        local kept, known = {}, {}
        for _, account in ipairs(accounts) do
            if cards[account.id] then
                kept[#kept + 1] = account
                known[account.id] = true
            end
        end
        for id in pairs(cards) do
            local account = not known[id] and Joqer.Banque.Get(id) or nil
            if account and not Joqer.Banque.LockReason(account) then
                kept[#kept + 1] = account
                s.cardAccess[id] = true
            end
        end
        if #kept == 0 then
            Joqer.Notify(src, '~r~Aucune carte bancaire sur vous.')
            return
        end
        accounts = kept
    end
    local asStaff = withoutCard == true and isStaff(src)
    local staffTarget = asStaff and tonumber(accountId) and Joqer.Banque.Get(accountId) or nil
    if staffTarget then
        local listed = false
        for _, account in ipairs(accounts) do
            if account.id == staffTarget.id then listed = true end
        end
        if not listed then
            accounts[#accounts + 1] = staffTarget
            s.cardAccess[staffTarget.id] = true
        end
    end
    s.unlocked = {}
    s.place = place == 'atm' and 'atm' or 'counter'
    s.openAt = GetEntityCoords(GetPlayerPed(src))
    local payload = {}
    for i, account in ipairs(accounts) do payload[i] = buildAccountData(account, true) end
    local wanted = accountId and resolveOwned(src, accountId, asStaff) or nil
    if wanted then
        for i = 1, #payload do
            if payload[i].accountId == wanted.id then
                table.insert(payload, 1, table.remove(payload, i))
                break
            end
        end
    end
    TriggerClientEvent('joqer:banque:open', src, payload)
    Joqer.Log('banque', '%s : banque ouverte (%d compte(s))', src, #accounts)
end

local function withdrawals()
    local today = os.date('%Y-%m-%d')
    Withdrawals = Withdrawals or loadStore(WITHDRAW_STORE)
    if Withdrawals.day ~= today then Withdrawals = { day = today, atm = {}, counter = {} } end
    return Withdrawals
end

Joqer.RegisterCallback('joqer:banque:history', function(src, accountId, page)
    local account
    if isStaff(src) then
        account = Joqer.Banque.Get(accountId)
    else
        account = resolveUnlocked(src, accountId)
    end
    if not account then return {} end
    page = math.max(0, math.floor(tonumber(page) or 0))
    return buildTransactions(account.id, Joqer.Banque.Transactions(account.id, Config.HistoryPageSize, page * Config.HistoryPageSize))
end)

local function dayKeyOf(value)
    local when = txDate(value)
    if not when then return nil end
    return os.date('%Y-%m-%d', math.floor(when / 1000))
end

Joqer.RegisterCallback('joqer:banque:weekHistory', function(src, accountId, page)
    local account = resolveUnlocked(src, accountId)
    if not account then return {} end
    page = math.max(0, math.floor(tonumber(page) or 0))
    local today = os.date('*t')
    local anchor = os.time({ year = today.year, month = today.month, day = today.day, hour = 12 })
    local slots, byDay = {}, {}
    for i = Config.DaysPerPage - 1, 0, -1 do
        local d = os.date('*t', anchor - (page * Config.DaysPerPage + i) * DAY_SECONDS)
        local slot = { day = d.day, month = d.month, year = d.year, up = 0, down = 0 }
        slots[#slots + 1] = slot
        byDay[('%04d-%02d-%02d'):format(d.year, d.month, d.day)] = slot
    end
    local first, last = slots[1], slots[#slots]
    local from = os.time({ year = first.year, month = first.month, day = first.day, hour = 0, min = 0, sec = 0 })
    local to = os.time({ year = last.year, month = last.month, day = last.day, hour = 23, min = 59, sec = 59 })
    local rows = MySQL.query.await('SELECT `type`, `amount`, `created_at` FROM `joqer_transactions` WHERE `account_id` = ? AND `created_at` BETWEEN FROM_UNIXTIME(?) AND FROM_UNIXTIME(?)', { account.id, from, to }) or {}
    for _, row in ipairs(rows) do
        local slot = byDay[dayKeyOf(row.created_at) or '']
        if slot then
            local amount = math.abs(tonumber(row.amount) or 0)
            if TX_CREDIT[row.type] then
                slot.up = slot.up + amount
            else
                slot.down = slot.down + amount
            end
        end
    end
    return slots
end)

Joqer.RegisterCallback('joqer:banque:dayHistory', function(src, accountId, day, month, year)
    local account = resolveUnlocked(src, accountId)
    day, month, year = tonumber(day), tonumber(month), tonumber(year)
    if not account or not day or not month or not year then return {} end
    local rows = MySQL.query.await('SELECT * FROM `joqer_transactions` WHERE `account_id` = ? AND DAY(`created_at`) = ? AND MONTH(`created_at`) = ? AND YEAR(`created_at`) = ? ORDER BY `id` DESC', { account.id, day, month, year }) or {}
    return buildTransactions(account.id, rows)
end)

RegisterNetEvent('joqer:banque:deposit', function(accountId, amount)
    local src = source
    local account = resolveUnlocked(src, accountId)
    if not account then return end
    if not near(src, 'openAt') then
        Joqer.Notify(src, '~r~Trop loin du guichet ou du distributeur.')
        return
    end
    amount = toAmount(amount)
    if not amount then
        Joqer.Notify(src, 'montant invalide')
        return
    end
    if not Joqer.RemoveMoney(src, 'cash', amount) then
        Joqer.Notify(src, 'cash insuffisant')
        return
    end
    local balance = Joqer.Banque.Credit(account.id, amount)
    if not balance then
        Joqer.AddMoney(src, 'cash', amount)
        Joqer.Notify(src, 'dépôt échoué, liquide remboursé')
        return
    end
    Joqer.Banque.AddTransaction(account.id, 'deposit', amount, balance)
    account.balance = balance
    pushAccount(src, account)
    Joqer.Log('banque', '%s : depot %d sur compte #%d (solde=%d)', src, amount, account.id, balance)
end)

RegisterNetEvent('joqer:banque:withdraw', function(accountId, amount)
    local src = source
    local account = resolveUnlocked(src, accountId)
    if not account then return end
    if not near(src, 'openAt') then
        Joqer.Notify(src, '~r~Trop loin du guichet ou du distributeur.')
        return
    end
    if not Joqer.Banque.MayUse(charIdOf(src), account) and not carriedCardAccounts(src)[account.id] then
        Joqer.Notify(src, '~r~Carte bancaire absente ou en opposition.')
        return
    end
    amount = toAmount(amount)
    if not amount then
        Joqer.Notify(src, 'montant invalide')
        return
    end
    local place = session(src).place or 'counter'
    local limit = tonumber(Config.DailyWithdraw[place]) or 0
    local book = withdrawals()
    local key = tostring(account.id)
    local done = tonumber(book[place][key]) or 0
    if limit > 0 and done + amount > limit then
        Joqer.Notify(src, ('~r~Plafond de retrait atteint (%s) : %d $ par jour, reste %d $.'):format(place == 'atm' and 'distributeur' or 'guichet', limit, math.max(0, limit - done)))
        return
    end
    book[place][key] = done + amount
    local balance = Joqer.Banque.Debit(account.id, amount)
    if not balance then
        book[place][key] = math.max(0, (tonumber(book[place][key]) or amount) - amount)
        Joqer.Notify(src, 'solde insuffisant')
        return
    end
    Joqer.AddMoney(src, 'cash', amount)
    saveStore(WITHDRAW_STORE, book)
    Joqer.Banque.AddTransaction(account.id, 'withdraw', amount, balance)
    account.balance = balance
    pushAccount(src, account)
    Joqer.Log('banque', '%s : retrait %d du compte #%d (solde=%d)', src, amount, account.id, balance)
end)

function Joqer.Banque.Transfer(src, accountId, iban, amount, reference)
    local account, err
    if isStaff(src) then
        account, err = resolveOwned(src, accountId, true)
    else
        account, err = resolveUnlocked(src, accountId, true)
    end
    if not account then
        if err == 'not_owner' then
            Joqer.Notify(src, 'Compte non autorisé')
        elseif err == 'locked_pin' then
            Joqer.Notify(src, '~r~Compte verrouillé par un code.')
        end
        return
    end
    amount = toAmount(amount)
    if not amount then
        Joqer.Notify(src, 'montant invalide')
        return
    end
    local target = Joqer.Banque.GetByIban(tostring(iban or ''))
    if not target then
        Joqer.Notify(src, 'IBAN destinataire introuvable')
        return
    end
    if target.id == account.id then
        Joqer.Notify(src, 'virement vers soi-meme impossible')
        return
    end
    reference = reference ~= nil and tostring(reference):sub(1, REFERENCE_MAX) or nil
    local balance = Joqer.Banque.Debit(account.id, amount)
    if not balance then
        Joqer.Notify(src, 'solde insuffisant')
        return
    end
    local targetBalance = Joqer.Banque.Credit(target.id, amount)
    if not targetBalance then
        Joqer.Banque.Credit(account.id, amount)
        Joqer.Notify(src, 'virement échoué, remboursé')
        return
    end
    Joqer.Banque.AddTransaction(account.id, 'transfer_out', amount, balance, target.iban, reference)
    Joqer.Banque.AddTransaction(target.id, 'transfer_in', amount, targetBalance, account.iban, reference)
    account.balance = balance
    pushAccount(src, account)
    Joqer.Log('banque', '%s : virement %d de #%d vers %s', src, amount, account.id, target.iban)
    local owner = Joqer.GetPlayerByCharId(tonumber(target.character_id))
    if owner then
        target.balance = targetBalance
        pushAccount(owner.source, target)
        Joqer.Notify(owner.source, ('virement reçu : +%d (%s)'):format(amount, account.iban))
    end
end

RegisterNetEvent('joqer:banque:transfer', function(accountId, iban, amount, reference)
    Joqer.Banque.Transfer(source, accountId, iban, amount, reference)
end)

RegisterNetEvent('joqer:banque:setIban', function(accountId, iban, adminFlag)
    local src = source
    local account, err = resolveOwned(src, accountId, adminFlag == true)
    if not account then
        if err == 'not_owner' then Joqer.Notify(src, 'Compte non autorisé') end
        return
    end
    iban = tostring(iban or ''):gsub('%s+', ''):sub(1, 24)
    if iban == '' then
        Joqer.Notify(src, 'IBAN invalide')
        return
    end
    if Joqer.Banque.GetByIban(iban) then
        Joqer.Notify(src, 'cet IBAN est déjà pris')
        return
    end
    Joqer.Banque.SetFields(account.id, { iban = iban })
    account.iban = iban
    pushAccount(src, account)
    Joqer.Log('banque', '%s : IBAN du compte #%d change en %s', src, account.id, iban)
end)

RegisterNetEvent('joqer:banque:changePin', function(accountId, pin, adminFlag)
    local src = source
    local admin = adminFlag == true and isStaff(src)
    local account = resolveOwned(src, accountId, admin)
    if not account then return end
    if not admin and not near(src, 'counterAt') and not isUnlocked(src, account) then
        Joqer.Notify(src, '~r~Le code se change au guichet, ou au distributeur après avoir saisi l\'ancien.')
        return
    end
    local raw = tostring(pin or '')
    pin = raw:gsub('%D', '')
    if raw ~= '' and #pin ~= 4 then
        Joqer.Notify(src, '~r~Le code doit faire 4 chiffres.')
        return
    end
    Joqer.Banque.SetFields(account.id, { pin = pin ~= '' and pin or false })
    account.pin = pin ~= '' and pin or nil
    pushAccount(src, account)
    Joqer.Notify(src, pin ~= '' and '~g~Code modifié.' or '~o~Code supprimé.')
    Joqer.Log('banque', '%s : code du compte #%d modifie', src, account.id)
end)

RegisterNetEvent('joqer:banque:selectAccount', function(accountId)
    local src = source
    local account = resolveUnlocked(src, accountId)
    if not account then return end
    session(src).selected = account.id
    pushAccount(src, account)
end)

RegisterNetEvent('joqer:banque:unselectAccount', function()
    session(source).selected = nil
end)

RegisterNetEvent('joqer:banque:openAtm', function(accountId, atmCoords)
    local src = source
    local staff = isStaff(src)
    if not staff then
        if GlobalState.Blackout then
            Joqer.Notify(src, '~r~Les distributeurs sont hors service pendant la panne de courant.')
            return
        end
        if type(atmCoords) ~= 'vector3' then return end
        if #(GetEntityCoords(GetPlayerPed(src)) - atmCoords) > Config.AtmDistance then return end
    end
    Joqer.Banque.Open(src, accountId, accountId ~= nil and staff, 'atm')
end)

Joqer.RegisterCallback('joqer:banque:checkPin', function(src, accountId, pin)
    local account = resolveOwned(src, accountId, false)
    local id = tonumber(accountId)
    if not account and id and session(src).cardAccess[id] then account = Joqer.Banque.Get(id) end
    if not account then return { ok = false } end
    if isUnlocked(src, account) then return { ok = true } end
    local now = os.time()
    local entry = PinFailures[account.id] or { fails = 0, lockedUntil = 0 }
    PinFailures[account.id] = entry
    if entry.lockedUntil > now then return { ok = false, locked = entry.lockedUntil - now } end
    if tostring(pin or '') ~= tostring(account.pin) then
        entry.fails = entry.fails + 1
        if entry.fails >= Config.PinAttempts then
            entry.fails = 0
            entry.lockedUntil = now + Config.PinLockSeconds
            local character = Joqer.GetCharacter(src)
            local who = ('%s %s [%d]'):format(character and character.firstname or '?', character and character.lastname or '?', src)
            local holder = tonumber(account.character_id) == charIdOf(src)
            Joqer.Log('banque', '%s : carte du compte #%d bloquee apres trop de codes faux (%s)', src, account.id, holder and 'titulaire' or 'PAS le titulaire')
            if not holder then
                for id in pairs(Joqer.GetPlayers()) do
                    if isStaff(id) then
                        Joqer.Notify(id, ('~o~Banque~s~ : carte du compte n%d bloquée, codes faux par %s (%s).'):format(account.id, who, 'PAS le titulaire'))
                    end
                end
            end
            return { ok = false, locked = Config.PinLockSeconds }
        end
        return { ok = false }
    end
    entry.fails = 0
    local s = session(src)
    s.unlocked[account.id] = true
    s.selected = account.id
    pushAccount(src, account)
    return { ok = true }
end)

local function defaultCardItem(account)
    local g = account.group_id and Joqer.Groupes.Get(tonumber(account.group_id))
    return g and Config.CardItemByGroupType[tonumber(g.type)] or Config.CardItem
end

local function giveCard(src, account, itemName)
    if type(itemName) ~= 'string' or itemName == '' or itemName == Config.CardItem then
        itemName = defaultCardItem(account)
    end
    if not isCardItem(itemName) then
        Joqer.Log('banque', '%s : carte refusee, \'%s\' n\'est pas une carte bancaire', src, tostring(itemName))
        return
    end
    local character = Joqer.GetCharacter(src)
    local vars = {
        accountId = account.id,
        iban = account.iban,
        characterId = character.id,
        firstname = account.holder_firstname or character.firstname,
        lastname = account.holder_lastname or character.lastname,
        cardSerial = cardSerials()[tostring(account.id)]
    }
    if not Joqer.Inventaire.AddItem(src, itemName, 1, vars) then
        Joqer.Notify(src, '~r~Inventaire plein : carte non delivree.')
        return
    end
    local def = JoqerConfig.Items[itemName]
    Joqer.Notify(src, ('~g~%s obtenue.'):format(def and def.label or 'Carte'))
    Joqer.Log('banque', '%s : %s delivree pour le compte #%d (%s)', src, itemName, account.id, tostring(account.iban))
end

RegisterNetEvent('joqer:banque:requestCard', function(accountId, itemName, adminFlag)
    local src = source
    local account, err = resolveOwned(src, accountId, adminFlag == true)
    if not account then
        Joqer.Notify(src, err == 'locked' and '~r~Ce compte est verrouille.' or '~r~Ce compte ne t\'appartient pas.')
        return
    end
    giveCard(src, account, itemName)
end)

RegisterNetEvent('joqer:banque:opposeCards', function(accountId)
    local src = source
    local account = resolveOwned(src, accountId, false)
    if not account then return end
    if not near(src, 'counterAt') then
        Joqer.Notify(src, '~r~L\'opposition se fait au guichet de la banque.')
        return
    end
    local serials = cardSerials()
    serials[tostring(account.id)] = ('%x%06x'):format(os.time(), math.random(0, 0xFFFFFF))
    saveStore(SERIAL_STORE, serials)
    PinFailures[account.id] = nil
    Joqer.Notify(src, ('~o~Opposition enregistrée sur le compte n%d : les anciennes cartes ne marchent plus.'):format(account.id))
    Joqer.Log('banque', '%s : opposition sur les cartes du compte #%d', src, account.id)
    giveCard(src, account, Config.CardItem)
end)

function Joqer.Banque.OpenSelfAccounts(src, actionId)
    local character = Joqer.GetCharacter(src)
    if not character then
        Joqer.Notify(src, 'aucun personnage charge : guichet indisponible')
        return
    end
    mainAccount(character)
    local accounts, count = {}, 0
    for _, account in ipairs(Joqer.Banque.ListOf(character.id)) do
        accounts[#accounts + 1] = { accountId = account.id, iban = account.iban, lockedReason = Joqer.Banque.LockReason(account) }
        count = count + 1
    end
    for _, account in ipairs(Joqer.Banque.GroupAccountsOf(character.id)) do
        accounts[#accounts + 1] = { accountId = account.id, iban = account.iban, groupId = tonumber(account.group_id), lockedReason = Joqer.Banque.LockReason(account) }
    end
    local s = session(src)
    s.actionId = actionId
    s.counterAt = GetEntityCoords(GetPlayerPed(src))
    TriggerClientEvent('joqer:banque:selfAccounts', src, { accounts = accounts, canCreate = count < Config.MaxAccounts, actionId = actionId })
    Joqer.Log('banque', '%s : guichet bancaire ouvert (%d compte(s))', src, count)
end

RegisterNetEvent('joqer:banque:unlockAccount', function(accountId)
    local src = source
    local account = Joqer.Banque.Get(accountId)
    if not account or not Joqer.Banque.MayUse(charIdOf(src), account) then return end
    if Joqer.Banque.LockReason(account) ~= UNUSED_REASON then
        Joqer.Notify(src, '~r~Ce compte ne peut être débloqué qu\'au guichet par le staff.')
        return
    end
    Joqer.Banque.SetFields(account.id, { locked_at = false, locked_reason = false })
    Joqer.Notify(src, ('~g~Compte n%d débloqué.'):format(account.id))
    Joqer.Log('banque', '%s : compte #%d debloque par son titulaire', src, account.id)
    Joqer.Banque.OpenSelfAccounts(src, session(src).actionId)
end)

RegisterNetEvent('joqer:banque:createAccount', function(actionId)
    local src = source
    local charId = charIdOf(src)
    if not charId then
        Joqer.Notify(src, '~r~Aucun personnage charge.')
        return
    end
    if #Joqer.Banque.ListOf(charId) >= Config.MaxAccounts then
        Joqer.Notify(src, ('~r~Maximum atteint : %d comptes.'):format(Config.MaxAccounts))
        return
    end
    local account = Joqer.Banque.Create(charId)
    if not account then
        Joqer.Notify(src, '~r~Le compte n\'a pas pu être ouvert.')
        return
    end
    Joqer.Notify(src, ('~g~Compte n%d ouvert - IBAN %s'):format(account.id, tostring(account.iban)))
    Joqer.Log('banque', '%s : compte #%d ouvert (%s, action %s)', src, account.id, tostring(account.iban), tostring(actionId))
    Joqer.Banque.OpenSelfAccounts(src, actionId)
end)

Joqer.Markers.RegisterAction('bank', function(src)
    Joqer.Banque.Open(src, nil, false, 'counter')
end)

Joqer.Markers.RegisterAction('atm', function(src)
    Joqer.Banque.Open(src, nil, false, 'atm')
end)

Joqer.Markers.RegisterAction('bank_account', function(src, marker)
    Joqer.Banque.OpenSelfAccounts(src, marker.markerId)
end)

AddEventHandler('joqer:core:characterLoaded', function(src, character)
    if not ready then return end
    local account = mainAccount(character)
    if account then syncMirror(account, tonumber(account.balance) or 0) end
end)

AddEventHandler('playerDropped', function()
    Sessions[source] = nil
end)

local function decodeMeta(value)
    local ok, decoded = pcall(json.decode, value or '{}')
    return ok and type(decoded) == 'table' and decoded or {}
end

local function migrate()
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `bank`, `meta` FROM `joqer_characters`') or {}) do
        if not Joqer.GetPlayerByCharId(row.id) then
            local meta = decodeMeta(row.meta)
            if not (type(meta.banque) == 'table' and meta.banque.migrated) then
                if Joqer.Banque.Default(row.id, row.bank) then
                    meta.banque = type(meta.banque) == 'table' and meta.banque or {}
                    meta.banque.migrated = true
                    MySQL.update.await('UPDATE `joqer_characters` SET `meta` = ? WHERE `id` = ?', { json.encode(meta), row.id })
                end
            end
        end
    end
    local hasMoney = MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = \'joqer_groups\' AND COLUMN_NAME = \'money\'')
    if (tonumber(hasMoney) or 0) == 0 then return end
    for _, row in ipairs(MySQL.query.await('SELECT `id`, `money` FROM `joqer_groups` WHERE `money` <> 0') or {}) do
        local account = Joqer.Banque.EnsureGroup(row.id)[1]
        if account and (MySQL.update.await('UPDATE `joqer_groups` SET `money` = 0 WHERE `id` = ? AND `money` = ?', { row.id, row.money }) or 0) > 0 then
            MySQL.update.await('UPDATE `joqer_accounts` SET `balance` = `balance` + ? WHERE `id` = ?', { row.money, account.id })
            Joqer.Banque.AddTransaction(account.id, row.money > 0 and 'deposit' or 'withdraw', math.abs(row.money), balanceOf(account.id))
            Joqer.Log('banque', 'groupe #%d : %d$ migres vers le compte #%d', row.id, row.money, account.id)
        end
    end
end

Joqer.OnDatabaseReady(function()
    for _, query in ipairs(SCHEMA) do
        MySQL.query.await(query)
    end
    migrate()
    ready = true
    for src, player in pairs(Joqer.GetPlayers()) do
        if player.character then
            local account = mainAccount(player.character)
            if account then syncMirror(account, tonumber(account.balance) or 0) end
        end
    end
end)
