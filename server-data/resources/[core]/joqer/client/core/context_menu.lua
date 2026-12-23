local BUTTON_RELEASE = 'acec7162fbd14f3806a4ab7042367d86f6892b5093432fd3c4291ba45775fc4b'

local items = nil
local byId = {}
local onCloseHandler = nil
local cursor = { x = 0.5, y = 0.5 }

local function strip(list)
    local out = {}
    for index, item in ipairs(list) do
        byId[item.id] = item
        local copy = {}
        for key, value in pairs(item) do
            if type(value) ~= 'function' and key ~= 'submenu' then copy[key] = value end
        end
        if copy.enabled == nil then copy.enabled = true end
        if item.submenu then
            copy.submenu = { items = strip(item.submenu.items or {}), scrollable = item.submenu.scrollable }
        end
        out[index] = copy
    end
    return out
end

local function send()
    byId = {}
    Joqer.SendNUI(Joqer.UI.CONTEXT_DATA, { menu = { items = strip(items) }, cursor = cursor })
end

function Joqer.CloseContextMenu()
    if not items then return end
    items, byId = nil, {}
    Joqer.SendNUI(Joqer.UI.CONTEXT_DATA, nil)
    Joqer.SendNUI(Joqer.UI.CURSOR, false)
    Joqer.SetFocus('contextmenu', false)
    local handler = onCloseHandler
    onCloseHandler = nil
    if handler then handler() end
end

function Joqer.OpenContextMenu(list, onClose)
    if items then Joqer.CloseContextMenu() end
    items, onCloseHandler = list, onClose
    local x, y = GetNuiCursorPosition()
    local width, height = GetActiveScreenResolution()
    if Joqer.HasFocus() and width > 0 and height > 0 then
        cursor = { x = x / width, y = y / height }
    else
        cursor = { x = 0.5, y = 0.5 }
    end
    Joqer.SetFocus('contextmenu', true, true)
    Joqer.SendNUI(Joqer.UI.CURSOR, true)
    send()
end

local function changeNumber(itemId, delta)
    local item = byId[itemId]
    if not item then return end
    local value = (item.value or 0) + delta
    if item.min then value = math.max(item.min, value) end
    if item.max then value = math.min(item.max, value) end
    item.value = value
    if item.onChange then item.onChange(item, value) end
    send()
end

Joqer.RegisterNUI(Joqer.UI.CONTEXT_ITEM_CLICK, function(data)
    local item = byId[data.itemId]
    if not item or item.enabled == false then return end
    if item.type == 'checkbox' then
        item.checked = not item.checked
        if item.onChange then item.onChange(item, item.checked) end
        send()
        return
    end
    if item.type == 'submenu' or item.type == 'number' or item.type == 'list' or item.type == 'buttons' then return end
    local handler = item.onClick
    Joqer.CloseContextMenu()
    if handler then handler(item) end
end)

Joqer.RegisterNUI(BUTTON_RELEASE, function(data)
    local item = byId[data.itemId]
    if not item or not item.onClick then return end
    local handler = item.onClick
    Joqer.CloseContextMenu()
    handler(item, data.buttonId)
end)

Joqer.RegisterNUI(Joqer.UI.CONTEXT_NUMBER_UP, function(data)
    changeNumber(data.itemId, 1)
end)

Joqer.RegisterNUI(Joqer.UI.CONTEXT_NUMBER_DOWN, function(data)
    changeNumber(data.itemId, -1)
end)

Joqer.RegisterNUI(Joqer.UI.CONTEXT_CLOSE, function()
    Joqer.CloseContextMenu()
    TriggerEvent('joqer:core:contextMenuRequest')
end)

Joqer.RegisterNUI(Joqer.UI.CONTEXT_BACKGROUND_CLICK, function()
    Joqer.CloseContextMenu()
end)

for _, action in ipairs({
    Joqer.UI.CONTEXT_ITEM_RELEASE,
    'cd0ba9d5ec4f6dac3153a9d824fd4ce0276b95e8cb711fc7c44899e7313947c4',
    '7e1314dbcf71a0502c2da30cff8ec59209a2f95efab8f87bdb1fa706c41e6541',
    'd577ffc60f7e03ba77878e5b1801418728d55b23b20e5efa5b5ccc4e99d3d16b',
    'a5f99aeaf11e229f3b95f8a10953260e3660c584f2d3652fcbce6dbba010d3b3'
}) do
    Joqer.RegisterNUI(action, function() end)
end
