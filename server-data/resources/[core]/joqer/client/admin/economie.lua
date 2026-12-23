Joqer.Admin = Joqer.Admin or {}

local ARROW = '→→→'
local TITLE = 'Admin'
local MAX_BILLS = 30
local NUMBER_VAR_CATEGORIES = {
    { 'clothes.', 'Prix de vêtement' },
    { 'hairdresser', 'Prix du coiffeur' },
    { 'makeup', 'Prix du maquillage' }
}
local NUMBER_VAR_HELP = 'Références acceptées : hairdresser, makeup, clothes.male.jackets.default ou clothes.female.pants.12.0'

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function subtitle(name)
    return { type = 'subtitle', name = name }
end

local function info(name, value, description)
    return { type = 'button', name = name, description = description, rightLabel = tostring(value) }
end

local function display(name, checked)
    return { type = 'checkbox', name = name, checked = checked, onChange = function(item) item.checked = checked end }
end

local function isOwner()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner
end

local function groupDigits(value)
    local sign, digits, rest = tostring(math.floor(value)):match('^([^%d]*%d)(%d*)(.-)$')
    return sign .. digits:reverse():gsub('(%d%d%d)', '%1 '):reverse() .. rest
end

local function confirm(title)
    if Joqer.Prompt({ title = title, description = 'Êtes vous sûr ?' }) == 2 then return true end
    Joqer.Notify('~o~Action annulée')
    return false
end

local function categoryOf(reference)
    for _, entry in ipairs(NUMBER_VAR_CATEGORIES) do
        if reference:sub(1, #entry[1]) == entry[1] then return entry[2] end
    end
    return 'Inconnu'
end

local function numberVarsListMenu(parent, term)
    local menu = { title = TITLE, subtitle = 'Liste des prix', parent = parent, items = {} }
    local function reload()
        local vars = Joqer.TriggerCallback('joqer:economie:numberVars') or {}
        table.sort(vars, function(a, b) return a.reference < b.reference end)
        local needle = term and term:lower()
        menu.items = {}
        for _, var in ipairs(vars) do
            if not needle or var.reference:lower():find(needle, 1, true) then
                menu.items[#menu.items + 1] = {
                    type = 'list',
                    name = var.reference,
                    description = ('%s\n%s\n%s'):format(categoryOf(var.reference), var.reference, tostring(var.number)),
                    options = { tostring(var.number), 'Supprimer' },
                    index = 1,
                    onSelect = async(function(item)
                        local value = nil
                        if item.index == 1 then
                            value = tonumber(Joqer.Input('Entrez un nouveau nombre'))
                            if not value then return end
                        end
                        Joqer.TriggerCallback('joqer:economie:setNumberVar', var.reference, value)
                        reload()
                        Joqer.RefreshMenu()
                    end)
                }
            end
        end
    end
    reload()
    return menu
end

local function numberVarsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Prix vêtements et coiffeur', parent = parent }
    menu.items = {
        { type = 'button', name = 'Liste des prix modifiés', rightLabel = ARROW, onSelect = async(function()
            Joqer.OpenMenu(numberVarsListMenu(menu))
        end) },
        { type = 'button', name = 'Rechercher un prix par référence', rightLabel = '-', onSelect = async(function()
            local term = Joqer.Input('Entrez une référence')
            if not term then return end
            Joqer.OpenMenu(numberVarsListMenu(menu, term))
        end) },
        { type = 'button', name = 'Modifier un prix', description = NUMBER_VAR_HELP, rightLabel = ARROW, onSelect = async(function()
            local reference = Joqer.Input('Entrez une référence')
            if not reference or reference == '' then return end
            local value = tonumber(Joqer.Input('Entrez un nombre'))
            if not value then return end
            Joqer.TriggerCallback('joqer:economie:setNumberVar', reference, value)
        end) }
    }
    return menu
end

local function billMenu(parent, bill)
    local menu = { title = TITLE, subtitle = 'Gestion d\'une facture', parent = parent }
    local function build()
        local items = {
            subtitle('Informations'),
            info('Id de facture', bill.billId),
            info('Etat', bill.emoji),
            info('Groupe lié', bill.groupId or 'Aucun')
        }
        if bill.groupId then items[#items + 1] = info('Nom du Groupe lié', bill.groupIdName or '') end
        items[#items + 1] = info('Créateur de facture', bill.characterIdFrom or 'Aucun')
        if bill.characterIdFrom then items[#items + 1] = info('Nom du créateur de facture', bill.characterIdFromName or '') end
        items[#items + 1] = info('Cible de la facture', bill.characterIdTo or 'Aucun')
        if bill.characterIdTo then items[#items + 1] = info('Nom du ciblé de facture', bill.characterIdToName or '') end
        items[#items + 1] = info('Compte payeur', 'Aucun')
        items[#items + 1] = info('Compte cible', 'Aucun')
        items[#items + 1] = info('Montant', bill.amount)
        items[#items + 1] = info('Raison', bill.reason)
        items[#items + 1] = info('Temps de création', bill.createdTimeFormatted)
        items[#items + 1] = info('Type de facture', 'Unique')
        items[#items + 1] = display('Masquée', bill.hidden)
        items[#items + 1] = display('Annulée', bill.cancelled)
        items[#items + 1] = display('Refusée', bill.refused)
        items[#items + 1] = display('Payée', bill.paid)
        items[#items + 1] = subtitle('Actions')
        items[#items + 1] = { type = 'button', name = 'Récupérer un justificatif', description = 'Écrit les détails de la facture sur un papier dans votre sac', rightLabel = ARROW, onSelect = async(function() Joqer.TriggerCallback('joqer:economie:billReceipt', bill.billId) end) }
        local function action(name, callback)
            return { type = 'button', name = name, onSelect = async(function()
                if not Joqer.TriggerCallback(callback, bill.billId) then return end
                local result = Joqer.TriggerCallback('joqer:economie:bills')
                for _, entry in ipairs(result and result.bills or {}) do
                    if entry.billId == bill.billId then bill = entry end
                end
                menu.items = build()
                Joqer.RefreshMenu()
            end) }
        end
        items[#items + 1] = action('Forcer l\'annulation de la facture', 'joqer:economie:cancelBill')
        items[#items + 1] = action('Marquer comme payée', 'joqer:economie:markBillPaid')
        items[#items + 1] = action(bill.hidden and 'Montrer la facture' or 'Cacher la facture', 'joqer:economie:hideBill')
        items[#items + 1] = action('Forcer le paiement par la cible', 'joqer:economie:forcePayBill')
        return items
    end
    menu.items = build()
    return menu
end

local function billsListMenu(parent, term)
    local menu = { title = TITLE, subtitle = 'Liste des factures', parent = parent, items = {} }
    local result = Joqer.TriggerCallback('joqer:economie:bills')
    local needle = type(term) == 'string' and term:lower() or nil
    local shown = 0
    for _, bill in ipairs(result and result.bills or {}) do
        local match = true
        if needle then
            match = bill.reason:lower():find(needle, 1, true) ~= nil
        elseif type(term) == 'number' then
            match = bill.billId == term
        end
        if match then
            if shown >= MAX_BILLS then
                menu.items[#menu.items + 1] = { type = 'button', name = 'Trop de données pour tout afficher', locked = true }
                break
            end
            shown = shown + 1
            menu.items[#menu.items + 1] = { type = 'button', name = ('(%d) %s'):format(bill.billId, bill.reason:upper()), rightLabel = ARROW, submenu = function()
                return billMenu(menu, bill)
            end }
        end
    end
    return menu
end

local function billsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Factures', parent = parent }
    local owner = isOwner()
    menu.items = {
        { type = 'button', name = 'Liste des factures', rightLabel = ARROW, onSelect = async(function()
            Joqer.OpenMenu(billsListMenu(menu))
        end) },
        { type = 'button', name = 'Recherche facture par raison', description = 'Chercher une facture à partir de sa raison', rightLabel = '-', onSelect = async(function()
            local term = Joqer.Input('Entrez un raison')
            if not term then return end
            Joqer.OpenMenu(billsListMenu(menu, term))
        end) },
        { type = 'button', name = 'Recherche facture par id', description = 'Chercher un bill à partir de son billId', rightLabel = '-', onSelect = async(function()
            local id = tonumber(Joqer.Input('Entrez un id'))
            if not id then return end
            Joqer.OpenMenu(billsListMenu(menu, id))
        end) },
        subtitle('Actions'),
        { type = 'button', name = 'Forcer le paiement (TOUTES)', description = 'Force le paiement de toutes les factures d\'un coup', rightLabel = ARROW, locked = not owner, onSelect = async(function()
            if not confirm('🧾 Factures') then return end
            Joqer.TriggerCallback('joqer:economie:forcePayAllBills')
        end) },
        { type = 'button', name = 'Créer une facture pour tous', rightLabel = ARROW, locked = not owner, onSelect = async(function()
            local amount = tonumber(Joqer.Input('Montant'))
            if not amount or amount <= 0 then return end
            local groupId = Joqer.Input('Compte cible')
            if not groupId then return end
            local reason = Joqer.Input('Raison')
            if not reason then return end
            if not confirm('🧾 Factures') then return end
            Joqer.TriggerCallback('joqer:economie:billEveryone', groupId, math.floor(amount), reason)
        end) }
    }
    local result = Joqer.TriggerCallback('joqer:economie:bills')
    local stats = result and result.stats or {}
    local items = menu.items
    items[#items + 1] = subtitle('Infos générales')
    items[#items + 1] = info('Nombre total de factures', groupDigits(stats.total or 0), 'Nombre de facture existante sur le serveur entier')
    items[#items + 1] = info('Nombre facture impayée', groupDigits(stats.unpaid or 0), 'Nombre de facture impayée sur le serveur entier')
    items[#items + 1] = info('Nombre facture refusé', groupDigits(stats.refused or 0), 'Nombre de facture refusée sur le serveur entier')
    items[#items + 1] = info('Nombre facture payé', groupDigits(stats.paid or 0), 'Nombre de facture payée sur le serveur entier')
    items[#items + 1] = info('Nombre facture annulé', groupDigits(stats.cancelled or 0), 'Nombre de facture annulée sur le serveur entier')
    items[#items + 1] = info('Total payé', '$' .. groupDigits(stats.paidPrice or -1), 'Valeur totale des factures payées sur le serveur entier')
    items[#items + 1] = info('Total impayé', '$' .. groupDigits(stats.unpaidPrice or -1), 'Valeur totale des factures impayées sur le serveur entier')
    return menu
end

function Joqer.Admin.EconomieMenu(parent)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Admin', parent = parent }
    menu.items = {
        { type = 'button', name = '💵 Prix vêtements et coiffeur', rightLabel = ARROW, submenu = function() return numberVarsMenu(menu) end },
        { type = 'button', name = '💲 Banque', description = 'Gestion des comptes bancaires', rightLabel = ARROW, onSelect = async(function()
            Joqer.OpenMenu(Joqer.Admin.BanqueMenu(menu))
        end) },
        { type = 'button', name = '🧾 Factures', description = 'Gestion des factures', rightLabel = ARROW, onSelect = async(function()
            Joqer.OpenMenu(billsMenu(menu))
        end) }
    }
    return menu
end
