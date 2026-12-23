Joqer.Jobs = Joqer.Jobs or {}

local Duty = {}
local dutyMenu = nil

function Joqer.Jobs.Async(fn)
    return function(item)
        CreateThread(function() fn(item) end)
    end
end

local function myCharId()
    return Joqer.PlayerData.character and Joqer.PlayerData.character.id
end

function Joqer.Jobs.List()
    local list = {}
    for groupId, g in pairs(Joqer.Groupes.GetAll()) do
        local permissions = {}
        for perm, granted in pairs(g.myPermissions or {}) do
            permissions[perm:gsub('^group%.%d+%.', '')] = granted
        end
        list[#list + 1] = { jobId = groupId, name = g.name, jobType = g.groupType, adsUsedThisWeek = g.adsUsedThisWeek, permissions = permissions }
    end
    table.sort(list, function(a, b) return a.jobId < b.jobId end)
    return list
end

function Joqer.Jobs.Get(jobId)
    for _, job in ipairs(Joqer.Jobs.List()) do
        if job.jobId == jobId then return job end
    end
    return nil
end

function Joqer.Jobs.HasPermission(permission, jobId)
    for _, job in ipairs(Joqer.Jobs.List()) do
        if (jobId == nil or jobId == job.jobId) and job.permissions[permission] then
            return job.jobId
        end
    end
    return nil
end

function Joqer.Jobs.IsOnDuty(jobId)
    local charId = myCharId()
    for _, id in ipairs(Duty[jobId] or {}) do
        if id == charId then return true end
    end
    return false
end

local function buildDutyItems()
    local items = {}
    for _, job in ipairs(Joqer.Jobs.List()) do
        if job.permissions['knowledge.duty'] then
            local jobId = job.jobId
            local onDuty = Joqer.Jobs.IsOnDuty(jobId)
            items[#items + 1] = { type = 'subtitle', name = job.name }
            items[#items + 1] = {
                type = 'checkbox',
                name = 'Être en service',
                rightLabel = onDuty and ('%d en service'):format(#(Duty[jobId] or {})) or nil,
                checked = onDuty,
                onChange = function(_, checked)
                    TriggerServerEvent('joqer:jobs:setDuty', jobId, checked)
                    TriggerEvent('joqer:jobs:dutyChanged', jobId, checked)
                end
            }
        end
    end
    return items
end

function Joqer.Jobs.DutyMenu()
    dutyMenu = {
        title = JoqerConfig.ServerName,
        subtitle = 'Services',
        items = buildDutyItems(),
        onClose = function() dutyMenu = nil end
    }
    return dutyMenu
end

RegisterNetEvent('joqer:jobs:syncDuty', function(jobId, state)
    Duty[jobId] = state and state.players or {}
    if dutyMenu then
        dutyMenu.items = buildDutyItems()
        Joqer.RefreshMenu()
    end
end)
