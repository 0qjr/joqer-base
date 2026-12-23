Joqer.Jobs = Joqer.Jobs or {}

local Config = JoqerConfig.Jobs

local Paying = {}
local LastCreate = {}

local function toAmount(value)
    value = tonumber(value)
    if not value then return nil end
    value = math.floor(value)
    if value < 1 or value > Config.Bills.MaxAmount then return nil end
    return value
end

local function isActive(b)
    return not (Joqer.Jobs.Flag(b.paid) or Joqer.Jobs.Flag(b.refused) or Joqer.Jobs.Flag(b.cancelled))
end

local function stateEmoji(b)
    if Joqer.Jobs.Flag(b.paid) then return '✅' end
    if Joqer.Jobs.Flag(b.cancelled) then return '❌' end
    if Joqer.Jobs.Flag(b.refused) then return '🚫' end
    return '⏳'
end

local function jobName(jobId)
    if not jobId then return nil end
    local job = Joqer.Jobs.Get(jobId)
    return job and job.name or ('groupe #%d'):format(jobId)
end

local function relationType(b, charId, jobs)
    if b.to_character_id == charId then
        return Joqer.Jobs.Flag(b.paid) and 0 or 2
    end
    if b.from_character_id == charId then return 1 end
    if b.from_group_id and jobs[b.from_group_id] then return 3 end
    return nil
end

local function decorate(b, charId, jobs)
    return {
        billId = b.id,
        title = ('N°%d | $%d | %s | %s'):format(b.id, b.amount, b.reason, Joqer.Jobs.CharacterName(b.to_character_id) or '?'),
        billRelationType = relationType(b, charId, jobs),
        emoji = stateEmoji(b),
        jobId = b.from_group_id,
        jobName = jobName(b.from_group_id),
        characterIdFromName = Joqer.Jobs.CharacterName(b.from_character_id),
        characterIdToName = Joqer.Jobs.CharacterName(b.to_character_id),
        amount = b.amount,
        reason = b.reason,
        createdTimeFormatted = os.date('%d/%m/%Y %H:%M', b.created_epoch),
        cancelled = Joqer.Jobs.Flag(b.cancelled),
        refused = Joqer.Jobs.Flag(b.refused),
        paid = Joqer.Jobs.Flag(b.paid)
    }
end

local function getBill(id)
    id = tonumber(id)
    return id and MySQL.single.await('SELECT * FROM `joqer_bills` WHERE `id` = ?', { id })
end

local function jobFilter(jobs)
    local ids = {}
    for id in pairs(jobs) do ids[#ids + 1] = id end
    if #ids == 0 then return '0', {} end
    return '`from_group_id` IN (' .. ('?,'):rep(#ids):sub(1, -2) .. ')', ids
end

Joqer.RegisterCallback('joqer:jobs:getBills', function(src, searchedTerm)
    local charId = Joqer.Jobs.CharId(src)
    if not charId then return {} end
    local jobs = Joqer.Jobs.JobsWith(charId, 'knowledge.createbill')
    local filter, params = jobFilter(jobs)
    local args = { charId, charId }
    for _, id in ipairs(params) do args[#args + 1] = id end
    args[#args + 1] = os.time() - Config.Bills.RecentKeep
    local rows = MySQL.query.await(('SELECT * FROM `joqer_bills` WHERE `hidden` = 0 AND (`to_character_id` = ? OR `from_character_id` = ? OR %s) AND ((`paid` = 0 AND `cancelled` = 0 AND `refused` = 0) OR COALESCE(`paid_at`, `created_epoch`) >= ?) ORDER BY `id` DESC LIMIT 400'):format(filter), args) or {}
    local needle = type(searchedTerm) == 'string' and searchedTerm ~= '' and searchedTerm:lower() or nil
    local out = {}
    for _, b in ipairs(rows) do
        local bill = decorate(b, charId, jobs)
        if bill.billRelationType and (not needle or (bill.title .. ' ' .. bill.reason .. ' ' .. bill.billId):lower():find(needle, 1, true)) then
            out[#out + 1] = bill
        end
    end
    return out
end)

Joqer.RegisterCallback('joqer:jobs:getBill', function(src, billId)
    local charId = Joqer.Jobs.CharId(src)
    local b = charId and getBill(billId)
    if not b then return nil end
    local bill = decorate(b, charId, Joqer.Jobs.JobsWith(charId, 'knowledge.createbill'))
    if not bill.billRelationType then return nil end
    bill.canPay = isActive(b) and b.to_character_id == charId
    bill.canCancel = isActive(b) and (b.from_character_id == charId or (b.from_group_id ~= nil and Joqer.Jobs.HasPermission(b.from_group_id, charId, 'knowledge.createbill')) or Joqer.HasGroup(src, 'admin'))
    return bill
end)

function Joqer.Jobs.InsertBill(fromCharId, groupId, toCharId, amount, reason, mandatory)
    amount = toAmount(amount)
    if not amount then return nil end
    local id = MySQL.insert.await('INSERT INTO `joqer_bills` (`from_character_id`, `from_group_id`, `to_character_id`, `amount`, `reason`, `created_epoch`, `mandatory`) VALUES (?, ?, ?, ?, ?, ?, ?)', { fromCharId, groupId, toCharId, amount, reason:sub(1, 64), os.time(), mandatory and 1 or 0 })
    local target = id and Joqer.Jobs.SourceOf(toCharId)
    if target then
        TriggerClientEvent('joqer:jobs:showBill', target, { billId = id, amount = amount, from = jobName(groupId) or Joqer.Jobs.CharacterName(fromCharId) or '?' })
    end
    return id
end

local function createBill(src, jobId, target, amount, reason)
    local charId = Joqer.Jobs.CharId(src)
    if not charId then return false end
    local now = os.clock()
    if LastCreate[src] and now - LastCreate[src] < 2.0 then
        Joqer.Notify(src, 'trop rapide, réessaie dans un instant')
        return false
    end
    LastCreate[src] = now
    amount = toAmount(amount)
    if not amount then
        Joqer.Notify(src, 'montant de facture invalide')
        return false
    end
    reason = tostring(reason or ''):sub(1, Config.Bills.ReasonMaxLength)
    if reason == '' then
        Joqer.Notify(src, 'raison de facture manquante')
        return false
    end
    jobId = tonumber(jobId)
    if jobId and not Joqer.Jobs.HasPermission(jobId, charId, 'knowledge.createbill') then return false end
    target = tonumber(target)
    local targetCharId = target and Joqer.Jobs.CharId(target)
    if not targetCharId then
        Joqer.Notify(src, 'cible de facture invalide')
        return false
    end
    if targetCharId == charId then
        Joqer.Notify(src, 'impossible de se facturer soi-même')
        return false
    end
    local distance = #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target)))
    if distance > Config.BillDistance + 2.0 then
        Joqer.Notify(src, '~r~Aucun joueur proche')
        return false
    end
    local id = Joqer.Jobs.InsertBill(charId, jobId, targetCharId, amount, reason)
    if not id then
        Joqer.Notify(src, 'création de facture impossible')
        return false
    end
    Joqer.Log('jobs', '%d : facture #%d créée (entreprise=%s, perso #%d, $%d, raison=%s)', src, id, tostring(jobId), targetCharId, amount, reason)
    Joqer.Notify(src, ('facture N°%d créée ($%d)'):format(id, amount))
    return true
end

Joqer.RegisterCallback('joqer:jobs:createBill', createBill)

local function creditDestination(b, payerIban)
    local account = Joqer.Banque.BillDestination(b)
    local balance = account and Joqer.Banque.Credit(account.id, b.amount)
    if balance then
        Joqer.Banque.AddTransaction(account.id, 'bill_in', b.amount, balance, payerIban, 'facture #' .. b.id)
    end
    local issuer = Joqer.Jobs.SourceOf(b.from_character_id)
    if issuer then
        Joqer.Notify(issuer, ('facture N°%d payée : +$%d'):format(b.id, b.amount))
    end
end

Joqer.RegisterCallback('joqer:jobs:payBill', function(src, billId, account)
    local charId = Joqer.Jobs.CharId(src)
    if not charId or (account ~= 'cash' and account ~= 'bank') then return false end
    local b = getBill(billId)
    if not b then
        Joqer.Notify(src, 'facture introuvable')
        return false
    end
    if not isActive(b) then
        Joqer.Notify(src, 'cette facture n\'est plus payable')
        return false
    end
    if b.to_character_id ~= charId or Paying[b.id] then return false end
    Paying[b.id] = true
    local payerIban
    if account == 'bank' then
        payerIban = Joqer.Banque.PayBill(charId, b)
        if not payerIban then
            Paying[b.id] = nil
            Joqer.Notify(src, 'solde insuffisant')
            return false
        end
    elseif not Joqer.RemoveMoney(src, account, b.amount) then
        Paying[b.id] = nil
        Joqer.Notify(src, 'liquide insuffisant')
        return false
    end
    MySQL.update.await('UPDATE `joqer_bills` SET `paid` = 1, `paid_at` = ? WHERE `id` = ?', { os.time(), b.id })
    creditDestination(b, payerIban)
    Paying[b.id] = nil
    Joqer.Notify(src, ('facture N°%d payée : -$%d'):format(b.id, b.amount))
    Joqer.Log('jobs', '%d : facture #%d payée (%s)', src, b.id, account == 'cash' and 'liquide' or 'compte')
    return true
end)

Joqer.RegisterCallback('joqer:jobs:refuseBill', function(src, billId)
    local charId = Joqer.Jobs.CharId(src)
    local b = charId and getBill(billId)
    if not b or not isActive(b) or b.to_character_id ~= charId or Paying[b.id] then return false end
    if Joqer.Jobs.Flag(b.mandatory) then
        Joqer.Notify(src, 'une amende ne se refuse pas : elle reste dans vos factures')
        return false
    end
    MySQL.update.await('UPDATE `joqer_bills` SET `refused` = 1 WHERE `id` = ?', { b.id })
    Joqer.Notify(src, ('facture N°%d refusée'):format(b.id))
    local issuer = Joqer.Jobs.SourceOf(b.from_character_id)
    if issuer then
        Joqer.Notify(issuer, ('facture N°%d refusée par %s'):format(b.id, Joqer.Jobs.CharacterName(charId) or '?'))
    end
    Joqer.Log('jobs', '%d : facture #%d refusée', src, b.id)
    return true
end)

Joqer.RegisterCallback('joqer:jobs:cancelBill', function(src, billId)
    local charId = Joqer.Jobs.CharId(src)
    local b = charId and getBill(billId)
    if not b or not isActive(b) or Paying[b.id] then return false end
    local issuer = b.from_character_id == charId
        or (b.from_group_id ~= nil and Joqer.Jobs.HasPermission(b.from_group_id, charId, 'knowledge.createbill'))
        or Joqer.HasGroup(src, 'admin')
    if not issuer then return false end
    MySQL.update.await('UPDATE `joqer_bills` SET `cancelled` = 1 WHERE `id` = ?', { b.id })
    Joqer.Notify(src, ('facture N°%d annulée'):format(b.id))
    local payer = Joqer.Jobs.SourceOf(b.to_character_id)
    if payer then
        Joqer.Notify(payer, ('la facture N°%d a été annulée'):format(b.id))
    end
    Joqer.Log('jobs', '%d : facture #%d annulée', src, b.id)
    return true
end)

Joqer.RegisterCallback('joqer:jobs:searchBills', function(src, filters)
    local charId = Joqer.Jobs.CharId(src)
    if not charId then return nil end
    filters = type(filters) == 'table' and filters or {}
    local staff = Joqer.HasGroup(src, 'admin')
    local jobs = Joqer.Jobs.JobsWith(charId, 'knowledge.createbill')
    local rows
    if staff or next(jobs) then
        rows = MySQL.query.await('SELECT * FROM `joqer_bills`') or {}
    else
        rows = MySQL.query.await('SELECT * FROM `joqer_bills` WHERE `to_character_id` = ? OR `from_character_id` = ?', { charId, charId }) or {}
    end
    local fJob = tonumber(filters.jobId)
    local fReason = type(filters.reason) == 'string' and filters.reason:lower() or nil
    local fFrom, fTo = tonumber(filters.characterIdFrom), tonumber(filters.characterIdTo)
    local minEpoch, fDay, fMonth, fYear
    if filters.filterIndex == 2 then
        local since = tonumber(filters.since)
        if since then minEpoch = os.time() - since end
    else
        fDay, fMonth, fYear = tonumber(filters.day), tonumber(filters.month), tonumber(filters.year)
    end
    local count, total = 0, 0
    for _, b in ipairs(rows) do
        local keep = staff or b.from_character_id == charId or (b.from_group_id ~= nil and jobs[b.from_group_id] == true)
        if keep and fJob then keep = b.from_group_id == fJob end
        if keep and fReason then keep = b.reason:lower():find(fReason, 1, true) ~= nil end
        if keep and fFrom then keep = b.from_character_id == fFrom end
        if keep and fTo then keep = b.to_character_id == fTo end
        if keep and minEpoch then keep = b.created_epoch >= minEpoch end
        if keep and (fDay or fMonth or fYear) then
            local date = os.date('*t', b.created_epoch)
            keep = (not fDay or date.day == fDay) and (not fMonth or date.month == fMonth) and (not fYear or date.year == fYear)
        end
        if keep then
            count = count + 1
            total = total + b.amount
        end
    end
    return { count = count, total = total }
end)

AddEventHandler('playerDropped', function()
    LastCreate[source] = nil
end)
