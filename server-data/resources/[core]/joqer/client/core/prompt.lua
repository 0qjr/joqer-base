local DEFAULT_BUTTONS = {
    { text = 'Annuler', color = 'grey', icon = 'cancel' },
    { text = 'Valider', color = 'green', icon = 'confirm' }
}

local current = nil

function Joqer.Prompt(config)
    if current then
        current:resolve({})
    end
    local buttons = {}
    for index, button in ipairs(config.buttons or DEFAULT_BUTTONS) do
        buttons[index] = { text = button.text, style = { color = button.color or 'grey', active = true, icon = button.icon } }
    end
    local p = promise.new()
    current = p
    Joqer.SetFocus('prompt', true, true)
    Joqer.SendNUI(Joqer.UI.PROMPT_SHOW, {
        title = config.title,
        description = config.description,
        displayAsColumn = config.column,
        dataComponent = config.components,
        buttons = buttons
    })
    local result = Citizen.Await(p)
    if current == p then
        current = nil
        Joqer.SetFocus('prompt', false)
    end
    return result.index, result.values
end

function Joqer.Input(title, placeholder, default)
    local index, values = Joqer.Prompt({
        title = title,
        components = { { type = 'input', name = 'value', data = { value = default or '', placeholder = placeholder } } }
    })
    if index ~= 2 or not values then return nil end
    local value = tostring(values.value or '')
    if value == '' then return nil end
    return value
end

Joqer.RegisterNUI(Joqer.UI.PROMPT_ANSWER, function(data)
    if not current then return end
    local values = {}
    for _, entry in ipairs(data.data or {}) do
        values[entry.name] = entry.value
    end
    current:resolve({ index = (tonumber(data.index) or -1) + 1, values = values })
end)
