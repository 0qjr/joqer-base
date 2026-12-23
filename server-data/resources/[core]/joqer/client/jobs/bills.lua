Joqer.Jobs = Joqer.Jobs or {}

local Config = JoqerConfig.Jobs
local ARROW = '→→→'

local bills = {}
local searchedTerm = nil
local billsMenu = nil
local draft = {}
local filters = { filterIndex = 1, sinceIndex = 1 }
local results = nil

local SINCE = { { name = 'Un jour', value = 86400 }, { name = 'Une semaine', value = 604800 } }

local function rebuild(menu, builder)
    if not menu then return end
    menu.items = builder()
    Joqer.RefreshMenu()
end

local function billingJobs()
    local list = {}
    for _, job in ipairs(Joqer.Jobs.List()) do
        if job.permissions['knowledge.createbill'] then
            list[#list + 1] = job
        end
    end
    return list
end

local function closestPlayer()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local best, bestDistance = nil, Config.BillDistance
    for _, player in ipairs(GetActivePlayers()) do
        local other = GetPlayerPed(player)
        if other ~= ped then
            local distance = #(coords - GetEntityCoords(other))
            if distance <= bestDistance then
                best, bestDistance = GetPlayerServerId(player), distance
            end
        end
    end
    return best
end

local buildBillsItems

local function fetchBills()
    bills = Joqer.TriggerCallback('joqer:jobs:getBills', searchedTerm) or {}
    rebuild(billsMenu, buildBillsItems)
end

local function payBill(billId)
    local charId = Joqer.PlayerData.character and Joqer.PlayerData.character.id or 0
    local index = Joqer.Prompt({
        title = 'Choisir le compte pour payer',
        column = true,
        buttons = {
            { text = 'Annuler', color = 'red', icon = 'cancel' },
            { text = ('En espèce ($%d)'):format(Joqer.PlayerData.money.cash or 0), color = 'black', icon = 'wallet' },
            { text = ('Compte N°%d'):format(charId), color = 'black', icon = 'card' }
        }
    })
    if index == 1 then
        Joqer.Notify('~r~Paiement annulé')
        return false
    end
    if index ~= 2 and index ~= 3 then return false end
    return Joqer.TriggerCallback('joqer:jobs:payBill', billId, index == 2 and 'cash' or 'bank') == true
end

local function billActionMenu(bill)
    local menu = { title = JoqerConfig.ServerName, subtitle = 'Facture', items = {} }
    local function info(name, value)
        return { type = 'button', name = name, rightLabel = value ~= nil and tostring(value) or nil }
    end
    local function status(name)
        return { type = 'checkbox', name = name, checked = true, onChange = function(item) item.checked = true end }
    end
    local items = {
        info('Id de facture', bill.billId),
        info('Etat', bill.emoji)
    }
    if bill.jobName then items[#items + 1] = info('Nom du Groupe lié', bill.jobName) end
    if bill.characterIdFromName then items[#items + 1] = info('Nom du créateur', bill.characterIdFromName) end
    if bill.characterIdToName then items[#items + 1] = info('Nom du ciblé', bill.characterIdToName) end
    items[#items + 1] = info('Montant', bill.amount)
    items[#items + 1] = info('Raison', bill.reason)
    items[#items + 1] = info('Temps de création', bill.createdTimeFormatted)
    items[#items + 1] = info('Type de facture', 'Unique')
    if bill.cancelled then
        items[#items + 1] = status('Annulée')
    elseif bill.refused then
        items[#items + 1] = status('Refusée')
    elseif bill.paid then
        items[#items + 1] = status('Payée')
    elseif bill.canPay then
        items[#items + 1] = { type = 'button', name = 'Payer la facture', rightLabel = ARROW, onSelect = Joqer.Jobs.Async(function()
            if payBill(bill.billId) then
                Joqer.MenuBack()
                fetchBills()
            end
        end) }
    end
    if bill.canCancel then
        items[#items + 1] = { type = 'button', name = 'Annuler la facture', rightLabel = ARROW, onSelect = Joqer.Jobs.Async(function()
            if Joqer.TriggerCallback('joqer:jobs:cancelBill', bill.billId) then
                Joqer.MenuBack()
                fetchBills()
            end
        end) }
    end
    menu.items = items
    return menu
end

local function billButton(billId, title)
    return { type = 'button', name = title, rightLabel = ARROW, onSelect = Joqer.Jobs.Async(function()
        local bill = Joqer.TriggerCallback('joqer:jobs:getBill', billId)
        if not bill or not billsMenu then return end
        local menu = billActionMenu(bill)
        menu.parent = billsMenu
        Joqer.OpenMenu(menu)
    end) }
end

local creationMenu
local calcMenu

local function buildCreationItems()
    local jobs = billingJobs()
    local options = {}
    for index, job in ipairs(jobs) do options[index] = job.name end
    if not draft.jobIndex then
        draft.jobIndex = 1
        for index, job in ipairs(jobs) do
            if Joqer.Jobs.IsOnDuty(job.jobId) then draft.jobIndex = index end
        end
    end
    return {
        { type = 'list', name = 'Facture de groupe', options = options, index = draft.jobIndex, onChange = function(_, index) draft.jobIndex = index end },
        { type = 'button', name = 'Raison', rightLabel = draft.reason or 'Aucune', onSelect = Joqer.Jobs.Async(function()
            local reason = Joqer.Input('Raison de la facture', nil, draft.reason)
            if not reason then return end
            draft.reason = reason:sub(1, Config.Bills.ReasonMaxLength)
            rebuild(creationMenu, buildCreationItems)
        end) },
        { type = 'button', name = 'Montant', rightLabel = tostring(draft.amount or 0), onSelect = Joqer.Jobs.Async(function()
            local amount = tonumber(Joqer.Input('Montant de la facture'))
            if not amount or amount <= 0 then return end
            draft.amount = math.floor(amount)
            rebuild(creationMenu, buildCreationItems)
        end) },
        { type = 'list', name = 'Cible', options = draft.target and { 'Proche de vous', 'Sélectionnée' } or { 'Proche de vous' }, index = draft.target and draft.targetIndex or 1, onChange = function(_, index) draft.targetIndex = index end },
        { type = 'button', name = 'Valider', rightLabel = ARROW, onSelect = Joqer.Jobs.Async(function()
            if not draft.amount then return Joqer.Notify('~r~Aucun montant spécifié') end
            local target = draft.target and draft.targetIndex == 2 and draft.target or closestPlayer()
            if not target then return Joqer.Notify('~r~Aucun joueur proche') end
            local job = jobs[draft.jobIndex]
            if not job then return Joqer.Notify('~r~Il est impossible de faire une facture hors d\'un groupe pour le moment') end
            if not draft.reason then return Joqer.Notify('~r~Aucune raison de facture spécifiée') end
            if draft.amount <= 0 or draft.amount > Config.Bills.MaxAmount then return Joqer.Notify('~r~Montant invalide') end
            local created = Joqer.TriggerCallback('joqer:jobs:createBill', job.jobId, target, draft.amount, draft.reason)
            if not created then return end
            draft = {}
            if creationMenu and creationMenu.parent then Joqer.MenuBack() else Joqer.CloseMenu() end
            fetchBills()
        end) }
    }
end

local function fetchResults()
    results = Joqer.TriggerCallback('joqer:jobs:searchBills', {
        jobId = filters.jobId,
        reason = filters.reason,
        characterIdFrom = filters.characterIdFrom,
        characterIdTo = filters.characterIdTo,
        filterIndex = filters.filterIndex,
        day = filters.day,
        month = filters.month,
        year = filters.year,
        since = filters.filterIndex == 2 and SINCE[filters.sinceIndex].value or nil
    })
end

local buildCalcItems

local function numberFilter(key, title, valid)
    return Joqer.Jobs.Async(function()
        local value = tonumber(Joqer.Input(title))
        filters[key] = value and (not valid or valid(value)) and math.floor(value) or nil
        fetchResults()
        rebuild(calcMenu, buildCalcItems)
    end)
end

buildCalcItems = function()
    local items = {
        { type = 'subtitle', name = 'Filtres' },
        { type = 'button', name = 'N° du groupe', rightLabel = filters.jobId and tostring(filters.jobId) or '❓', onSelect = numberFilter('jobId', 'Id groupe') },
        { type = 'button', name = 'Raison', rightLabel = filters.reason or '❓', onSelect = Joqer.Jobs.Async(function()
            filters.reason = Joqer.Input('Raison de la facture')
            fetchResults()
            rebuild(calcMenu, buildCalcItems)
        end) },
        { type = 'button', name = 'N° du personnage (Vendeur)', rightLabel = filters.characterIdFrom and tostring(filters.characterIdFrom) or '❓', onSelect = numberFilter('characterIdFrom', 'Id perso') },
        { type = 'button', name = 'N° du personnage (Acheteur)', rightLabel = filters.characterIdTo and tostring(filters.characterIdTo) or '❓', onSelect = numberFilter('characterIdTo', 'Id perso') },
        { type = 'list', name = 'Filtre de date', options = { 'Date précise', 'Depuis X temps' }, index = filters.filterIndex, onChange = Joqer.Jobs.Async(function(item)
            filters.filterIndex = item.index or 1
            filters.day, filters.month, filters.year = nil, nil, nil
            filters.sinceIndex = 1
            fetchResults()
            rebuild(calcMenu, buildCalcItems)
        end) }
    }
    if filters.filterIndex == 1 then
        items[#items + 1] = { type = 'button', name = 'Jour', rightLabel = filters.day and tostring(filters.day) or 'N/A', onSelect = numberFilter('day', 'Jour', function(v) return v > 0 and v <= 31 end) }
        items[#items + 1] = { type = 'button', name = 'Mois', rightLabel = filters.month and tostring(filters.month) or 'N/A', onSelect = numberFilter('month', 'Nombre', function(v) return v > 0 and v <= 12 end) }
        items[#items + 1] = { type = 'button', name = 'Année', rightLabel = filters.year and tostring(filters.year) or 'N/A', onSelect = numberFilter('year', 'Année', function(v) return v > 2022 end) }
    else
        local options = {}
        for index, entry in ipairs(SINCE) do options[index] = entry.name end
        items[#items + 1] = { type = 'list', name = 'Depuis', options = options, index = filters.sinceIndex, onChange = Joqer.Jobs.Async(function(item)
            filters.sinceIndex = item.index or 1
            fetchResults()
            rebuild(calcMenu, buildCalcItems)
        end) }
    end
    items[#items + 1] = { type = 'subtitle', name = 'Résultats' }
    if not results then
        items[#items + 1] = { type = 'button', name = 'Aucun résultat', locked = true }
    else
        items[#items + 1] = { type = 'button', name = 'Nombre de facture', rightLabel = tostring(results.count) }
        items[#items + 1] = { type = 'button', name = 'Total', rightLabel = ('$%d'):format(results.total) }
    end
    return items
end

local function appendBills(items, relation, jobId)
    local count = 0
    for _, bill in ipairs(bills) do
        if bill.billRelationType == relation and (jobId == nil or bill.jobId == jobId) then
            count = count + 1
            items[#items + 1] = billButton(bill.billId, bill.title)
        end
    end
    return count
end

buildBillsItems = function()
    local canCreate = #billingJobs() > 0
    local items = {
        { type = 'button', name = 'Créer une facture', rightLabel = ARROW, locked = not canCreate,
            description = not canCreate and 'Les factures sont réservées aux membres des groupes de sociétés ou services publiques' or nil,
            submenu = function()
                draft.target, draft.targetIndex = nil, nil
                creationMenu = { title = JoqerConfig.ServerName, subtitle = 'Création de facture', items = buildCreationItems(), onClose = function() creationMenu = nil end }
                return creationMenu
            end },
        { type = 'button', name = 'Faire un calcul', rightLabel = ARROW, locked = not canCreate,
            submenu = function()
                results = nil
                calcMenu = { title = JoqerConfig.ServerName, subtitle = 'Calcul de facture', items = buildCalcItems(), onClose = function() calcMenu = nil end }
                CreateThread(function()
                    fetchResults()
                    rebuild(calcMenu, buildCalcItems)
                end)
                return calcMenu
            end },
        { type = 'button', name = searchedTerm and '~r~Supprimer la recherche en cours' or '~b~Rechercher', rightLabel = searchedTerm or '🔎', onSelect = Joqer.Jobs.Async(function()
            if searchedTerm then
                searchedTerm = nil
            else
                local term = Joqer.Input('Chercher une facture')
                searchedTerm = term and term:lower() or nil
            end
            fetchBills()
        end) },
        { type = 'subtitle', name = 'Factures pour vous' }
    }
    if appendBills(items, 2) == 0 then
        items[#items + 1] = { type = 'button', name = 'Aucune facture', locked = true }
    end
    items[#items + 1] = { type = 'subtitle', name = 'Vos factures' }
    if appendBills(items, 1) == 0 then
        items[#items + 1] = { type = 'button', name = 'Aucune facture', locked = true }
    end
    for _, job in ipairs(Joqer.Jobs.List()) do
        local count = 0
        for _, bill in ipairs(bills) do
            if bill.billRelationType == 3 and bill.jobId == job.jobId then count = count + 1 end
        end
        if count > 0 then
            items[#items + 1] = { type = 'subtitle', name = ('Factures du groupe: %s (%s)'):format(job.name, count) }
            appendBills(items, 3, job.jobId)
        end
    end
    items[#items + 1] = { type = 'subtitle', name = 'Récemment payées' }
    if appendBills(items, 0) == 0 then
        items[#items + 1] = { type = 'button', name = 'Aucune facture', locked = true }
    end
    return items
end

function Joqer.Jobs.BillsMenu()
    billsMenu = { title = JoqerConfig.ServerName, subtitle = '🧾 Factures', items = buildBillsItems(), onClose = function() billsMenu = nil end }
    CreateThread(fetchBills)
    return billsMenu
end

RegisterNetEvent('joqer:jobs:showBill', function(bill)
    if type(bill) ~= 'table' then return end
    CreateThread(function()
        Joqer.CloseMenu()
        local index = Joqer.Prompt({
            title = ('Facture N°%d'):format(bill.billId),
            description = ('Vous recevez une facture de $%d'):format(bill.amount),
            buttons = {
                { text = 'Refuser', color = 'red', icon = 'cancel' },
                { text = 'Accepter', color = 'green', icon = 'confirm' }
            }
        })
        if index == 2 then
            payBill(bill.billId)
        elseif index == 1 then
            Joqer.TriggerCallback('joqer:jobs:refuseBill', bill.billId)
        end
    end)
end)

Joqer.Factures = Joqer.Factures or {}

function Joqer.Factures.OpenCreation(serverId)
    draft.target, draft.targetIndex = tonumber(serverId), 2
    creationMenu = { title = JoqerConfig.ServerName, subtitle = 'Création de facture', items = buildCreationItems(), onClose = function() creationMenu = nil end }
    Joqer.OpenMenu(creationMenu)
end
