local Callbacks = {
    keys = '68171efac234fbf706019e71b1c08abed7cdd6f514719926a12955964d427734',
    categories = '2faadd8f30756dbfdaa69ed7565472e348dfbb2b69ff8a9bd40087ac8e8f672f',
    readTokens = '30256ba08a8107f3483918e70b2b13f24eb8c0f8e2c54c7378bb1153da50922b',
    rebind = '2dc58991f30e60a210855ab6b3f61c44cc14dcbb6ce3a4169b64d1dbdd153c83',
    rebindCancel = 'b6651a014b8a53a3729b9827aed577ef38cca97d63356dcc7623144ac3c5e10a',
    clear = 'd03b6edf7da4e1b3ec5e8943e4ee02b75eb2923b46d994d0ffd215b996961601',
    clearSecondary = '1d9d26982c0cc9a4e1574f0048df398b801608948cccfcc8a00f43483f36ea24',
    restore = 'a0f52b421c77d60e1f5a3fb4c688ef5bbe351ef603e60b5323fd7147f792a79e'
}

local CATEGORY = 0
local KEYMAPPING_MENU = GetHashKey('FE_MENU_VERSION_LANDING_KEYMAPPING_MENU')

local function controlOf(command)
    return (GetHashKey(command) & 0xFFFFFFFF) | 0x80000000
end

local function tokenOf(control)
    return GetControlInstructionalButton(0, control, true) or ''
end

local function isMapped(control)
    for _, mapping in ipairs(Joqer.KeyMappings) do
        if controlOf(mapping.command) == control then return true end
    end
    return false
end

local function openKeymappingMenu()
    Joqer.Hud.ClosePause()
    ActivateFrontendMenu(KEYMAPPING_MENU, false, -1)
    return { ok = false, code = 'cancelled' }
end

Joqer.RegisterNUI(Callbacks.keys, function()
    local keys = {}
    for _, mapping in ipairs(Joqer.KeyMappings) do
        local control = controlOf(mapping.command)
        keys[#keys + 1] = { control = control, input = mapping.command, label = mapping.label, primary = tokenOf(control) }
    end
    return { ok = true, keys = keys }
end)

Joqer.RegisterNUI(Callbacks.categories, function()
    local bindings = {}
    for _, mapping in ipairs(Joqer.KeyMappings) do
        bindings[#bindings + 1] = { control = controlOf(mapping.command), label = mapping.label, cfx = true }
    end
    return { ok = true, settled = false, categories = { { category = CATEGORY, label = 'FiveM', cfx = true, bindings = bindings } } }
end)

Joqer.RegisterNUI(Callbacks.readTokens, function(data)
    local tokens = {}
    if type(data) == 'table' and type(data.controls) == 'table' then
        for _, value in ipairs(data.controls) do
            local control = math.tointeger(value)
            if control and isMapped(control) then
                tokens[tostring(control)] = tokenOf(control)
            end
        end
    end
    return { tokens = tokens }
end)

Joqer.RegisterNUI(Callbacks.rebind, openKeymappingMenu)
Joqer.RegisterNUI(Callbacks.clear, openKeymappingMenu)
Joqer.RegisterNUI(Callbacks.clearSecondary, openKeymappingMenu)
Joqer.RegisterNUI(Callbacks.restore, openKeymappingMenu)

Joqer.RegisterNUI(Callbacks.rebindCancel, function() end)
