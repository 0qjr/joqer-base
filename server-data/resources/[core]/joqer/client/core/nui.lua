Joqer.UI = {
    READY = '115c8e9fa734db104ac57258e805b01f93b4a6fefcffc49453a78523070f1ff0',
    PING = 'df08bca3bdbc98bb30b3d3bfa25b47ce799fc4961ea32245931b16ef5c020de3',
    VISIBLE = 'nui:visible',
    FOCUS_INPUT = 'ea18251275f82dbfad1dd275d3e0fc37b70ff01b6d79fc8394c447a022d0b27e',
    GPU_INFO = '210cf6d7bd49aacbd2be336e29d446a0b454ba61d00fe0792526d9e89f55da43',
    ERROR_REPORT = 'de3f37a1371c6105bfeb61f72bb415a1fddfbc0eafce6518a3a700d70100ce20',
    SERVER_INFO = 'bb54068aea85faa7e487530083366be9962390af822e4c71ef1aca7033c83e66',
    UPLOAD_CONFIG = '5fec778ae3458d2da124dce69645686c1f55dc147297f614b1f8bff69d2305c6',
    HUD_OPTIONS = '98fcdb4f3e9f900621127a16de2d4751db62a6883dfb11079e1a8425e5caefe6',
    PERMISSION = '7368afd69c6b5ff93b0de7b4c6e11531ce65e368e44a8cca29a9719ea3709955',
    CURSOR = '7eeddfed767de761629ad51a3285c3ee21d7124ae15834821d7bd9c412f6e618',
    NOTIFY_ADD = '1aed8bb03944e318652b28abdb4be3a35c8ccc62b66a300a047cceb0fe395ec3',
    NOTIFY_REMOVE = '15a64d6d6158606c822042e76989a7b7de709bbb7e5509e8576c3c6cf5a0e302',
    PROGRESS = '015d47cb87cdc41273d097ea77a1c1c5cc7d814965bd11bfbab6ad9bd46c785b',
    PROMPT_SHOW = '128bdc04e0b435e066c14ffd2629a2402d07d4c255b7a2fcc45e9a7a56992d57',
    PROMPT_ANSWER = '0db52f4076c082518412afd3dd3576e2cb0c63703fd7fed5e23ade60efef31d9',
    MENU_OPTIONS = '0b5559a6664d206cb956d35b2ffced3cd2ac32fbf898cb5a0e371ecade7cd114',
    MENU_OPEN = '4079c4e27f0e6c336b4a6b1581243934c67f39d7c0b89e2fb7dbf232cc6b5cae',
    MENU_BACK = 'a1ac5bd1491033dee40e264b3ec94cdd797888c4d039070339b63a8d30db1927',
    MENU_HOVER = '2602a6fb3750836110f5f14ccfd978e6167e273d1fc7dcc13c50ad3520b7b625',
    MENU_SELECT = '7096846f95b907adef263f15c9b61b317c7679c8672d74d2b753f18acd8eb440',
    MENU_ARROW = 'a3d53eba866b64fae0684edefb900c72c5d85c2a1a5cc385c4f6118dd4203705',
    CONTEXT_DATA = '4535ff8f0e49de301f75947fd6b0e1c8d30d33fcad5ac6008892182dd1b5a4b9',
    CONTEXT_CLOSE = 'c968f22d19b23155be659c5dbedcec43e60e4d44998f11901d702da5403a6084',
    CONTEXT_ITEM_CLICK = '725f728448bcca8e9ece19476fc0dc21a18e6c769a305958cc64e6e6d633ff2b',
    CONTEXT_ITEM_RELEASE = '86ba531628d37a38a4748040fe505a714c30615deba8a218c065968f15391779',
    CONTEXT_BACKGROUND_CLICK = 'f8662ffcd2613a1bc1ebfa9695977903c572ae14e42306423171baaa39176f26',
    CONTEXT_NUMBER_UP = 'a31cfc8b98228dc79a92ff64a8c3b8fc3e9f1d97c35fc930d27e4ddc29f9dd89',
    CONTEXT_NUMBER_DOWN = 'c913473d5533f3f04e4b48ebc282e46745eed10ac59ac0689fb7cb15a4c8e061'
}

local nuiReady = false
local readyQueue = {}
local focusOwners = {}
Joqer.NUIInputFocused = false

function Joqer.SendNUI(action, data)
    SendNUIMessage({ action = action, data = data, fe = true })
end

function Joqer.RegisterNUI(action, fn)
    RegisterNUICallback(action, function(data, cb)
        local ok, response = pcall(fn, data)
        if not ok then
            print(('^1[joqer:core] erreur NUI %s : %s^0'):format(action, tostring(response)))
            response = nil
        end
        if response == nil then response = {} end
        cb(response)
    end)
end

function Joqer.IsNUIReady()
    return nuiReady
end

function Joqer.OnNUIReady(fn)
    if nuiReady then
        CreateThread(fn)
    else
        readyQueue[#readyQueue + 1] = fn
    end
end

function Joqer.SetNUIVisible(visible)
    Joqer.SendNUI(Joqer.UI.VISIBLE, visible and true or false)
end

local function applyFocus()
    local focus, cursor, keepInput = false, false, false
    for _, state in pairs(focusOwners) do
        focus = true
        cursor = cursor or state.cursor
        keepInput = keepInput or state.keepInput
    end
    SetNuiFocus(focus, cursor)
    SetNuiFocusKeepInput(keepInput)
end

function Joqer.SetFocus(owner, focus, cursor, keepInput)
    focusOwners[owner] = focus and { cursor = cursor ~= false, keepInput = keepInput == true } or nil
    applyFocus()
end

function Joqer.HasFocus()
    return next(focusOwners) ~= nil
end

function Joqer.HasFocusExcept(ignored)
    for owner in pairs(focusOwners) do
        if owner ~= ignored then return true end
    end
    return false
end

local UI_PERMISSIONS = { admin = 12, owner = 15 }

function Joqer.SendPermission()
    if not nuiReady then return end
    Joqer.SendNUI(Joqer.UI.PERMISSION, UI_PERMISSIONS[Joqer.PlayerData.group] or 0)
end

Joqer.RegisterNUI(Joqer.UI.READY, function()
    if nuiReady then return end
    nuiReady = true
    Joqer.SendPermission()
    for _, fn in ipairs(readyQueue) do
        CreateThread(fn)
    end
    readyQueue = {}
    TriggerEvent('joqer:core:nuiReady')
end)

Joqer.RegisterNUI(Joqer.UI.FOCUS_INPUT, function(data)
    Joqer.NUIInputFocused = data and data.toggleInput == true
end)

Joqer.RegisterNUI(Joqer.UI.GPU_INFO, function() end)

Joqer.RegisterNUI(Joqer.UI.ERROR_REPORT, function(data)
    print(('^1[joqer:ui] %s^0'):format(json.encode(data)))
end)

Joqer.RegisterNUI(Joqer.UI.SERVER_INFO, function()
    return { name = JoqerConfig.ServerName }
end)

Joqer.RegisterNUI(Joqer.UI.UPLOAD_CONFIG, function() end)

Joqer.RegisterNUI('16f5c406dcfdb64b5671c782d1fe1a78104b1121836c3f43c5b64bee1dba2ba6', function()
    return false
end)

CreateThread(function()
    Joqer.SetNUIVisible(true)
    while not nuiReady do
        Joqer.SendNUI(Joqer.UI.PING)
        Wait(1000)
    end
end)

CreateThread(function()
    for _, delay in ipairs({ 1000, 4000, 15000 }) do
        Wait(delay)
        SendNUIMessage({
            joqerLogo = JoqerConfig.Identite.Logo,
            joqerLogoZoom = JoqerConfig.Identite.LogoTaille,
            joqerCouleur = JoqerConfig.Identite.Couleur,
            joqerMenus = {
                fond = JoqerConfig.Menus.Couleurs.Fond,
                reflet = JoqerConfig.Menus.Couleurs.Reflet,
                choix = JoqerConfig.Menus.Couleurs.Choix,
                texte = JoqerConfig.Menus.Couleurs.Texte
            }
        })
    end
end)
