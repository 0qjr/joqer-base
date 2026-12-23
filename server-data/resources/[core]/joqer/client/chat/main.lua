local CHAT = {
    ACTIVE = '83c3b7984604f48fe0081b3ff836d42d1d55d050bf9aa1755663f90cdb47e608',
    OPEN = '24812a403f88b9a0d1d98cd126f5714735b346e230d5f81b5272bbfcac820783',
    MESSAGE = '56033e7551f6c2e787bd771db02d5332bde57b7c4b8e395ef70ff9d9dcdc8139',
    CLEAR = 'dd9c8b48f3fd074f47e2c0be12ca71148b7640056c66ac877bdf0ded102f0338',
    SUGGESTION_ADD = '753f223a34e50d2a7ee3e0add9fca30d2133dc3d898c4570a29d722d59b70b5a',
    SUGGESTION_REMOVE = '21be8cc2228af24e0918f668c1eba580b3d09e5b23ef30e94db7aa0cf5dc23eb',
    SEND = '5f26f4685b48669e74f71c78b953de4104816d86f1ce2312d8a25c71786075cf',
    QUICK_ACTION = '50b7b0c494d96bc698fbba589eff5a3ae555581ed3a8dd04334a9102295c5ba5',
    CUSTOM_EMOJIS = 'a28efa8580b137638a7765dd9a18dabf5f216f62b5649af90f0411033cea702a',
    CUSTOM_EMOJI_SELECT = 'b52739325938cfd4499d96b0ed2ff0433b8b6c1f1d0cf7ded828115fa5446761'
}

local INPUT_MP_TEXT_CHAT_ALL = 245
local inputOpen = false
local hidden = false

local function send(action, data)
    Joqer.OnNUIReady(function()
        Joqer.SendNUI(action, data)
    end)
end

local function closeInput()
    inputOpen = false
    TriggerEvent('chatInputActive', false)
    Joqer.SetFocus('chat', false)
end

local function isHiddenCommand(name)
    for _, hiddenName in ipairs(JoqerConfig.Chat.HiddenCommands) do
        if hiddenName == name then return true end
    end
    return false
end

local function addMessage(message)
    if type(message) == 'string' then
        message = { args = { message } }
    end
    send(CHAT.MESSAGE, { message = message })
end

RegisterNetEvent('chatMessage', function(author, color, text)
    local args = { text }
    if author and author ~= '' then
        table.insert(args, 1, author)
    end
    send(CHAT.MESSAGE, { message = { color = color, multiline = true, args = args } })
end)

RegisterNetEvent('chat:addMessage', addMessage)

RegisterNetEvent('chat:addSuggestion', function(name, help, params)
    send(CHAT.SUGGESTION_ADD, { suggestion = { name = name, help = help, params = params } })
end)

RegisterNetEvent('chat:addSuggestions', function(suggestions)
    send(CHAT.SUGGESTION_ADD, { suggestion = suggestions })
end)

RegisterNetEvent('chat:removeSuggestion', function(name)
    send(CHAT.SUGGESTION_REMOVE, { name = name })
end)

RegisterNetEvent('chat:clear', function()
    send(CHAT.CLEAR, {})
end)

RegisterCommand('clear', function()
    TriggerEvent('chat:clear')
end, false)

Joqer.RegisterNUI(CHAT.SEND, function(data)
    closeInput()
    if data.canceled or type(data.message) ~= 'string' then return end
    if data.message:sub(1, 1) == '/' then
        ExecuteCommand(data.message:sub(2))
    else
        TriggerServerEvent('joqer:chat:message', data.message)
    end
end)

Joqer.RegisterNUI(CHAT.QUICK_ACTION, function() end)

Joqer.RegisterNUI(CHAT.CUSTOM_EMOJIS, function()
    return { enabled = false, emojis = {} }
end)

Joqer.RegisterNUI(CHAT.CUSTOM_EMOJI_SELECT, function()
    closeInput()
end)

local function refreshCommands()
    local suggestions, known = {}, {}
    for _, command in ipairs(GetRegisteredCommands()) do
        local first = command.name:sub(1, 1)
        if first ~= '+' and first ~= '-' and not isHiddenCommand(command.name) then
            known[command.name] = true
            suggestions[#suggestions + 1] = { name = '/' .. command.name, help = '' }
        end
    end
    for _, command in ipairs(Joqer.TriggerCallback('joqer:chat:commands') or {}) do
        if not known[command.name:sub(2)] then
            suggestions[#suggestions + 1] = command
        end
    end
    TriggerEvent('chat:addSuggestions', suggestions)
end

Joqer.OnNUIReady(function()
    Wait(0)
    refreshCommands()
end)

CreateThread(function()
    SetTextChatEnabled(false)
    while true do
        Wait(0)
        if not inputOpen and IsControlJustPressed(0, INPUT_MP_TEXT_CHAT_ALL) then
            inputOpen = true
            Joqer.SetFocus('chat', true, true)
            TriggerEvent('chatInputActive', true)
            Joqer.SendNUI(CHAT.OPEN, {})
        end
        local shouldHide = Joqer.Hud.IsPauseOpen() or IsPauseMenuActive() or IsScreenFadedOut()
        if shouldHide ~= hidden then
            hidden = shouldHide
            Joqer.SendNUI(CHAT.ACTIVE, { active = hidden })
        end
    end
end)
