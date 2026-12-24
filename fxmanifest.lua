fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name        'obtenebration'
description 'Obtenebration – standalone Lasombra shadow powers (6 powers + 4 combination disciplines, no framework required)'
version     '2.4.0'

-- OneSync is assumed (server reads player/entity coordinates for validation).

shared_scripts {
    'config.lua',
    'shared/util.lua',
}

server_scripts {
    'server/state.lua',
    'server/main.lua',
}

client_scripts {
    -- core services (order matters: later files use earlier ones)
    'client/core/ui.lua',
    'client/core/sfx.lua',
    'client/core/screen.lua',
    'client/core/fx.lua',
    'client/core/draw.lua',
    'client/core/mods.lua',
    'client/core/shade.lua',
    'client/core/act.lua',
    'client/core/targeting.lua',
    'client/core/remote.lua',
    'client/core/runner.lua',
    -- powers: one file each, picked up automatically
    'client/powers/*.lua',
    -- menu, hotbar, HUD and dev tools
    'client/main.lua',
    'client/dev.lua',
}

ui_page 'ui/index.html'

files {
    'ui/index.html',
    'ui/css/*.css',
    'ui/js/*.js',
    'ui/fonts/*.woff2',
    -- smoke textures, loaded at run time by client/core/draw.lua
    'textures/*.png',
}
