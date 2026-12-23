fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'Joqer'
description 'Base Joqer'
version '1.0.0'

ui_page 'web/index.html'
loadscreen 'loading/index.html'
loadscreen_cursor 'yes'
loadscreen_manual_shutdown 'yes'

files {
    'web/index.html',
    'web/assets/**/*',
    'web/fbwl/**/*',
    'web/img/**/*',
    'loading/**/*',
    'schema.json',
    'data/public*.json'
}

shared_scripts {
    'shared/main.lua',
    'config/principal.lua',
    'config/*.lua',
    'config.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/core/db.lua',
    'server/core/main.lua',
    'server/core/webhooks.lua',
    'server/core/journal.lua',
    'server/core/characters.lua',
    'server/core/actions.lua',
    'server/core/sanctions.lua',
    'server/core/acces.lua',
    'server/core/personnages.lua',
    'server/core/schema.lua',
    'server/joueur/**/*.lua',
    'server/inventaire/**/*.lua',
    'server/admin/**/*.lua',
    'server/vehicules/**/*.lua',
    'server/chat/**/*.lua',
    'server/hud/**/*.lua',
    'server/animations/**/*.lua',
    'server/jobs/**/*.lua',
    'server/groupes/**/*.lua',
    'server/menus/**/*.lua',
    'server/social/**/*.lua',
    'server/monde/**/*.lua',
    'server/markers/**/*.lua',
    'server/banque/**/*.lua',
    'server/superette/**/*.lua',
    'server/voix/**/*.lua',
    'server/coffres/**/*.lua',
    'server/services/**/*.lua',
    'server/interactions/**/*.lua',
    'server/objets/**/*.lua',
    'server/proprietes/**/*.lua',
    'server/activites/**/*.lua',
    'server/api/**/*.lua'
}

client_scripts {
    'client/core/main.lua',
    'client/core/nui.lua',
    'client/core/notify.lua',
    'client/core/progress.lua',
    'client/core/prompt.lua',
    'client/core/menu.lua',
    'client/core/context_menu.lua',
    'client/core/actions.lua',
    'client/joueur/**/*.lua',
    'client/hud/**/*.lua',
    'client/inventaire/**/*.lua',
    'client/admin/**/*.lua',
    'client/vehicules/**/*.lua',
    'client/animations/**/*.lua',
    'client/armes/**/*.lua',
    'client/menus/**/*.lua',
    'client/chat/**/*.lua',
    'client/options/**/*.lua',
    'client/jobs/**/*.lua',
    'client/groupes/**/*.lua',
    'client/social/**/*.lua',
    'client/monde/**/*.lua',
    'client/markers/**/*.lua',
    'client/banque/**/*.lua',
    'client/superette/**/*.lua',
    'client/voix/**/*.lua',
    'client/coffres/**/*.lua',
    'client/services/**/*.lua',
    'client/interactions/**/*.lua',
    'client/objets/**/*.lua',
    'client/proprietes/**/*.lua',
    'client/activites/**/*.lua',
    'client/api/**/*.lua'
}

dependencies {
    'oxmysql'
}
