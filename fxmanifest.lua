fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'cdr_skyline'
author 'Cedar Scripts'
description 'Skyline Crew: a stacking game on arcade cabinets you place in the game. Scores checked by the server, leaderboards. Qbox / QBCore / ESX / standalone. EN / IT / AR (RTL) / DE / FR / ES / PT-BR / TR / PL / NL. Support: discord.gg/N7MJxzhPAS'
version '1.0.1'
license 'MIT'

dependencies {
    'ox_lib',
    'oxmysql',
}

ox_libs {
    'locale',
}

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/world.lua',
    'client/main.lua',
    'client/placement.lua',
    'client/admin.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'core/engine.js',
    'core/skyline.js',
    'server/verifier.js',
    'server/glue.js',
    'bridge/server.lua',
    'server/db.lua',
    'server/cabinets.lua',
    'server/plays.lua',
    'server/admin.lua',
}

ui_page 'web/index.html'

files {
    'locales/*.json',
    'core/*.js',
    'web/index.html',
    'web/css/*.css',
    'web/js/*.js',
    'web/fonts/*.woff2',
}
