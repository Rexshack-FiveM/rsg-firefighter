fx_version 'cerulean'
game 'gta5'
name 'rsg-firefighter'
author 'RexShack'
version '1.0.2'
repository 'https://github.com/Rexshack-FiveM/rsg-firefighter'
description 'RSG firefighter job for FiveM for GTA V Enhanced: put out fires with the fire truck, stop gas leaks, rescue people and get cats off roofs'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/build.lua', 'client/scene.lua', 'client/work.lua' }
server_scripts { '@rsg-core/shared/economy.lua', '@rsg-core/shared/employment.lua', 'server/main.lua', 'server/calls.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
