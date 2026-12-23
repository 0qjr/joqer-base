JoqerConfig.Chat = {
    General = GetConvar('joqer_chat_global', 'false') == 'true',
    MaxLength = 256,
    CooldownMs = 750,
    DisabledMessage = '~o~Chat général désactivé : utilisez /me pour une action RP, ou /report pour joindre le staff.',
    Color = { 0, 153, 255 },
    SystemAuthor = 'Système',
    SystemColor = { 255, 255, 255 },
    HiddenCommands = { 'toggleChat', 'adminmenu', 'noclip', 'inventaire', 'lockvehicle' }
}
