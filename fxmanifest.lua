fx_version 'cerulean'
game 'gta5'

name        'Obtenebration'
description 'Lasombra Discipline – Obtenebration (Vampire: The Masquerade, World of Darkness)'
version     '1.0.0'
author      'ludibelles'
repository  'https://github.com/ludibelles/obtenebration'

shared_scripts {
    'config.lua',
}

server_scripts {
    'bridge/stub.lua',
    'server/dice.lua',
    'server/state.lua',
    'server/powers/shadow_play.lua',
    'server/powers/shroud_of_night.lua',
    'server/powers/arms_of_abyss.lua',
    'server/powers/black_metamorphosis.lua',
    'server/powers/tenebrous_form.lua',
    'server/powers/darkness_within.lua',
    'server/powers/shadow_perspective.lua',
    'server/powers/shadow_steed.lua',
    'server/powers/shadowstep.lua',
    'server/powers/shadow_lair.lua',
    'server/powers/shadow_twin.lua',
    'server/powers/oubliette.lua',
    'server/powers/shadow_watchtower.lua',
    'server/powers/ahrimans_demesne.lua',
    'server/main.lua',
}

client_scripts {
    'bridge/stub.lua',
    'client/particles.lua',
    'client/ui_bridge.lua',
    'client/powers/shadow_play.lua',
    'client/powers/shroud_of_night.lua',
    'client/powers/arms_of_abyss.lua',
    'client/powers/black_metamorphosis.lua',
    'client/powers/tenebrous_form.lua',
    'client/powers/darkness_within.lua',
    'client/powers/shadow_perspective.lua',
    'client/powers/shadow_steed.lua',
    'client/powers/shadowstep.lua',
    'client/powers/shadow_lair.lua',
    'client/powers/shadow_twin.lua',
    'client/powers/oubliette.lua',
    'client/powers/shadow_watchtower.lua',
    'client/powers/ahrimans_demesne.lua',
    'client/main.lua',
}

ui_page 'ui/index.html'

files {
    'ui/index.html',
    'ui/css/style.css',
    'ui/js/app.js',
    'ui/js/radial.js',
    'ui/js/dice.js',
    'ui/js/effects.js',
}
