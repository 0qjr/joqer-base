local Config = JoqerConfig.Banque
local MAX_MONEY = 1000000000000
local SEARCH_LIMIT = 100
local TOP_LIMIT = 50
local REASON_MAX = 64

local function allowed(src, group, what, edit)
    if Joqer.HasGroup(src, group) and (not edit or Joqer.Admin.IsStaffMode(src)) then return true end
    local player = Joqer.GetPlayer(src)
    Joqer.Log('banque', '%s : banque admin refusee (%s, rang %s)', src, what, player and player.group or '?')
    return false
end

local function money(value, min)
    value = math.tointeger(math.floor(tonumber(value) or -1))
    if not value or value < min or value > MAX_MONEY then return nil end
    return value
end

local function reasonOf(text)
    if type(text) ~= 'string' then return nil end
    text = text:gsub('%c', ''):sub(1, REASON_MAX)
    return text ~= '' and text or nil
end

local function epochOf(value)
    local n = tonumber(value)
    if not n then return nil end
    return n > 100000000000 and math.floor(n / 1000) or math.floor(n)
end

local function resyncOnline()
    for _, player in pairs(Joqer.GetPlayers()) do
        local character = player.character
        local account = character and MySQL.single.await('SELECT * FROM `joqer_accounts` WHERE `character_id` = ? AND `is_default` = 1 ORDER BY `id` LIMIT 1', { character.id })
        if account then Joqer.Banque.Synced(account.id, tonumber(account.balance) or 0) end
    end
end

local function adminView(account)
    local firstName, lastName = account.holder_firstname, account.holder_lastname
    if not firstName or not lastName then
        local full = tonumber(account.character_id) and tonumber(account.character_id) > 0 and Joqer.Jobs.CharacterName(tonumber(account.character_id))
        if type(full) == 'string' then
            local first, last = full:match('^(%S*)%s*(.*)$')
            firstName, lastName = firstName or first, lastName or last
        end
    end
    local lockedAt = epochOf(account.locked_at)
    local charId = tonumber(account.character_id)
    return {
        accountId = account.id,
        iban = account.iban,
        characterId = charId and charId > 0 and charId or nil,
        firstName = firstName,
        lastName = lastName,
        value = tonumber(account.balance) or 0,
        pincode = account.pin,
        bankType = tonumber(account.bank_type) or 1,
        moneyType = account.money_type or 'dollars',
        accountType = account.account_type,
        groupId = tonumber(account.group_id),
        overdraft = tonumber(account.overdraft) or 0,
        locked = lockedAt ~= nil,
        lockedFormatted = lockedAt and os.date('%d/%m/%Y %H:%M', lockedAt) or nil,
        lockedReason = lockedAt and (account.locked_reason or '') or nil
    }
end

local function findAccounts(term)
    if type(term) == 'number' then
        local account = Joqer.Banque.Get(term)
        return account and { account } or {}
    end
    if type(term) == 'string' then
        term = term:gsub('[%c%s]', '')
        if #term < 2 then return {} end
        return MySQL.query.await('SELECT * FROM `joqer_accounts` WHERE `iban` LIKE ? ORDER BY `id` LIMIT ?', { '%' .. term:gsub('[%%_\\]', '\\%0') .. '%', SEARCH_LIMIT }) or {}
    end
    if type(term) ~= 'table' then return {} end
    local charId = tonumber(term.characterId)
    if charId then return Joqer.Banque.ListOf(charId) end
    local groupId = tonumber(term.groupId)
    if groupId then return Joqer.Banque.GroupAccounts(groupId) end
    if type(term.characterName) == 'string' then
        local like = '%' .. term.characterName:gsub('[%%_\\]', '\\%0') .. '%'
        return MySQL.query.await('SELECT a.* FROM `joqer_accounts` a JOIN `joqer_characters` c ON c.`id` = a.`character_id` WHERE CONCAT(c.`firstname`, \' \', c.`lastname`) LIKE ? ORDER BY a.`id` LIMIT ?', { like, SEARCH_LIMIT }) or {}
    end
    if term.negative == true then
        return MySQL.query.await('SELECT * FROM `joqer_accounts` WHERE `balance` < 0 ORDER BY `balance` LIMIT ?', { SEARCH_LIMIT }) or {}
    end
    return {}
end

local function globalStats()
    local row = MySQL.single.await('SELECT COUNT(*) AS n, COALESCE(SUM(`balance`), 0) AS total, COALESCE(SUM(CASE WHEN `group_id` IS NULL THEN `balance` ELSE 0 END), 0) AS players, COALESCE(SUM(CASE WHEN `group_id` IS NOT NULL THEN `balance` ELSE 0 END), 0) AS groups, COALESCE(SUM(CASE WHEN `balance` < 0 THEN -`balance` ELSE 0 END), 0) AS debt FROM `joqer_accounts`') or {}
    local count, total = tonumber(row.n) or 0, tonumber(row.total) or 0
    return {
        number = count,
        total = total,
        totalPlayers = tonumber(row.players) or 0,
        totalGroups = tonumber(row.groups) or 0,
        debt = tonumber(row.debt) or 0,
        avg = count > 0 and math.floor(total / count) or 0
    }
end

Joqer.RegisterCallback('joqer:banque:admin:search', function(src, term)
    if not allowed(src, 'admin', 'recherche') then return {}, {} end
    local accounts = {}
    for _, account in ipairs(findAccounts(term)) do accounts[#accounts + 1] = adminView(account) end
    table.sort(accounts, function(a, b) return a.accountId < b.accountId end)
    return accounts, globalStats()
end)

Joqer.RegisterCallback('joqer:banque:admin:stats', function(src)
    if not allowed(src, 'admin', 'statistiques') then return nil end
    return globalStats()
end)

Joqer.RegisterCallback('joqer:banque:admin:history', function(src, accountId, page)
    if not allowed(src, 'admin', 'historique') then return {} end
    local account = Joqer.Banque.Get(accountId)
    if not account then return {} end
    page = math.max(0, math.floor(tonumber(page) or 0))
    local out = {}
    for _, row in ipairs(Joqer.Banque.Transactions(account.id, Config.HistoryPageSize, page * Config.HistoryPageSize)) do
        local debit = row.type == 'withdraw' or row.type == 'transfer_out' or row.type == 'bill_out'
        out[#out + 1] = {
            historyId = row.id,
            reason = row.reference,
            accountIdFrom = debit and account.id or row.counterparty,
            accountIdTo = debit and row.counterparty or account.id,
            formattedDate = os.date('%d/%m/%Y %H:%M', epochOf(row.created_at) or os.time()),
            moneySign = Joqer.Banque.MoneySign(account.money_type),
            value = math.abs(tonumber(row.amount) or 0),
            type = row.type
        }
    end
    return out
end)

local function clipboardList(rows)
    local lines = { 'compte;iban;proprietaire;solde' }
    for _, a in ipairs(rows) do
        lines[#lines + 1] = ('#%s;%s;personnage %s;%s'):format(tostring(a.id), tostring(a.iban), tostring(a.character_id), tostring(a.balance))
    end
    return table.concat(lines, '\n')
end

Joqer.RegisterCallback('joqer:banque:admin:exportNegative', function(src)
    if not allowed(src, 'admin', 'comptes négatifs') then return '' end
    return clipboardList(MySQL.query.await('SELECT `id`, `iban`, `character_id`, `balance` FROM `joqer_accounts` WHERE `balance` < 0 ORDER BY `balance`') or {})
end)

Joqer.RegisterCallback('joqer:banque:admin:exportRichest', function(src)
    if not allowed(src, 'admin', 'comptes les plus riches') then return '' end
    return clipboardList(MySQL.query.await('SELECT `id`, `iban`, `character_id`, `balance` FROM `joqer_accounts` ORDER BY `balance` DESC LIMIT ?', { TOP_LIMIT }) or {})
end)

local ACTIONS = {}

function ACTIONS.create(src, _, characterId, groupId, accountType, bankType)
    accountType = type(accountType) == 'string' and accountType:match('^[%a_]+$') and accountType or nil
    bankType = math.tointeger(tonumber(bankType)) or 1
    groupId = tonumber(groupId)
    characterId = tonumber(characterId)
    local owner
    if groupId then
        local g = Joqer.Groupes.Get(groupId)
        if not g then return Joqer.Notify(src, 'groupe introuvable') end
        characterId, owner = nil, ('groupe #%d (%s)'):format(groupId, g.name)
    else
        if not characterId or not MySQL.scalar.await('SELECT `id` FROM `joqer_characters` WHERE `id` = ?', { characterId }) then
            return Joqer.Notify(src, 'personnage introuvable')
        end
        owner = ('personnage #%d'):format(characterId)
    end
    local account = Joqer.Banque.Create(characterId, { accountType = accountType, bankType = bankType, groupId = groupId })
    if not account then return Joqer.Notify(src, 'le compte n\'a pas pu être ouvert') end
    Joqer.Notify(src, ('compte #%d ouvert pour le %s (%s)'):format(account.id, owner, tostring(account.iban)))
    Joqer.Log('banque', '%s : compte #%d ouvert pour le %s (type %s, banque %s)', src, account.id, owner, tostring(accountType), tostring(bankType))
    return true
end

function ACTIONS.createNearby(src, _, targetSrc, accountType, bankType)
    targetSrc = tonumber(targetSrc)
    local target = targetSrc and Joqer.GetCharacter(targetSrc)
    if not target or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(targetSrc))) > 3.0 then
        return Joqer.Notify(src, '~r~Aucun joueur proche')
    end
    return ACTIONS.create(src, nil, target.id, nil, accountType, bankType)
end

function ACTIONS.toggleLock(src, account)
    local lock = not account.locked_at
    Joqer.Banque.SetFields(account.id, { locked_at = lock and os.time() or false, locked_reason = lock and 'Verrouillé par le staff' or false })
    Joqer.Notify(src, ('compte #%d %s'):format(account.id, lock and 'verrouille' or 'deverrouille'))
    Joqer.Log('banque', '%s : compte #%d %s', src, account.id, lock and 'verrouille' or 'deverrouille')
    return true
end

local function holderSetter(field)
    return function(src, account, value)
        local clean = type(value) == 'string' and value:gsub('%c', ''):match('^%s*(.-)%s*$') or ''
        if #clean < 3 or #clean > 20 then return end
        Joqer.Banque.SetFields(account.id, { [field] = clean })
        Joqer.Notify(src, ('compte #%d : titulaire modifié'):format(account.id))
        Joqer.Log('banque', '%s : compte #%d, %s -> %s', src, account.id, field, clean)
        return true
    end
end

ACTIONS.setHolderLastname = holderSetter('holder_lastname')
ACTIONS.setHolderFirstname = holderSetter('holder_firstname')

local function fieldSetter(field, parse)
    return function(src, account, value)
        local parsed, ok = parse(value)
        if not ok then return end
        Joqer.Banque.SetFields(account.id, { [field] = parsed == nil and false or parsed })
        Joqer.Notify(src, ('compte #%d : %s modifié'):format(account.id, field))
        Joqer.Log('banque', '%s : compte #%d, %s -> %s', src, account.id, field, tostring(parsed))
        return true
    end
end

ACTIONS.setGroup = fieldSetter('group_id', function(value)
    local n = math.tointeger(tonumber(value))
    if n == 0 then return nil, true end
    return n, n ~= nil and Joqer.Groupes.Get(n) ~= nil
end)
ACTIONS.setOverdraft = fieldSetter('overdraft', function(value)
    local n = math.tointeger(math.floor(tonumber(value) or -1))
    return n, n ~= nil and n >= 0 and n <= MAX_MONEY
end)
ACTIONS.setMoneyType = fieldSetter('money_type', function(value)
    return value, type(value) == 'string' and #value <= 16 and value:match('^[%w_]+$') ~= nil
end)
ACTIONS.setAccountType = fieldSetter('account_type', function(value)
    return value, type(value) == 'string' and #value <= 24 and value:match('^[%a_]+$') ~= nil
end)

function ACTIONS.setOwner(src, account, characterId)
    characterId = tonumber(characterId)
    if not characterId then return end
    if not MySQL.scalar.await('SELECT `id` FROM `joqer_characters` WHERE `id` = ?', { characterId }) then
        return Joqer.Notify(src, 'personnage introuvable')
    end
    if tonumber(account.character_id) == characterId then return end
    Joqer.Banque.SetFields(account.id, { character_id = characterId, is_default = 0 })
    Joqer.Notify(src, ('compte #%d rattache au personnage #%d'):format(account.id, characterId))
    Joqer.Log('banque', '%s : compte #%d passe du personnage #%s au #%d', src, account.id, tostring(account.character_id), characterId)
    resyncOnline()
    return true
end

function ACTIONS.setBalance(src, account, target, reason)
    target = money(target, -MAX_MONEY)
    if not target then return end
    local before = tonumber(account.balance) or 0
    local delta = target - before
    if delta == 0 then return end
    Joqer.Banque.SetFields(account.id, { balance = target })
    Joqer.Banque.Synced(account.id, target)
    Joqer.Banque.AddTransaction(account.id, delta > 0 and 'deposit' or 'withdraw', math.abs(delta), target, nil, reasonOf(reason) or 'Ajustement administratif')
    Joqer.Notify(src, ('compte #%d : solde %d -> %d'):format(account.id, before, target))
    Joqer.Log('banque', '%s : compte #%d, solde %d -> %d (%s)', src, account.id, before, target, tostring(reasonOf(reason)))
    return true
end

function ACTIONS.adjust(src, account, amount, reason)
    amount = math.tointeger(math.floor(tonumber(amount) or 0))
    if not amount or amount == 0 or math.abs(amount) > MAX_MONEY then return end
    reason = reasonOf(reason) or (amount > 0 and 'Ajout administratif' or 'Retrait administratif')
    MySQL.update.await('UPDATE `joqer_accounts` SET `balance` = `balance` + ? WHERE `id` = ?', { amount, account.id })
    local after = (tonumber(account.balance) or 0) + amount
    Joqer.Banque.Synced(account.id, after)
    Joqer.Banque.AddTransaction(account.id, amount > 0 and 'deposit' or 'withdraw', math.abs(amount), after, nil, reason)
    Joqer.Notify(src, ('compte #%d : %+d, solde %d'):format(account.id, amount, after))
    Joqer.Log('banque', '%s : compte #%d %+d (%s)', src, account.id, amount, reason)
    return true
end

function ACTIONS.delete(src, account)
    MySQL.update.await('DELETE FROM `joqer_accounts` WHERE `id` = ?', { account.id })
    Joqer.Notify(src, ('compte #%d supprimé'):format(account.id))
    Joqer.Log('banque', '%s : compte #%d (%s, personnage #%s, solde %s) supprime', src, account.id, tostring(account.iban), tostring(account.character_id), tostring(account.balance))
    return true
end

Joqer.RegisterCallback('joqer:banque:admin:action', function(src, action, accountId, ...)
    local run = type(action) == 'string' and ACTIONS[action]
    if not run or not allowed(src, 'admin', action, true) then return false end
    local account = nil
    if action ~= 'create' and action ~= 'createNearby' then
        account = Joqer.Banque.Get(accountId)
        if not account then return false end
    end
    return run(src, account, ...) == true
end)

local function massUpdate(src, scope, value, op, reference)
    local scopeWhere = scope == 'players' and ' AND `group_id` IS NULL' or scope == 'groups' and ' AND `group_id` IS NOT NULL' or ''
    local amount = op.amount:gsub('%?', tostring(value))
    local where = '(' .. op.where:gsub('%?', tostring(value)) .. ')' .. scopeWhere
    local touched = tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM `joqer_accounts` WHERE ' .. where)) or 0
    local done = MySQL.transaction.await({
        { query = 'INSERT INTO `joqer_transactions` (`account_id`, `type`, `amount`, `balance_after`, `reference`) SELECT `id`, ?, ' .. amount .. ', `balance` ' .. (op.kind == 'deposit' and '+ ' or '- ') .. amount .. ', ? FROM `joqer_accounts` WHERE ' .. where, values = { op.kind, reference } },
        { query = 'UPDATE `joqer_accounts` SET `balance` = `balance` ' .. (op.kind == 'deposit' and '+ ' or '- ') .. amount .. ' WHERE ' .. where, values = {} }
    })
    if not done then
        Joqer.Notify(src, op.label .. ' : échec, aucun compte modifié')
        return
    end
    Joqer.Notify(src, ('%s : %d compte(s) modifié(s)'):format(op.label, touched))
    Joqer.Log('banque', '%s : %s (%d) sur %d compte(s)', src, op.label, value, touched)
end

local OPERATIONS = {
    add = { label = 'ajout global', kind = 'deposit', amount = '?', where = '1 = 1' },
    remove = { label = 'retrait global', kind = 'withdraw', amount = 'LEAST(`balance`, ?)', where = '`balance` > 0' },
    percent = { label = 'retrait en pourcentage', kind = 'withdraw', amount = 'FLOOR(`balance` * ? / 100)', where = 'FLOOR(`balance` * ? / 100) > 0' },
    raise = { label = 'hausse vers le solde global', kind = 'deposit', amount = '(? - `balance`)', where = '`balance` < ?' },
    lower = { label = 'baisse vers le solde global', kind = 'withdraw', amount = '(`balance` - ?)', where = '`balance` > ?' }
}

Joqer.RegisterCallback('joqer:banque:admin:mass', function(src, kind, scope, value, reason)
    if not allowed(src, 'owner', 'opération bancaire globale', true) then return false end
    if scope ~= nil and scope ~= 'players' and scope ~= 'groups' then return false end
    if kind == 'percent' then
        value = money(value, 1)
        if not value or value > 100 then
            Joqer.Notify(src, 'pourcentage invalide')
            return false
        end
        massUpdate(src, scope, value, OPERATIONS.percent, ('Retrait administratif de %d%%'):format(value))
    elseif kind == 'set' then
        value = money(value, 0)
        if not value then
            Joqer.Notify(src, 'montant invalide')
            return false
        end
        local reference = reasonOf(reason) or 'Solde administratif global'
        massUpdate(src, scope, value, OPERATIONS.raise, reference)
        massUpdate(src, scope, value, OPERATIONS.lower, reference)
    elseif kind == 'add' or kind == 'remove' then
        value = money(value, 1)
        if not value then
            Joqer.Notify(src, 'montant invalide')
            return false
        end
        massUpdate(src, scope, value, OPERATIONS[kind], kind == 'add' and 'Ajout administratif global' or 'Retrait administratif global')
    else
        return false
    end
    resyncOnline()
    return true
end)
