local yesNo = {
    { label = 'Non', value = false },
    { label = 'Oui', value = true }
}

JoqerConfig.Options = {
    KvpKey = 'joqer:options',
    MaxValueLength = 16384,
    List = {
        hud = { category = 'hud', default = true, order = 1, options = yesNo },
        needsHud = {
            category = 'hud',
            default = 'classic',
            order = 2,
            options = {
                { label = 'Classique', value = 'classic' },
                { label = 'Bulles', value = 'bubbles' },
                { label = 'Barre + eau et faim à droite', value = 'sides' },
                { label = 'Barre seule', value = 'bar' }
            }
        },
        hideHealthInVehicle = { category = 'hud', default = false, order = 3, options = yesNo },
        boussoleRotateLetters = { category = 'hud', default = false, order = 4, options = yesNo },
        crosshair = { category = 'hud', default = true, order = 5, options = yesNo },
        mapStreetNames = { category = 'hud', default = true, order = 6, options = yesNo },
        mapPostalCodes = { category = 'hud', default = true, order = 7, options = yesNo },
        selfGamerTag = { category = 'hud', default = false, permission = 'mod', order = 8, options = yesNo },
        displayGroupTags = { category = 'staff', default = true, permission = 'mod', options = yesNo },
        voiceRadiusDisplay = { category = 'hud', default = true, order = 8, options = yesNo },
        displayTalkingNames = { category = 'staff', permission = 'mod', default = false, options = yesNo },
        colorblindMode = {
            category = 'accessibility',
            default = 'none',
            options = {
                { label = 'Désactivé', value = 'none' },
                { label = 'Protanopie', value = 'protanopia' },
                { label = 'Deutéranopie', value = 'deuteranopia' },
                { label = 'Tritanopie', value = 'tritanopia' }
            }
        },
        chatVisibility = {
            category = 'chat',
            default = 'WHEN_ACTIVE',
            options = {
                { label = 'Quand actif', value = 'WHEN_ACTIVE' },
                { label = 'Toujours visible', value = 'ALWAYS_SHOW' },
                { label = 'Toujours caché', value = 'ALWAYS_HIDE' }
            }
        },
        chatFontSize = { category = 'chat', default = 3, uiType = 'number', min = 1, max = 10, step = 1 },
        menuTextSize = { category = 'menus', default = 4, uiType = 'number', min = 1, max = 8, step = 1 },
        menuBackgroundWhite = { category = 'menus', default = false, options = yesNo },
        me3d = { category = 'roleplay', default = true, options = yesNo },
        me3dFont = { category = 'roleplay', default = 0, uiType = 'number', min = 0, max = 7, step = 1 },
        me3dColor = { category = 'roleplay', default = { r = 107, g = 52, b = 254 }, uiType = 'color' },
        me3dSize = { category = 'roleplay', default = 1, uiType = 'number', min = 1, max = 5, step = 1 },
        hideDisconnect3dMe = { category = 'roleplay', default = false, options = yesNo },
        crosshairConfig = { default = { profiles = {} } },
        streetHidden = { default = false },
        compassHidden = { default = false },
        boussoleHidden = { default = false },
        boussoleStreetHidden = { default = false }
    }
}
