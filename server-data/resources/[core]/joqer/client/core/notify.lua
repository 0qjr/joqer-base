local nextId = 0
local COLOR_BY_KIND = { error = '~r~', success = '~g~', warning = '~o~', info = '~b~' }
local STICKY_DURATION = 3600000

function Joqer.RemoveNotify(id)
    Joqer.SendNUI(Joqer.UI.NOTIFY_REMOVE, id)
end

function Joqer.Notify(message, kind, duration, title)
    nextId = nextId + 1
    local id = nextId
    duration = tonumber(duration) or 10000
    local content = tostring(message)
    if COLOR_BY_KIND[kind] and content:sub(1, 1) ~= '~' then
        content = COLOR_BY_KIND[kind] .. content
    end
    Joqer.SendNUI(Joqer.UI.NOTIFY_ADD, {
        id = id,
        title = title,
        content = content,
        duration = duration,
        important = kind == 'important'
    })
    if duration < STICKY_DURATION then
        SetTimeout(math.floor(duration) + 1500, function()
            Joqer.RemoveNotify(id)
        end)
    end
    return id
end

RegisterNetEvent('joqer:core:notify', function(message, kind, duration, title)
    Joqer.Notify(message, kind, duration, title)
end)
