Joqer.Admin = Joqer.Admin or {}

local Config = JoqerConfig.Banque
local ARROW = '→→→'
local TITLE = 'Admin'
local NONE = 'Aucun(e)'
local COPY_TEXT = '8302d470e5380c8f081891ccdf02efd4f018d4fe7a6720d08340d51d6e65df12'
local CLIPBOARD_FOCUS = '1422c920c0043b1d0c376875268287869ba03a5cd1b6f55677fc1db6b4fbacee'
local CARD_ITEMS = { Config.CardItem, Config.PublicCardItem, Config.BusinessCardItem }

local form = { bankType = 1, perso = 1 }
local lastExport = 0

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function info(name, value, description, onSelect)
    return { type = 'button', name = name, description = description, rightLabel = value ~= nil and tostring(value) or nil, onSelect = onSelect }
end

local function groupDigits(value)
    local sign, digits, rest = tostring(math.floor(value)):match('^([^%d]*%d)(%d*)(.-)$')
    return sign .. digits:reverse():gsub('(%d%d%d)', '%1 '):reverse() .. rest
end

local function isOwner()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner
end

local function confirm(title, description, cancelled)
    if Joqer.Prompt({ title = title, description = description }) == 2 then return true end
    Joqer.Notify(cancelled)
    return false
end

local function labelOf(list, key)
    for _, entry in ipairs(list) do
        if entry.key == key then return entry.label end
    end
    return nil
end

local function labels(list)
    local out = {}
    for index, entry in ipairs(list) do out[index] = entry.label end
    return out
end

local function copy(text)
    Joqer.SendNUI(COPY_TEXT, text)
end

Joqer.RegisterNUI(CLIPBOARD_FOCUS, function(data)
    Joqer.SetFocus('clipboard', data.focus == true, data.cursor == true)
    return true
end)

local function export(callback)
    if GetGameTimer() - lastExport < 1000 then return Joqer.Notify('~r~Vous faites ça trop vite !') end
    lastExport = GetGameTimer()
    copy(Joqer.TriggerCallback(callback) or '')
    Joqer.Notify('Copié dans le presse-papiers')
end

local function act(action, accountId, ...)
    return Joqer.TriggerCallback('joqer:banque:admin:action', action, accountId, ...) == true
end

local function closestPlayer()
    local here = GetEntityCoords(PlayerPedId())
    local best, bestDistance = nil, 3.0
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local distance = #(GetEntityCoords(GetPlayerPed(player)) - here)
            if distance <= bestDistance then best, bestDistance = player, distance end
        end
    end
    return best and GetPlayerServerId(best)
end

local manageMenu

local function transactionsMenu(parent, accountId)
    local menu = { title = TITLE, subtitle = 'Liste des transactions', parent = parent }
    local page, transactions, lastLoad = 0, {}, 0
    local function build()
        table.sort(transactions, function(a, b) return a.historyId > b.historyId end)
        local items = {}
        for _, tx in ipairs(transactions) do
            local text = ('Raison: %s\nCompte: %s -> %s\nDate: %s\nMontant: %s%s\n'):format(tx.reason or '?', tostring(tx.accountIdFrom or '?'), tostring(tx.accountIdTo or '?'), tx.formattedDate, tx.moneySign, tostring(tx.value))
            items[#items + 1] = { type = 'button', name = tx.formattedDate, description = text, rightLabel = tx.type }
        end
        items[#items + 1] = { type = 'button', name = ('Charger la suite (Page %d)'):format(page + 1), onSelect = async(function()
            if GetGameTimer() - lastLoad < 4000 then return end
            lastLoad = GetGameTimer()
            local more = Joqer.TriggerCallback('joqer:banque:admin:history', accountId, page) or {}
            page = page + 1
            if #more == 0 then return Joqer.Notify('~r~Rien à charger de plus') end
            for _, tx in ipairs(more) do transactions[#transactions + 1] = tx end
            menu.items = build()
            Joqer.RefreshMenu()
        end) }
        items[#items + 1] = { type = 'button', name = 'Copier les transactions de la page (csv)', onSelect = function()
            local csv = 'Raison;Compte;Date;Montant;Carte;Initiateur\n'
            for _, tx in ipairs(transactions) do
                csv = csv .. ('%s;%s -> %s;%s;%s%s;?;?\n'):format(tx.reason or '?', tostring(tx.accountIdFrom or '?'), tostring(tx.accountIdTo or '?'), tx.formattedDate, tx.moneySign, tostring(tx.value))
            end
            copy(csv)
            Joqer.Notify('~g~Copié')
        end }
        return items
    end
    menu.items = build()
    return menu
end

manageMenu = function(parent, accountId)
    local menu = { title = TITLE, subtitle = 'Gestion d\'un compte', parent = parent, items = {} }
    local function reload()
        local accounts = Joqer.TriggerCallback('joqer:banque:admin:search', accountId) or {}
        local data = accounts[1]
        if not data then
            menu.items = { { type = 'button', name = 'Compte sélectionné inexistant...', locked = true } }
            Joqer.RefreshMenu()
            return
        end
        local function run(action, ...)
            if act(action, data.accountId, ...) then reload() end
        end
        local function later()
            Wait(250)
            reload()
        end
        local function ask(title, action, transform)
            return async(function()
                local value = Joqer.Input(title)
                if value == nil then return end
                run(action, transform and transform(value) or value)
            end)
        end
        local function holder(title, short, long, action)
            return async(function()
                local value = Joqer.Input(title)
                if value == nil then return end
                if #value < 3 then return Joqer.Notify(short) end
                if #value > 20 then return Joqer.Notify(long) end
                run(action, value)
            end)
        end
        local function balance(action, sign)
            return async(function()
                local amount = tonumber(Joqer.Input('Entrez le montant'))
                if not amount then return end
                local reason = Joqer.Input('Entrez un raison')
                if reason == nil then return end
                run(action, math.floor(amount) * sign, reason)
            end)
        end
        local items = {
            { type = 'subtitle', name = 'Informations' },
            info('Id du compte', data.accountId),
            info('Nom', data.lastName or NONE),
            info('Prénom', data.firstName or NONE),
            info('Banque', Config.BankTypes[data.bankType]),
            info('Devise', labelOf(Config.MoneyTypes, data.moneyType)),
            info('Type de compte', labelOf(Config.AccountTypes, data.accountType)),
            info('IBAN', data.iban, nil, async(function()
                local value = Joqer.Input('Entrez un IBAN')
                if value == nil then return end
                TriggerServerEvent('joqer:banque:setIban', data.accountId, value, true)
                later()
            end)),
            info('Personnage lié', data.characterId or NONE, nil, ask('Entrez un id de perso', 'setOwner', tonumber)),
            info('Groupe lié', data.groupId or NONE, nil, ask('Entrez un id de groupe', 'setGroup', tonumber)),
            info('Argent sur le compte', data.value),
            info('Découvert autorisé', data.overdraft),
            info('Code PIN', data.pincode)
        }
        local function add(item) items[#items + 1] = item end
        add({ type = 'subtitle', name = 'Actions' })
        add({ type = 'button', name = 'Ouvrir en mode ATM', rightLabel = ARROW, onSelect = function()
            TriggerServerEvent('joqer:banque:openAtm', data.accountId)
        end })
        add({ type = 'button', name = 'Transfère vers un compte (IBAN)', rightLabel = ARROW, onSelect = async(function()
            local iban = Joqer.Input('Entrez un iban')
            if iban == nil then return end
            local amount = Joqer.Input('Montant')
            if amount == nil then return end
            TriggerServerEvent('joqer:banque:transfer', data.accountId, iban, amount)
            later()
        end) })
        add({ type = 'button', name = 'Voir les transactions', rightLabel = ARROW, submenu = function()
            return transactionsMenu(menu, data.accountId)
        end })
        add(Joqer.Admin.WebhookItem('argent'))
        add(info('Changer le nom', data.lastName or NONE, nil, holder('Nom', '~r~Nom trop court...', '~r~Nom trop long...', 'setHolderLastname')))
        add(info('Changer le Prénom', data.firstName or NONE, nil, holder('Prénom', '~r~Prénom trop court...', '~r~Prénom trop long...', 'setHolderFirstname')))
        add({ type = 'checkbox', name = (data.locked and 'Déverrouiller' or 'Verrouilller') .. ' le compte', description = data.locked and ('Depuis le : ' .. data.lockedFormatted .. '\n\nPour : ' .. data.lockedReason) or '', checked = data.locked, onChange = async(function()
            run('toggleLock')
        end) })
        add({ type = 'button', name = 'Définir l\'argent', rightLabel = ARROW, onSelect = balance('setBalance', 1) })
        add({ type = 'button', name = 'Ajouter de l\'argent', rightLabel = ARROW, onSelect = balance('adjust', 1) })
        add({ type = 'button', name = 'Retirer de l\'argent', rightLabel = ARROW, onSelect = balance('adjust', -1) })
        add({ type = 'button', name = 'Définir le découvert autorisé', rightLabel = ARROW, onSelect = ask('Entrez le nouveau découvert autorisé', 'setOverdraft', tonumber) })
        add({ type = 'button', name = 'Changer le code pin', rightLabel = ARROW, onSelect = async(function()
            local pin = Joqer.Input('Entrez un nouveau PIN')
            if pin == nil then return end
            TriggerServerEvent('joqer:banque:changePin', data.accountId, pin, true)
            later()
        end) })
        add({ type = 'button', name = 'Changer d\'IBAN', rightLabel = ARROW, onSelect = async(function()
            local value = Joqer.Input('Entrez la réf')
            if value == nil then return end
            TriggerServerEvent('joqer:banque:setIban', data.accountId, value, true)
            later()
        end) })
        local cardNames = {}
        for index, item in ipairs(CARD_ITEMS) do
            local def = JoqerConfig.Items[item]
            cardNames[index] = def and def.label or '???'
        end
        add({ type = 'list', name = 'Obtenir une carte bancaire', options = cardNames, index = form.keyType or 1, onChange = function(_, index)
            form.keyType = index
        end, onSelect = function(item)
            TriggerServerEvent('joqer:banque:requestCard', data.accountId, CARD_ITEMS[item.index or 1], true)
        end })
        add({ type = 'button', name = 'Supprimer le compte bancaire', rightLabel = ARROW, onSelect = async(function()
            if not confirm('Compte bancaire', 'Supprimer ce compte bancaire', '~o~Suppression annulée') then return end
            if act('delete', data.accountId) then Joqer.CloseMenu() end
        end) })
        local moneyIndex, typeIndex = 1, 1
        for index, entry in ipairs(Config.MoneyTypes) do
            if entry.key == data.moneyType then moneyIndex = index end
        end
        for index, entry in ipairs(Config.AccountTypes) do
            if entry.key == data.accountType then typeIndex = index end
        end
        add({ type = 'list', name = 'Changer de devise', options = labels(Config.MoneyTypes), index = moneyIndex, onChange = async(function(_, index)
            run('setMoneyType', Config.MoneyTypes[index].key)
        end) })
        add({ type = 'list', name = 'Changer le type de compte', options = labels(Config.AccountTypes), index = typeIndex, onChange = async(function(_, index)
            run('setAccountType', Config.AccountTypes[index].key)
        end) })
        menu.items = items
        Joqer.RefreshMenu()
    end
    menu.items = { { type = 'button', name = 'Chargement...', locked = true } }
    CreateThread(reload)
    return menu
end

function Joqer.Admin.BankAccountsMenu(parent, term)
    local menu = { title = TITLE, subtitle = 'Liste des comptes bancaires', parent = parent, items = { { type = 'button', name = 'Chargement...', locked = true } } }
    CreateThread(function()
        local accounts = Joqer.TriggerCallback('joqer:banque:admin:search', term) or {}
        local items = {}
        for _, account in ipairs(accounts) do
            items[#items + 1] = { type = 'button', name = ('(%d) %s'):format(account.accountId, account.iban), rightLabel = ARROW, submenu = function()
                return manageMenu(menu, account.accountId)
            end }
        end
        if #items == 0 then items[1] = { type = 'button', name = 'Aucune donnée...', locked = true } end
        menu.items = items
        Joqer.RefreshMenu()
    end)
    return menu
end

local function massButton(title, kind, scope)
    return { type = 'button', name = title, locked = not isOwner(), onSelect = async(function()
        local value = tonumber(Joqer.Input(kind == 'percent' and 'Combien en % ?' or 'Combien'))
        if not value then return end
        if kind == 'percent' and (value > 100 or value < 0) then return end
        local reason
        if kind == 'set' then
            reason = Joqer.Input('Entrez un raison')
            if reason == nil then return end
        end
        if not confirm('Compte bancaire', 'Êtes vous sûr ?', '~o~Action annulée') then return end
        Joqer.TriggerCallback('joqer:banque:admin:mass', kind, scope, math.floor(value), reason)
    end) }
end

local function searchButton(parent, title, description, prompt, parse)
    return { type = 'button', name = title, description = description, rightLabel = '-', onSelect = async(function()
        local term = parse(Joqer.Input(prompt))
        if term == nil then return end
        Joqer.OpenMenu(Joqer.Admin.BankAccountsMenu(parent, term))
    end) }
end

local function longEnough(value)
    if value == nil or #value < 2 then
        Joqer.Notify('~r~Recherche annulée (ou trop courte)')
        return nil
    end
    return value
end

function Joqer.Admin.BanqueMenu(parent)
    local menu = { title = TITLE, subtitle = 'Comptes bancaires', parent = parent }
    local accountType = function() return Config.AccountTypes[form.perso].key end
    local typeNames = labels(Config.AccountTypes)
    menu.items = {
        searchButton(menu, 'Recherche comptes bancaires par iban', 'Chercher un comptes bancaires à partir de son iban', 'Entrez un iban', longEnough),
        searchButton(menu, 'Recherche comptes bancaires par id', 'Chercher un bankaccount à partir de son id de compte', 'Entrez un id', function(value)
            return tonumber(value)
        end),
        searchButton(menu, 'Recherche comptes bancaires par groupe', 'Chercher un bankaccount à partir de son groupe lié', 'Entrez un id', function(value)
            return tonumber(value) and { groupId = tonumber(value) } or nil
        end),
        searchButton(menu, 'Recherche comptes bancaires par nom de personnage', 'Chercher un bankaccount à partir du nom de personnage lié', 'Entrez un nom', function(value)
            value = longEnough(value)
            return value and { characterName = value } or nil
        end),
        searchButton(menu, 'Recherche comptes bancaires par characterId', 'Chercher un bankaccount à partir de son personnage lié', 'Entrez un id', function(value)
            return tonumber(value) and { characterId = tonumber(value) } or nil
        end),
        { type = 'button', name = 'Recherche comptes bancaires en négatif', rightLabel = '-', submenu = function()
            return Joqer.Admin.BankAccountsMenu(menu, { negative = true })
        end },
        { type = 'button', name = 'Obtenir les comptes négatifs', onSelect = async(function() export('joqer:banque:admin:exportNegative') end) },
        { type = 'button', name = 'Top 20 comptes les plus riches (hors groupe)', onSelect = async(function() export('joqer:banque:admin:exportRichest') end) },
        { type = 'subtitle', name = 'Création' },
        { type = 'list', name = 'Banque', options = Config.BankTypes, index = form.bankType, onChange = function(_, index) form.bankType = index end },
        { type = 'list', name = 'Compte perso (joueur proche)', options = typeNames, index = form.perso, onChange = function(_, index) form.perso = index end, onSelect = async(function()
            local target = closestPlayer()
            if not target then return Joqer.Notify('~r~Aucun joueur proche') end
            act('createNearby', nil, target, accountType(), form.bankType)
        end) },
        { type = 'list', name = 'Compte perso', options = typeNames, index = form.perso, onChange = function(_, index) form.perso = index end, onSelect = async(function()
            local charId = tonumber(Joqer.Input('Entrez un characterId'))
            if not charId or charId <= 0 then return end
            act('create', nil, charId, nil, accountType(), form.bankType)
        end) },
        { type = 'list', name = 'Compte de groupe', options = typeNames, index = form.perso, onChange = function(_, index) form.perso = index end, onSelect = async(function()
            local groupId = tonumber(Joqer.Input('Entrez un groupId'))
            if not groupId or groupId <= 0 then return end
            act('create', nil, nil, groupId, accountType(), form.bankType)
        end) },
        { type = 'subtitle', name = 'Actions (DANGEREUX)' },
        massButton('Ajouter de l\'argent à tous', 'add'),
        massButton('Ajouter de l\'argent aux joueurs', 'add', 'players'),
        massButton('Ajouter de l\'argent aux groupes', 'add', 'groups'),
        massButton('Retirer de l\'argent à tous', 'remove'),
        massButton('Retirer de l\'argent aux joueurs', 'remove', 'players'),
        massButton('Retirer de l\'argent aux groupes', 'remove', 'groups'),
        massButton('Retirer un % de l\'argent à tous', 'percent'),
        massButton('Retirer de l\'argent % aux joueurs', 'percent', 'players'),
        massButton('Retirer de l\'argent % aux groupes', 'percent', 'groups'),
        massButton('Définir l\'argent de tous', 'set'),
        massButton('Définir l\'argent des comptes joueurs', 'set', 'players'),
        massButton('Définir l\'argent des groupes', 'set', 'groups')
    }
    local stats = Joqer.TriggerCallback('joqer:banque:admin:stats')
    if stats then
        local items = menu.items
        items[#items + 1] = { type = 'subtitle', name = 'Infos générales' }
        items[#items + 1] = info('Nombre total de comptes', stats.number, 'Nombre de comptes bancaire existant sur le serveur entier')
        items[#items + 1] = info('Total en banque', groupDigits(stats.total) .. '$')
        items[#items + 1] = info('Total compte joueur', groupDigits(stats.totalPlayers) .. '$')
        items[#items + 1] = info('Total compte groupes', groupDigits(stats.totalGroups) .. '$')
        items[#items + 1] = info('Dette totale', groupDigits(stats.debt) .. '$')
        items[#items + 1] = info('Moyenne', groupDigits(stats.avg) .. '$')
    end
    return menu
end
