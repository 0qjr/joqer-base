Joqer.Admin = Joqer.Admin or {}
Joqer.Reports = {}

local Config = JoqerConfig.Reports

local REPORT_SHOW = '07eb09ad112f5373e19b5e071ada658f8d93bf7ca7bc36750249f000c50b8273'
local REPORT_ANALYZE = '77316f753aac695d30c1b8bec4bb88e758f7fa0230a2afc5af1d540fb1b59c44'
local REPORT_CLOSE = '2d3b05224fb02d06cf4611fafc9fec6cec0d9830d9faf2e14a6b5fd4cb2f0f64'
local REPORT_SEND = '764216b923cea6334bc4eaa229e06f26886083eb66f0179d5ef0f9efd4660ed2'
local FOCUS_OWNER = 'reports'
local TITLE = 'Admin'
local ARROW = '→→→'
local INPUT_SPRINT, INPUT_DETONATE, INPUT_VEH_FLY_ATTACK_CAMERA = 21, 47, 121
local QUEUE_LABELS = { "Peu d'attente", 'Attente moyenne' }

local reports = {}
local myLicense = nil
local formOpen = false
local pendingId = nil
local hiddenId = nil
local listMenu = nil
local manageMenu = nil

local function isAdmin()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.helper
end

local function isOwner()
    return Joqer.GroupRank(Joqer.PlayerData.group) >= Joqer.Groups.owner
end

local function async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function count(tbl)
    local total = 0
    for _ in pairs(tbl) do total = total + 1 end
    return total
end

local function sortedIds()
    local ids = {}
    for id in pairs(reports) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end

local function sendOptions()
    TriggerServerEvent('joqer:reports:options', Joqer.Options.Get('reports') ~= false, Joqer.Options.Get('reportsChat') ~= false)
end

local function isMine(report)
    return myLicense ~= nil and report.claimed[myLicense] ~= nil
end

local function openPlayer(parent, license)
    if Joqer.Admin.OpenPlayer then Joqer.Admin.OpenPlayer(parent, { license = license }) end
end

local function manageItems(menu, report)
    local items = {
        { type = 'button', name = 'Report : ' .. (#report.message > 40 and report.message:sub(1, 40) or report.message), description = 'Contenu du report:\n' .. report.message }
    }
    if report.category then
        items[#items + 1] = { type = 'button', name = 'Catégorie : ' .. report.category }
    end
    local mine = isMine(report)
    local claimers = count(report.claimed)
    if report.closed then
        items[#items + 1] = { type = 'button', name = '⚠️ ~r~Report fermé', description = 'Le report est fermé par un autre staff, il n\'est plus possible de s\'en occuper' }
    else
        items[#items + 1] = {
            type = 'button',
            name = mine and '~r~Abandonner le report' or '~g~Prendre le report',
            description = mine and 'Utilisez cette fonction si vous n\'êtes pas capable de terminer ce report, ou si une urgence ne vous permet pas de terminer ce report' or 'Prendre le report',
            rightLabel = claimers > 0 and '⚠️' or ARROW,
            onSelect = function()
                if claimers > 0 and not mine then
                    Joqer.Notify('~r~Quelqu\'un s\'occupe déjà du report ! Merci de ne pas empêcher les autres de faire leur travail !')
                end
                TriggerServerEvent('joqer:reports:claim', report.reportId)
            end
        }
    end
    if mine then
        items[#items + 1] = {
            type = 'button',
            name = (report.fromOnline and '~g~EN LIGNE' or 'HORS LIGNE') .. '~s~ | ' .. tostring(report.fromName),
            rightLabel = (report.fromOnline and '(' .. tostring(report.fromCharacterId or '?') .. ') ' or '') .. ARROW,
            onSelect = async(function() openPlayer(menu, report.fromLicense) end)
        }
        if report.targetName then
            items[#items + 1] = {
                type = 'button',
                name = '🎯 ~s~' .. (report.targetOnline and '~g~EN LIGNE' or 'HORS LIGNE') .. '~s~ | ' .. tostring(report.targetName),
                rightLabel = (report.targetOnline and '(' .. tostring(report.targetCharacterId or '?') .. ') ' or '') .. ARROW,
                onSelect = async(function() openPlayer(menu, report.targetLicense) end)
            }
        end
    end
    if claimers > 0 and not mine then
        items[#items + 1] = { type = 'button', name = 'Notifier les autres staffs', rightLabel = '💌', onSelect = async(function()
            local message = Joqer.Input('Entrez le message')
            if not message or message == '' then return end
            TriggerServerEvent('joqer:reports:message', report.reportId, message)
        end) }
    end
    if not report.closed then
        items[#items + 1] = { type = 'button', name = '~r~Fermer le report', rightLabel = '❌', onSelect = function()
            TriggerServerEvent('joqer:reports:close', report.reportId, not mine and 'Fermeture forcée' or nil)
            Joqer.CloseMenu()
        end }
    end
    return items
end

local function rebuildManage(menu)
    local report = reports[menu.reportId]
    if not report then
        menu.items = { { type = 'button', name = 'Chargement...' } }
        return
    end
    menu.subtitle = 'REPORT N°' .. report.reportId .. ' / ' .. tostring(report.fromName)
    menu.items = manageItems(menu, report)
end

local function buildManageMenu(reportId)
    local menu = { title = TITLE, subtitle = "Gestion d'un report", reportId = reportId, items = {} }
    menu.rebuild = function() rebuildManage(menu) end
    rebuildManage(menu)
    manageMenu = menu
    return menu
end

local function reportRow(report)
    local claimers = count(report.claimed)
    local icon = '⏳'
    if report.closed then
        icon = '✔️'
    elseif claimers > 1 then
        icon = '🔥'
    elseif claimers > 0 then
        icon = '⚡'
    end
    local description = claimers > 0 and (claimers .. ' staff sur le report\n') or ''
    description = description .. 'En ligne : ' .. (report.fromOnline and '~g~OUI' or '~r~NON') .. '~s~\n' .. report.message .. '\n'
    local reportId = report.reportId
    return { type = 'button', name = icon .. ' ' .. reportId .. ' | ' .. tostring(report.fromName), description = description, submenu = function()
        return buildManageMenu(reportId)
    end }
end

local function rebuildList(menu)
    local ids = sortedIds()
    local open, closed = {}, {}
    for _, id in ipairs(ids) do
        local report = reports[id]
        if report.closed then closed[#closed + 1] = reportRow(report) else open[#open + 1] = reportRow(report) end
    end
    local items = { { type = 'subtitle', name = 'Reports (' .. #open .. ')' } }
    if #open == 0 then items[#items + 1] = { type = 'button', name = 'Aucun report', locked = true } end
    for _, row in ipairs(open) do items[#items + 1] = row end
    items[#items + 1] = { type = 'subtitle', name = 'Ancien Reports (' .. #closed .. ')' }
    if #closed == 0 then items[#items + 1] = { type = 'button', name = 'Aucun ancien report', locked = true } end
    for _, row in ipairs(closed) do items[#items + 1] = row end
    menu.items = items
end

local function refreshMenus()
    if listMenu then rebuildList(listMenu) end
    if manageMenu then rebuildManage(manageMenu) end
    if (listMenu or manageMenu) and Joqer.IsMenuOpen() then Joqer.RefreshMenu() end
end

function Joqer.Admin.ReportsMenu(parent)
    local menu = { title = TITLE, subtitle = 'Reports', parent = parent, items = {} }
    rebuildList(menu)
    listMenu = menu
    return menu
end

function Joqer.Admin.ReportOption(kind)
    if kind == 'staff' then
        return { type = 'checkbox', name = 'Report staff', description = 'Active les reports pour les staffs', checked = Joqer.Options.Get('reports') ~= false and Joqer.Options.Get('reportsOnScreen') == true, onChange = function(_, checked)
            Joqer.Options.Set('reports', checked)
            Joqer.Options.Set('reportsOnScreen', checked)
            sendOptions()
        end }
    elseif kind == 'chat' then
        return { type = 'checkbox', name = 'Reports dans le chat', description = 'Affiche les nouveaux reports dans le chat', checked = Joqer.Options.Get('reportsChat') ~= false, onChange = function(_, checked)
            Joqer.Options.Set('reportsChat', checked)
            sendOptions()
        end }
    end
    local key = kind == 'x' and 'reportsPositionX' or 'reportsPositionY'
    local value = tonumber(Joqer.Options.Get(key)) or (kind == 'x' and 50 or 95)
    return {
        type = 'slider',
        name = kind == 'x' and 'Report staff : position horizontale' or 'Report staff : position verticale',
        description = "Déplace le compteur de reports à l'écran",
        value = value, min = 0, max = 100, step = 1,
        rightLabel = value .. '%',
        onChange = function(item, newValue)
            item.rightLabel = newValue .. '%'
            Joqer.Options.Set(key, newValue)
        end
    }
end

function Joqer.Admin.ReportAccessItem(info)
    return { type = 'checkbox', name = 'Accès aux reports', description = 'Autorise ce joueur à recevoir les messages staff', checked = info.reportAccess == true, onChange = function(_, checked)
        info.reportAccess = checked
        TriggerServerEvent('joqer:reports:access', info.license, checked)
    end }
end

local function historyText(entry)
    local text = ''
    if entry.fromLicense then text = text .. 'Report de: ' .. entry.fromLicense .. '\n' end
    if entry.targetLicense then text = text .. 'Cible du report: ' .. entry.targetLicense .. '\n' end
    if entry.message then text = text .. 'Message: ' .. entry.message .. '\n' end
    if entry.claimed then text = text .. 'Claim: ' .. entry.claimed .. '\n' end
    if entry.closed then text = text .. 'Fermé: ' .. entry.closed .. '\n' end
    if entry.date then text = text .. 'Date: ' .. entry.date .. '\n' end
    return text
end

local function buildHistoryMenu(info)
    local menu = { title = TITLE, subtitle = 'Report', items = {} }
    for index, entry in ipairs(info.reports or {}) do
        menu.items[#menu.items + 1] = { type = 'list', name = 'Report N°' .. entry.reportId, description = historyText(entry), options = { 'Supprimer' }, index = 1, onSelect = function()
            if not isOwner() then return Joqer.Notify("~r~La suppression d'une sanction est réservé aux admins") end
            TriggerServerEvent('joqer:reports:delete', entry.reportId)
            table.remove(info.reports, index)
            local fresh = buildHistoryMenu(info)
            menu.items = fresh.items
        end }
    end
    return menu
end

function Joqer.Admin.ReportsHistoryItem(info)
    return { type = 'button', name = 'Reports', rightLabel = #(info.reports or {}) .. ' ' .. ARROW, submenu = function()
        return buildHistoryMenu(info)
    end }
end

local function reasonItems(reasons, serverId)
    local items = {}
    for _, reason in ipairs(reasons) do
        items[#items + 1] = { type = 'button', text = reason, icon = 'report', onClick = function()
            CreateThread(function()
                local details = Joqer.Input('Des détails ?')
                if not details or details == '' then
                    return Joqer.Notify('~r~Vous devez fournir des détails pour faire un report')
                end
                TriggerServerEvent('joqer:reports:player', serverId, reason, details)
            end)
        end }
    end
    return items
end

function Joqer.Reports.ContextMenu(text, serverId, reasons)
    return { type = 'submenu', text = text, icon = 'report', submenu = { items = reasonItems(reasons, serverId) } }
end

function Joqer.Reports.VehicleContextMenu(vehicle, reasons)
    local me = GetPlayerServerId(PlayerId())
    local occupants = {}
    for seat = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
        local ped = GetPedInVehicleSeat(vehicle, seat)
        if ped ~= 0 and IsPedAPlayer(ped) then
            local serverId = GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped))
            if serverId ~= me then occupants[#occupants + 1] = { serverId = serverId, icon = seat == -1 and 'car' or 'seat' } end
        end
    end
    local items = {}
    if #occupants == 1 then
        items = reasonItems(reasons, occupants[1].serverId)
    else
        for _, occupant in ipairs(occupants) do
            items[#items + 1] = { type = 'submenu', text = tostring(occupant.serverId), icon = occupant.icon, submenu = { items = reasonItems(reasons, occupant.serverId) } }
        end
    end
    return { type = 'submenu', text = 'Report', icon = 'report', submenu = { items = items } }
end

local function detectCategory(message)
    local lower = message:lower()
    for _, group in ipairs(Config.Keywords) do
        for _, word in ipairs(group.words) do
            if lower:find(word, 1, true) then return group.category end
        end
    end
    return nil
end

local function detection(message)
    local category = detectCategory(message)
    return { category = category, categoryLabel = category and Config.Categories[category] or nil }
end

local function hideForm()
    if not formOpen then return end
    formOpen = false
    Joqer.SetFocus(FOCUS_OWNER, false)
end

RegisterNetEvent('joqer:reports:open', function(message, vehicles)
    if formOpen then return end
    formOpen = true
    message = type(message) == 'string' and message or ''
    local list = {}
    for _, vehicle in ipairs(type(vehicles) == 'table' and vehicles or {}) do
        local label = GetLabelText(GetDisplayNameFromVehicleModel(joaat(vehicle.modelName or '')))
        vehicle.label = label ~= 'NULL' and label or nil
        list[#list + 1] = vehicle
    end
    local found = detection(message)
    Joqer.SendNUI(REPORT_SHOW, { message = message, category = found.category, categoryLabel = found.categoryLabel, vehicles = list })
    Joqer.SetFocus(FOCUS_OWNER, true, true)
end)

Joqer.RegisterNUI(REPORT_ANALYZE, function(data)
    return detection(type(data) == 'table' and type(data.message) == 'string' and data.message or '')
end)

Joqer.RegisterNUI(REPORT_CLOSE, function()
    hideForm()
end)

Joqer.RegisterNUI(REPORT_SEND, function(data)
    hideForm()
    if type(data) == 'table' then TriggerServerEvent('joqer:reports:submit', data) end
    return {}
end)

RegisterNetEvent('joqer:reports:list', function(list)
    reports = {}
    for id, report in pairs(type(list) == 'table' and list or {}) do
        reports[tonumber(id)] = report
    end
    refreshMenus()
end)

RegisterNetEvent('joqer:reports:update', function(id, report)
    reports[id] = report
    refreshMenus()
end)

RegisterNetEvent('joqer:reports:field', function(id, value, ...)
    local node = reports[id]
    if not node then return end
    local path = { ... }
    for index = 1, #path - 1 do
        node = node[path[index]]
        if type(node) ~= 'table' then return end
    end
    node[path[#path]] = value
    refreshMenus()
end)

RegisterNetEvent('joqer:reports:alert', function(message, toChat)
    PlaySoundFrontend(-1, 'Event_Message_Purple', 'GTAO_FM_Events_Soundset', true)
    if toChat then TriggerEvent('chat:addMessage', message) end
end)

RegisterNetEvent('joqer:reports:pending', function(reportId, level)
    if pendingId or hiddenId == reportId then return end
    pendingId = reportId
    CreateThread(function()
        while pendingId do
            Joqer.Hud.ShowHelp(('Votre report N°%s est en attente...\n%s\n~%d~ ~%d~ pour cacher ceci (Votre report sera quand même traité !)\n~%d~ ~%d~ pour annuler le report'):format(
                reportId, QUEUE_LABELS[level] or "Beaucoup d'attente", INPUT_SPRINT, INPUT_DETONATE, INPUT_SPRINT, INPUT_VEH_FLY_ATTACK_CAMERA))
            if IsControlPressed(0, INPUT_SPRINT) and IsControlJustPressed(0, INPUT_DETONATE) then
                hiddenId = pendingId
                pendingId = nil
            end
            if IsControlPressed(0, INPUT_SPRINT) and IsControlJustPressed(0, INPUT_VEH_FLY_ATTACK_CAMERA) and pendingId then
                TriggerServerEvent('joqer:reports:close', pendingId, 'Annulation')
                pendingId = nil
            end
            Wait(0)
        end
    end)
end)

RegisterNetEvent('joqer:reports:closed', function(reportId)
    if pendingId == reportId then pendingId = nil end
end)

AddEventHandler('joqer:core:session', function(session)
    myLicense = session and session.license
    sendOptions()
end)

AddEventHandler('joqer:core:groupChanged', function()
    if not isAdmin() then reports = {} end
    sendOptions()
end)

CreateThread(function()
    local text, nextUpdate = nil, 0
    while true do
        local shown = isAdmin() and Joqer.Options.Get('reports') ~= false and Joqer.Options.Get('reportsOnScreen') == true and Joqer.Options.Get('hud') ~= false
        if shown then
            if GetGameTimer() >= nextUpdate then
                nextUpdate = GetGameTimer() + 500
                local waiting, handled, staff = 0, 0, 0
                for _, report in pairs(reports) do
                    if not report.closed then
                        local claimers = count(report.claimed)
                        if claimers > 0 then handled = handled + 1 else waiting = waiting + 1 end
                        staff = staff + claimers
                    end
                end
                text = ('~h~%d 📜      %d ⚙️      %d 💼      %s 🔊'):format(waiting, handled, staff, tostring(GlobalState.BDA or 0))
            end
            SetTextFont(0)
            SetTextScale(0.0, 0.4)
            SetTextCentre(true)
            SetTextOutline()
            BeginTextCommandDisplayText('STRING')
            AddTextComponentSubstringPlayerName(text)
            EndTextCommandDisplayText((tonumber(Joqer.Options.Get('reportsPositionX')) or 50) / 100, (tonumber(Joqer.Options.Get('reportsPositionY')) or 95) / 100)
            Wait(0)
        else
            Wait(1000)
        end
    end
end)
