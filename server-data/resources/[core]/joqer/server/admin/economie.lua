local MAX_MONEY = 1000000000
local REFERENCE_MAX_LENGTH = 128
local REASON_MAX_LENGTH = 64

local SCHEMA = [[CREATE TABLE IF NOT EXISTS `joqer_number_vars` (
    `name` VARCHAR(128) NOT NULL,
    `value` DOUBLE NOT NULL,
    PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

local NumberVars = {}

local function allowed(src, group, what)
    if Joqer.HasGroup(src, group) then return true end
    local player = Joqer.GetPlayer(src)
    Joqer.Log('economie', '%d : %s refusé (rang %s)', src, what, player and player.group or '?')
    return false
end

local function toMoney(value, min)
    value = tonumber(value)
    if not value then return nil end
    value = math.floor(value)
    if value < min or value > MAX_MONEY then return nil end
    return value
end

local function sourceOf(charId)
    local player = charId and Joqer.GetPlayerByCharId(charId)
    return player and player.source
end

local function onlineCharacters()
    local out = {}
    for src, player in pairs(Joqer.GetPlayers()) do
        if player.character then out[player.character.id] = src end
    end
    return out
end

local function isKnownVar(reference)
    if reference == 'hairdresser' or reference == 'makeup' then return true end
    if type(reference) ~= 'string' or #reference > REFERENCE_MAX_LENGTH then return false end
    local category, rest = reference:match('^clothes%.f?e?male%.(%l+)%.(.+)$')
    return category ~= nil and JoqerConfig.Joueur.Shops.ClothesPrices[category] ~= nil
        and (rest == 'default' or rest:match('^%d+%.%d+$') ~= nil)
end

Joqer.OnDatabaseReady(function()
    MySQL.query.await(SCHEMA)
    for _, row in ipairs(MySQL.query.await('SELECT `name`, `value` FROM `joqer_number_vars`') or {}) do
        NumberVars[row.name] = row.value
    end
end)

Joqer.RegisterCallback('joqer:economie:numberVars', function(src)
    if not allowed(src, 'admin', 'liste des variables numériques') then return {} end
    local out = {}
    for reference, value in pairs(NumberVars) do
        out[#out + 1] = { reference = reference, number = value }
    end
    return out
end)

Joqer.RegisterCallback('joqer:economie:setNumberVar', function(src, reference, value)
    if not Joqer.HasGroup(src, 'admin') or not Joqer.Admin.IsStaffMode(src) then
        Joqer.Log('economie', '%d : écriture de variable refusée (%s = %s)', src, tostring(reference), tostring(value))
        Joqer.Notify(src, 'modification refusée : rang insuffisant ou service staff non activé')
        return false
    end
    if type(reference) ~= 'string' or reference == '' or #reference > REFERENCE_MAX_LENGTH then return false end
    if value ~= nil and not isKnownVar(reference) then
        Joqer.Notify(src, '~r~Référence inconnue : ce prix n\'est utilisé par aucun script.')
        return false
    end
    if value ~= nil then
        value = toMoney(value, 0)
        if not value then
            Joqer.Notify(src, '~r~Prix invalide.')
            return false
        end
    end
    NumberVars[reference] = value
    if value then
        MySQL.query.await('INSERT INTO `joqer_number_vars` (`name`, `value`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `value` = VALUES(`value`)', { reference, value })
    else
        MySQL.query.await('DELETE FROM `joqer_number_vars` WHERE `name` = ?', { reference })
    end
    Joqer.Log('economie', '%d : variable %s = %s', src, reference, tostring(value))
    return true
end)

local function flag(value)
    return value == true or value == 1
end

local function isActive(b)
    return not (flag(b.paid) or flag(b.refused) or flag(b.cancelled))
end

local function stateEmoji(b)
    if flag(b.paid) then return '✅' end
    if flag(b.cancelled) then return '❌' end
    if flag(b.refused) then return '🚫' end
    return '⏳'
end

local function groupName(groupId)
    local g = groupId and Joqer.Groupes.Get(groupId)
    return g and g.name or nil
end

local function decorate(b)
    return {
        billId = b.id,
        emoji = stateEmoji(b),
        groupId = b.from_group_id,
        groupIdName = groupName(b.from_group_id),
        characterIdFrom = b.from_character_id,
        characterIdFromName = b.from_character_id and Joqer.Jobs.CharacterName(b.from_character_id),
        characterIdTo = b.to_character_id,
        characterIdToName = Joqer.Jobs.CharacterName(b.to_character_id),
        amount = b.amount,
        reason = b.reason,
        createdTimeFormatted = os.date('%d/%m/%Y %H:%M', b.created_epoch),
        cancelled = flag(b.cancelled),
        refused = flag(b.refused),
        paid = flag(b.paid),
        hidden = flag(b.hidden)
    }
end

Joqer.RegisterCallback('joqer:economie:bills', function(src)
    if not allowed(src, 'admin', 'liste des factures') then return nil end
    local bills = {}
    local stats = { total = 0, unpaid = 0, refused = 0, paid = 0, cancelled = 0, paidPrice = 0, unpaidPrice = 0 }
    for _, b in ipairs(MySQL.query.await('SELECT * FROM `joqer_bills` ORDER BY `id`') or {}) do
        bills[#bills + 1] = decorate(b)
        stats.total = stats.total + 1
        if flag(b.paid) then
            stats.paid = stats.paid + 1
            stats.paidPrice = stats.paidPrice + b.amount
        elseif flag(b.cancelled) then
            stats.cancelled = stats.cancelled + 1
        elseif flag(b.refused) then
            stats.refused = stats.refused + 1
        else
            stats.unpaid = stats.unpaid + 1
            stats.unpaidPrice = stats.unpaidPrice + b.amount
        end
    end
    return { bills = bills, stats = stats }
end)

local function adminBill(src, billId, label)
    if not allowed(src, 'admin', 'action admin factures (' .. label .. ')') then return nil end
    billId = tonumber(billId)
    local b = billId and MySQL.single.await('SELECT * FROM `joqer_bills` WHERE `id` = ?', { billId })
    if not b then
        Joqer.Notify(src, 'facture introuvable')
        return nil
    end
    Joqer.Log('economie', '%d : admin factures %s #%d', src, label, b.id)
    return b
end

local function credit(b, payerIban)
    local account = Joqer.Banque.BillDestination(b)
    local balance = account and Joqer.Banque.Credit(account.id, b.amount)
    if balance then
        Joqer.Banque.AddTransaction(account.id, 'bill_in', b.amount, balance, payerIban, 'facture #' .. b.id .. ' (forcee)')
    end
    local issuer = sourceOf(b.from_character_id)
    if issuer then Joqer.Notify(issuer, ('facture N°%d payée : +$%d'):format(b.id, b.amount)) end
end

local function forcePayment(b)
    local payerIban = Joqer.Banque.PayBill(b.to_character_id, b)
    if not payerIban then return false end
    MySQL.update.await('UPDATE `joqer_bills` SET `paid` = 1, `paid_at` = ? WHERE `id` = ?', { os.time(), b.id })
    credit(b, payerIban)
    local payer = sourceOf(b.to_character_id)
    if payer then Joqer.Notify(payer, ('facture N°%d prélevée d\'office : -$%d'):format(b.id, b.amount)) end
    return true
end

Joqer.RegisterCallback('joqer:economie:cancelBill', function(src, billId)
    local b = adminBill(src, billId, 'annulation forcée')
    if not b then return false end
    MySQL.update.await('UPDATE `joqer_bills` SET `cancelled` = 1 WHERE `id` = ?', { b.id })
    Joqer.Notify(src, ('facture N°%d annulée (admin)'):format(b.id))
    return true
end)

Joqer.RegisterCallback('joqer:economie:hideBill', function(src, billId)
    local b = adminBill(src, billId, 'masquée ou montrée')
    if not b then return false end
    MySQL.update.await('UPDATE `joqer_bills` SET `hidden` = 1 - `hidden` WHERE `id` = ?', { b.id })
    Joqer.Notify(src, ('facture N°%d %s dans les menus des joueurs'):format(b.id, flag(b.hidden) and 'de nouveau visible' or 'cachée'))
    return true
end)

Joqer.RegisterCallback('joqer:economie:billReceipt', function(src, billId)
    local b = adminBill(src, billId, 'justificatif')
    if not b then return false end
    local info = decorate(b)
    local text = ('Facture N°%d du %s - %s vers %s - %d$ - %s - %s'):format(b.id, info.createdTimeFormatted, info.groupIdName or info.characterIdFromName or 'Inconnu', info.characterIdToName or 'Inconnu', b.amount, b.reason,
        info.paid and 'payée' or info.cancelled and 'annulée' or info.refused and 'refusée' or 'en attente')
    if not Joqer.Inventaire.AddItem(src, 'justificatif', 1, { texte = text }) then
        Joqer.Notify(src, '~r~Votre sac est plein.')
        return false
    end
    Joqer.Notify(src, 'Justificatif ajouté à votre sac.')
    return true
end)

Joqer.RegisterCallback('joqer:economie:markBillPaid', function(src, billId)
    local b = adminBill(src, billId, 'marquée payée')
    if not b then return false end
    MySQL.update.await('UPDATE `joqer_bills` SET `paid` = 1, `paid_at` = ? WHERE `id` = ?', { os.time(), b.id })
    Joqer.Notify(src, ('facture N°%d marquée payée (aucun argent déplacé)'):format(b.id))
    return true
end)

Joqer.RegisterCallback('joqer:economie:forcePayBill', function(src, billId)
    local b = adminBill(src, billId, 'paiement forcé')
    if not b then return false end
    if not isActive(b) then
        Joqer.Notify(src, 'facture déjà soldée')
        return false
    end
    if not forcePayment(b) then
        Joqer.Notify(src, 'cible insolvable : paiement forcé impossible')
        return false
    end
    Joqer.Notify(src, ('facture N°%d : paiement forcé de $%d'):format(b.id, b.amount))
    return true
end)

Joqer.RegisterCallback('joqer:economie:forcePayAllBills', function(src)
    if not allowed(src, 'owner', 'paiement forcé de toutes les factures') then return false end
    local paid, failed = 0, 0
    for _, b in ipairs(MySQL.query.await('SELECT * FROM `joqer_bills` WHERE `paid` = 0 AND `refused` = 0 AND `cancelled` = 0') or {}) do
        if forcePayment(b) then
            paid = paid + 1
        else
            failed = failed + 1
        end
    end
    Joqer.Notify(src, ('paiement forcé : %d payée(s), %d insolvable(s)'):format(paid, failed))
    Joqer.Log('economie', '%d : paiement forcé de toutes les factures -> %d payées, %d insolvables', src, paid, failed)
    return true
end)

Joqer.RegisterCallback('joqer:economie:billEveryone', function(src, groupId, amount, reason)
    if not allowed(src, 'owner', 'facture pour tous') then return false end
    amount = toMoney(amount, 1)
    if not amount or amount > JoqerConfig.Jobs.Bills.MaxAmount then
        Joqer.Notify(src, 'montant invalide')
        return false
    end
    local g = Joqer.Groupes.Get(tonumber(groupId))
    if not g then
        Joqer.Notify(src, 'compte cible introuvable')
        return false
    end
    reason = tostring(reason or ''):sub(1, REASON_MAX_LENGTH)
    local now, created = os.time(), 0
    for charId, target in pairs(onlineCharacters()) do
        local id = MySQL.insert.await('INSERT INTO `joqer_bills` (`from_group_id`, `to_character_id`, `amount`, `reason`, `created_epoch`) VALUES (?, ?, ?, ?, ?)', { g.id, charId, amount, reason, now })
        if id then
            created = created + 1
            TriggerClientEvent('joqer:jobs:showBill', target, { billId = id, amount = amount, from = g.name })
        end
    end
    if created == 0 then
        Joqer.Notify(src, 'aucune facture créée : aucun joueur à facturer')
        return false
    end
    Joqer.Notify(src, ('%d facture(s) admin de $%d créée(s) vers le compte %d'):format(created, amount, g.id))
    Joqer.Log('economie', '%d : facture admin pour tous -> %d facture(s) de $%d, groupe bénéficiaire #%d', src, created, amount, g.id)
    return true
end)
