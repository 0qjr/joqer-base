Joqer.Reports = {}

local Config = JoqerConfig.Reports

local HEALTH_STATES = { dead = 'mort ou dans le coma', injured = 'blessé' }
local CLOSE_REASONS = { ['Fermeture forcée'] = true, ['Annulation'] = true }
local CHAT_TEMPLATE = '<div style="border-left: 3px solid #d23c50; padding-left: 8px; margin-left: 6px; text-indent: 0;"><span style="color: #c8c060;">({0} | {1})</span> {2}</div>'

local reports = {}
local nextId = 1
local access = {}
local preferences = {}
local lastReportAt = {}

local function clean(value, max)
    if type(value) ~= 'string' then return '' end
    return (value:gsub('%c', ' ')):sub(1, max)
end

local function displayName(player)
    if not player then return '?' end
    local character = player.character
    if character and character.firstname and character.lastname then
        return character.firstname .. ' ' .. character.lastname
    end
    return player.name or '?'
end

local function sourceOf(license)
    if not license then return nil end
    for src, player in pairs(Joqer.GetPlayers()) do
        if player.license == license then return src end
    end
    return nil
end

function Joqer.Reports.HasAccess(license, group)
    return Joqer.GroupRank(group or 'user') >= Joqer.Groups.owner or (license ~= nil and access[license] == true)
end

local function isStaff(src)
    local player = Joqer.GetPlayer(src)
    if not player then return false end
    return Joqer.HasGroup(src, 'helper') or access[player.license] == true
end

local function wantsReports(src)
    return isStaff(src) and not (preferences[src] and preferences[src].reports == false)
end

local function broadcast(id)
    for src in pairs(Joqer.GetPlayers()) do
        if wantsReports(src) then TriggerClientEvent('joqer:reports:update', src, id, reports[id]) end
    end
end

local function broadcastField(id, value, ...)
    for src in pairs(Joqer.GetPlayers()) do
        if wantsReports(src) then TriggerClientEvent('joqer:reports:field', src, id, value, ...) end
    end
end

local function pushList(src)
    if not isStaff(src) then return end
    TriggerClientEvent('joqer:reports:list', src, wantsReports(src) and reports or {})
end

local function alertStaff(src, message)
    local player = Joqer.GetPlayer(src)
    local charId = player and player.character and player.character.id
    for id in pairs(Joqer.GetPlayers()) do
        if wantsReports(id) then
            TriggerClientEvent('joqer:reports:alert', id, {
                template = CHAT_TEMPLATE,
                args = { GetPlayerName(src) or '?', tostring(charId or '?'), message }
            }, not (preferences[id] and preferences[id].chat == false))
        end
    end
end

local function queueLevel()
    local waiting = 0
    for _, report in pairs(reports) do
        if not report.closed and next(report.claimed) == nil then waiting = waiting + 1 end
    end
    if waiting <= 2 then return 1 end
    if waiting <= 5 then return 2 end
    return 3
end

local function pruneClosed()
    local closed = {}
    for id, report in pairs(reports) do
        if report.closed then closed[#closed + 1] = id end
    end
    if #closed <= Config.MaxClosed then return end
    table.sort(closed)
    for index = 1, #closed - Config.MaxClosed do
        reports[closed[index]] = nil
        broadcast(closed[index])
    end
end

local function remindAuthor(id)
    local report = reports[id]
    if not report or report.closed then return end
    local author = sourceOf(report.fromLicense)
    if author then TriggerClientEvent('joqer:reports:pending', author, id, queueLevel()) end
end

local function createReport(src, category, message, target)
    local player = Joqer.GetPlayer(src)
    if not player or message == '' then return nil end
    local now = os.time()
    if lastReportAt[src] and now - lastReportAt[src] < Config.CooldownSeconds then
        Joqer.Notify(src, '~o~Patientez avant d\'envoyer un autre signalement.', nil, 6000)
        return nil
    end
    lastReportAt[src] = now
    local other = target and Joqer.GetPlayer(target)
    local id = nextId
    nextId = nextId + 1
    reports[id] = {
        reportId = id,
        message = clean(message, Config.MaxMessageLength),
        category = category,
        closed = false,
        claimed = {},
        fromName = displayName(player),
        fromLicense = player.license,
        fromCharacterId = player.character and player.character.id,
        fromOnline = true,
        targetLicense = other and other.license or nil,
        targetName = other and displayName(other) or nil,
        targetCharacterId = other and other.character and other.character.id or nil,
        targetOnline = other and true or nil,
        date = now
    }
    Joqer.Log('reports', '%s : report #%d ouvert - %s', src, id, reports[id].message:sub(1, 120))
    broadcast(id)
    alertStaff(src, reports[id].message)
    remindAuthor(id)
    return id
end

local function details(src, data)
    local answers = type(data.answers) == 'table' and data.answers or {}
    local list = {}
    if data.category == 'vehicle' then
        local character = Joqer.GetCharacter(src)
        local vehicleId = math.tointeger(tonumber(answers.vehicle))
        local vehicle = vehicleId and character and MySQL.single.await('SELECT `id`, `model`, `plate` FROM `joqer_vehicles` WHERE `id` = ? AND `character_id` = ?', { vehicleId, character.id })
        if vehicle then
            list[#list + 1] = ('véhicule %s #%d (%s)'):format(vehicle.model or '?', vehicle.id, vehicle.plate or '?')
        elseif clean(answers.vehicle, 16) ~= '' then
            list[#list + 1] = 'véhicule ' .. clean(answers.vehicle, 16)
        end
    elseif data.category == 'revive' and HEALTH_STATES[answers.state] then
        list[#list + 1] = HEALTH_STATES[answers.state]
    elseif data.category == 'map' and clean(answers.where, 80) ~= '' then
        list[#list + 1] = 'bloqué : ' .. clean(answers.where, 80)
    elseif data.category == 'reskin' and type(answers.parts) == 'table' then
        local parts = {}
        for _, part in ipairs(answers.parts) do
            if #parts < 8 and clean(part, 32) ~= '' then parts[#parts + 1] = clean(part, 32) end
        end
        if #parts > 0 then list[#list + 1] = 'à modifier : ' .. table.concat(parts, ', ') end
    end
    return list
end

RegisterNetEvent('joqer:reports:submit', function(data)
    local src = source
    if type(data) ~= 'table' then return end
    local message = clean(data.message, Config.MaxMessageLength)
    if message == '' then return end
    local extra = details(src, data)
    if #extra > 0 then message = message .. ' (' .. table.concat(extra, ' ; ') .. ')' end
    local id = createReport(src, Config.Categories[data.category] or Config.Categories.other, message)
    if id then Joqer.Notify(src, ('~g~Report #%d envoyé au staff'):format(id), nil, 10000) end
end)

RegisterNetEvent('joqer:reports:player', function(targetId, reason, text)
    local src = source
    local target = tonumber(targetId)
    local other = target and Joqer.GetPlayer(target)
    local about = other
        and ('a propos de %s (id %s)'):format(displayName(other), tostring(other.character and other.character.id or '?'))
        or ('a propos du joueur %s (hors ligne)'):format(tostring(targetId))
    local id = createReport(src, clean(reason, 32), ('%s - %s'):format(about, clean(text, 128)), other and target or nil)
    if id then Joqer.Notify(src, ('~g~Signalement #%d envoyé.'):format(id), nil, 6000) end
end)

RegisterNetEvent('joqer:reports:claim', function(reportId)
    local src = source
    if not isStaff(src) then return end
    local report = reports[tonumber(reportId)]
    local player = Joqer.GetPlayer(src)
    if not report or report.closed or not player then return end
    local key = player.license
    if report.claimed[key] then
        report.claimed[key] = nil
        Joqer.Log('reports', '%s : report #%d abandonné par %s', src, report.reportId, displayName(player))
        broadcastField(report.reportId, nil, 'claimed', key)
        return
    end
    report.claimed[key] = displayName(player)
    Joqer.Log('reports', '%s : report #%d pris en charge par %s', src, report.reportId, displayName(player))
    broadcastField(report.reportId, displayName(player), 'claimed', key)
    local author = sourceOf(report.fromLicense)
    if author then Joqer.Notify(author, '~g~Un staff a pris votre report en charge', nil, 10000) end
end)

RegisterNetEvent('joqer:reports:message', function(reportId, message)
    local src = source
    if not isStaff(src) then return end
    local report = reports[tonumber(reportId)]
    message = clean(message, 200)
    if not report or message == '' then return end
    local sender = displayName(Joqer.GetPlayer(src))
    local sent = 0
    for license in pairs(report.claimed) do
        local staff = sourceOf(license)
        if staff and staff ~= src then
            Joqer.Notify(staff, ('~b~Report #%d - %s : %s'):format(report.reportId, sender, message), nil, 20000)
            sent = sent + 1
        end
    end
    if sent == 0 then
        Joqer.Log('reports', '%s : notification du report #%d impossible, aucun staff en charge connecté', src, report.reportId)
        return
    end
    Joqer.Log('reports', '%s : notification au staff du report #%d : %s', src, report.reportId, message:sub(1, 120))
end)

RegisterNetEvent('joqer:reports:close', function(reportId, reason)
    local src = source
    local player = Joqer.GetPlayer(src)
    local report = reports[tonumber(reportId)]
    if not player or not report or report.closed then return end
    local isAuthor = report.fromLicense == player.license
    if not isStaff(src) and not isAuthor then
        Joqer.Log('reports', '%s : tentative de fermer le report #%d qui n\'est pas le sien', src, report.reportId)
        return
    end
    report.closed = true
    report.closeReason = CLOSE_REASONS[reason] and reason or nil
    Joqer.Log('reports', '%s : report #%d fermé (%s)', src, report.reportId, tostring(report.closeReason))
    broadcast(report.reportId)
    pruneClosed()
    local author = sourceOf(report.fromLicense)
    if author then TriggerClientEvent('joqer:reports:closed', author, report.reportId) end
    if author and not isAuthor then Joqer.Notify(author, '~g~Votre report a été traité', nil, 10000) end
end)

RegisterNetEvent('joqer:reports:delete', function(reportId)
    local src = source
    if not Joqer.HasGroup(src, 'owner') or not Joqer.Admin.IsStaffMode(src) then return end
    local id = tonumber(reportId)
    local found = id and reports[id] ~= nil
    if found then
        reports[id] = nil
        broadcast(id)
    end
    Joqer.Log('reports', '%s : report #%s supprimé (%s)', src, tostring(reportId), found and 'ok' or 'introuvable')
end)

RegisterNetEvent('joqer:reports:access', function(license, allowed)
    local src = source
    if type(license) ~= 'string' or license == '' or #license > 64 then return end
    if not Joqer.HasGroup(src, 'owner') or not Joqer.Admin.IsStaffMode(src) then return end
    allowed = allowed == true
    access[license] = allowed or nil
    if allowed then
        MySQL.insert.await('INSERT IGNORE INTO `joqer_report_access` (`license`) VALUES (?)', { license })
    else
        MySQL.update.await('DELETE FROM `joqer_report_access` WHERE `license` = ?', { license })
    end
    Joqer.Log('reports', '%s : accès aux reports %s pour %s', src, allowed and 'donné' or 'retiré', license)
end)

RegisterNetEvent('joqer:reports:options', function(showReports, showChat)
    local src = source
    preferences[src] = { reports = showReports ~= false, chat = showChat ~= false }
    pushList(src)
end)

AddEventHandler('joqer:core:playerDropped', function(src, player)
    preferences[src] = nil
    lastReportAt[src] = nil
    if not player then return end
    for id, report in pairs(reports) do
        if report.fromLicense == player.license then
            report.fromOnline = false
            broadcastField(id, false, 'fromOnline')
        end
        if report.targetLicense == player.license then
            report.targetOnline = false
            broadcastField(id, false, 'targetOnline')
        end
    end
end)

function Joqer.Reports.Of(license)
    local list = {}
    for id, report in pairs(reports) do
        if report.fromLicense == license or report.targetLicense == license then
            local claimed = {}
            for _, name in pairs(report.claimed) do claimed[#claimed + 1] = name end
            list[#list + 1] = {
                reportId = id,
                fromLicense = report.fromLicense,
                targetLicense = report.targetLicense,
                message = report.category and ('[' .. report.category .. '] ' .. report.message) or report.message,
                claimed = #claimed > 0 and table.concat(claimed, ', ') or nil,
                closed = report.closed and (report.closeReason or 'oui') or nil,
                date = os.date('%d/%m/%Y %H:%M', report.date)
            }
        end
    end
    table.sort(list, function(a, b) return a.reportId > b.reportId end)
    return list
end

RegisterCommand('report', function(src, args)
    if src == 0 then return Joqer.Log('reports', 'usage : /report [message] - à lancer en jeu, pas en console') end
    CreateThread(function()
        local character = Joqer.GetCharacter(src)
        local vehicles = {}
        if character then
            local rows = MySQL.query.await('SELECT `id`, `model`, `plate` FROM `joqer_vehicles` WHERE `character_id` = ? ORDER BY `id` LIMIT ?', { character.id, Config.MaxVehicles }) or {}
            for _, row in ipairs(rows) do
                vehicles[#vehicles + 1] = { vehicleId = row.id, modelName = row.model, plate = row.plate }
            end
        end
        TriggerClientEvent('joqer:reports:open', src, table.concat(args, ' '), vehicles)
    end)
end, false)

RegisterCommand('anim', function(src, args)
    if src == 0 then return end
    local message = clean(table.concat(args, ' '), Config.MaxMessageLength)
    if message == '' then return Joqer.Notify(src, '~r~Usage : /anim <message>', nil, 6000) end
    local id = createReport(src, 'Animation', message)
    if id then Joqer.Notify(src, ('~g~Report #%d envoyé au staff'):format(id), nil, 10000) end
end, false)

CreateThread(function()
    while true do
        Wait(Config.RemindIntervalMs)
        for id, report in pairs(reports) do
            if not report.closed then remindAuthor(id) end
        end
    end
end)

Joqer.OnDatabaseReady(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `joqer_report_access` (
        `license` VARCHAR(64) NOT NULL,
        PRIMARY KEY (`license`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    for _, row in ipairs(MySQL.query.await('SELECT `license` FROM `joqer_report_access`') or {}) do
        access[row.license] = true
    end
end)
