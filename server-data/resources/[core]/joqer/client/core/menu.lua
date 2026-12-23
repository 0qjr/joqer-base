local CONTROL_UP, CONTROL_DOWN, CONTROL_LEFT, CONTROL_RIGHT = 172, 173, 174, 175
local CONTROL_SELECT, CONTROL_BACK, CONTROL_PAUSE, CONTROL_PAUSE_ALTERNATE = 191, 194, 199, 200
local BLOCKED_CONTROLS = { 24, 25, 37, 140, 141, 142, 172, 173, 174, 175, 176, 177, 191, 194, 199, 200, 202 }
local REPEAT_MS = 150

local current = nil
local selected = 1
local looping = false

local function selectable(item)
    return item.type ~= 'subtitle'
end

local function sliderPercent(item)
    local min, max = item.min or 0, item.max or 100
    if max <= min then return 0 end
    return ((item.value or min) - min) / (max - min) * 100
end

local function toCard(item, index)
    local card = {
        type = item.type or 'button',
        name = item.name,
        description = item.description,
        rightLabel = item.rightLabel,
        locked = item.locked,
        selected = index == selected
    }
    if card.type == 'checkbox' then
        card.data = item.checked and true or false
    elseif card.type == 'list' then
        card.data = { index = (item.index or 1) - 1, list = item.options or {} }
    elseif card.type == 'slider' then
        card.data = { value = sliderPercent(item) }
    end
    return card
end

function Joqer.RefreshMenu()
    if not current then return end
    local cards = {}
    for index, item in ipairs(current.items) do
        cards[index] = toCard(item, index)
    end
    Joqer.SendNUI(Joqer.UI.MENU_OPEN, {
        items = cards,
        selectedIndex = selected,
        option = #cards,
        headingTitle = current.title,
        headingSubtitle = current.subtitle
    })
end

local function move(direction)
    if not current or #current.items == 0 then return end
    local index = selected
    for _ = 1, #current.items do
        index = index + direction
        if index < 1 then index = #current.items end
        if index > #current.items then index = 1 end
        if selectable(current.items[index]) then break end
    end
    selected = index
    Joqer.RefreshMenu()
end

local function firstSelectable(items)
    for index, item in ipairs(items) do
        if selectable(item) then return index end
    end
    return 1
end

function Joqer.IsMenuOpen()
    return current ~= nil
end

function Joqer.CloseMenu()
    if not current then return end
    local closing = current
    current = nil
    Joqer.SendNUI(Joqer.UI.MENU_OPEN, nil)
    if closing.onClose then closing.onClose() end
end

local function controlLoop()
    local nextRepeat = 0
    while current do
        for _, control in ipairs(BLOCKED_CONTROLS) do
            DisableControlAction(0, control, true)
        end
        local now = GetGameTimer()
        if IsDisabledControlPressed(0, CONTROL_UP) and now >= nextRepeat then
            move(-1)
            nextRepeat = now + REPEAT_MS
        elseif IsDisabledControlPressed(0, CONTROL_DOWN) and now >= nextRepeat then
            move(1)
            nextRepeat = now + REPEAT_MS
        elseif IsDisabledControlJustPressed(0, CONTROL_LEFT) then
            Joqer.MenuArrow(selected, 'left')
        elseif IsDisabledControlJustPressed(0, CONTROL_RIGHT) then
            Joqer.MenuArrow(selected, 'right')
        elseif IsDisabledControlJustPressed(0, CONTROL_SELECT) then
            Joqer.MenuSelect(selected)
        elseif IsDisabledControlJustPressed(0, CONTROL_BACK) or IsDisabledControlJustPressed(0, CONTROL_PAUSE) or IsDisabledControlJustPressed(0, CONTROL_PAUSE_ALTERNATE) then
            Joqer.MenuBack()
        end
        Wait(0)
    end
end

function Joqer.OpenMenu(menu)
    if current and menu.parent == current then current.lastSelected = selected end
    current = menu
    selected = firstSelectable(menu.items)
    Joqer.RefreshMenu()
    if not looping then
        looping = true
        CreateThread(function()
            controlLoop()
            looping = false
        end)
    end
end

function Joqer.MenuSelect(index)
    local item = current and current.items[index]
    if not item or item.locked or not selectable(item) then return end
    selected = index
    if item.type == 'checkbox' then
        item.checked = not item.checked
        if item.onChange then item.onChange(item, item.checked) end
    end
    if item.onSelect then item.onSelect(item) end
    if item.submenu and current then
        local submenu = type(item.submenu) == 'function' and item.submenu() or item.submenu
        if submenu then
            submenu.parent = submenu.parent or current
            Joqer.OpenMenu(submenu)
            return
        end
    end
    Joqer.RefreshMenu()
end

function Joqer.MenuArrow(index, direction)
    local item = current and current.items[index]
    if not item or item.locked then return end
    local step = direction == 'left' and -1 or 1
    if item.type == 'list' and item.options and #item.options > 0 then
        local value = (item.index or 1) + step
        if value < 1 then value = #item.options end
        if value > #item.options then value = 1 end
        item.index = value
        if item.onChange then item.onChange(item, value) end
    elseif item.type == 'slider' then
        local min, max = item.min or 0, item.max or 100
        item.value = math.max(min, math.min(max, (item.value or min) + step * (item.step or 1)))
        if item.onChange then item.onChange(item, item.value) end
    else
        return
    end
    Joqer.RefreshMenu()
end

function Joqer.MenuBack()
    if not current then return end
    if current.parent then
        local parent = current.parent
        if current.onClose then current.onClose() end
        current = parent
        local last = parent.lastSelected
        selected = last and parent.items[last] and selectable(parent.items[last]) and last or firstSelectable(parent.items)
        Joqer.RefreshMenu()
    else
        Joqer.CloseMenu()
    end
end

Joqer.RegisterNUI(Joqer.UI.MENU_SELECT, function(data)
    Joqer.MenuSelect(tonumber(data.index) or 0)
end)

Joqer.RegisterNUI(Joqer.UI.MENU_ARROW, function(data)
    Joqer.MenuArrow(tonumber(data.index) or 0, data.direction == 'left' and 'left' or 'right')
end)

Joqer.RegisterNUI(Joqer.UI.MENU_HOVER, function(data)
    local index = tonumber(data.index)
    if current and index and current.items[index] then
        selected = index
        Joqer.RefreshMenu()
    end
end)

Joqer.RegisterNUI(Joqer.UI.MENU_BACK, function()
    Joqer.MenuBack()
end)
