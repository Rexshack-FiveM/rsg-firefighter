-- The firefighter job: stations, duty, the calls on the map and the panel. The other client files use the table F.
F = {
    player = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData() or nil,
    state = nil,   -- the shift as the server sees it, or nil
    veh = nil,     -- network id of the firefighter's own truck
    room = nil,    -- the burning house the player is in, or nil
    busy = false,  -- doing something that takes a few seconds
    masked = false,
}
local blips, stations, zones, routed = {}, {}, {}, nil
local panelOn, asked = false, false

function F.notify(key, kind) exports['rsg-core']:Notify({ description = L(key), type = kind or 'info', icon = 'bell' }) end

function F.help(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

function F.request(name, ...)
    local res = Callback.await(name, ...)
    if not res or not res.ok then F.notify(res and res.err or 'err_generic', 'error') return nil end
    return res
end

function F.loadAnim(dict)
    RequestAnimDict(dict)
    local limit = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < limit do Wait(0) end
    return HasAnimDictLoaded(dict)
end

function F.loadModel(name)
    local hash = joaat(name)
    if not IsModelInCdimage(hash) then return end
    RequestModel(hash)
    local limit = GetGameTimer() + 10000
    while not HasModelLoaded(hash) and GetGameTimer() < limit do Wait(0) end
    return HasModelLoaded(hash) and hash or nil
end

function F.blip(pos, sprite, colour, key, scale)
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, sprite)
    SetBlipColour(b, colour)
    SetBlipScale(b, scale or 1.0)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
    return b
end

local function hired() return F.player ~= nil and type(F.player.jobs) == 'table' and F.player.jobs[Config.Job] ~= nil end
local function working() return F.player ~= nil and F.player.job ~= nil and F.player.job.name == Config.Job end

---------------------------------------------------------------- calls
function F.mine()
    for _, c in ipairs(F.state and F.state.calls or {}) do if c.mine then return c end end
end

-- The call to offer: one nobody has taken, otherwise one where help is welcome.
local function offered()
    local join
    for _, c in ipairs(F.state and F.state.calls or {}) do
        if c.crew == 0 then return c end
        if not c.full and not join then join = c end
    end
    return join
end

-- Where to drive: next to a burning house there is a place for the truck.
local function goal(c)
    local h = c.house and Config.Houses[c.house]
    return h and h.truck or vector3(c.x, c.y, c.z)
end

local function far(m) return m >= 1000 and ('%.1f km'):format(m / 1000) or ('%d m'):format(math.floor(m / 10 + 0.5) * 10) end
local function street(c)
    local name = GetStreetNameFromHashKey((GetStreetNameAtCoord(c.x, c.y, c.z)))
    return name ~= '' and name ~= 'NULL' and name or '-'
end

local function drawBlips()
    local keep, own = {}, F.mine()
    for _, c in ipairs(F.state and F.state.calls or {}) do
        keep[c.id] = true
        local b = blips[c.id]
        if not b or not DoesBlipExist(b) then
            b = F.blip(goal(c), 436, 17, 'blip_call')
            blips[c.id] = b
        end
        SetBlipColour(b, c.mine and 5 or c.crew == 0 and 17 or 4) -- yellow: mine, orange: waiting, grey: somebody is on it
    end
    for id, b in pairs(blips) do
        if not keep[id] then
            if DoesBlipExist(b) then RemoveBlip(b) end
            blips[id] = nil
        end
    end
    local to = own and own.id
    if to ~= routed then
        if routed and blips[routed] then SetBlipRoute(blips[routed], false) end
        routed = to
        if to then
            SetBlipRoute(blips[to], true)
            SetBlipRouteColour(blips[to], 5)
        end
    end
end

---------------------------------------------------------------- panel
local FIRES = { car = true, house = true, bin = true, spill = true }

-- What to do now, in one line.
local function step(c)
    if F.room then return F.room.following and 'do_out' or 'do_search' end
    if not c.built or #(GetEntityCoords(PlayerPedId()) - goal(c)) > 120.0 then return 'do_drive' end
    if FIRES[c.kind] then
        if c.trapped then return 'do_enter' end
        if c.left > 0 then return 'do_fire' end
        return c.hurt and 'do_hurt' or 'do_fire'
    end
    if c.kind == 'cat' then return F.carriesCat(c.id) and 'do_owner' or 'do_cat' end
    return 'do_' .. c.kind
end

local function panel()
    local d
    if F.state and not IsPauseMenuActive() then
        local own, open = F.mine(), offered()
        local c = own or open
        d = { title = L('panel_title'), rows = {}, status = L('duty_wait') }
        if c then
            d.status = L(own and step(c) or 'kind_' .. c.kind)
            if own then d.rows[1] = { L('panel_call'), L('kind_' .. c.kind) } end
            d.rows[#d.rows + 1] = { L('panel_place'), street(c) }
            d.rows[#d.rows + 1] = { L('panel_distance'), far(#(GetEntityCoords(PlayerPedId()) - goal(c))) }
            if own and FIRES[c.kind] and c.built then d.rows[#d.rows + 1] = { L('panel_fires'), tostring(c.left) } end
            if c.crew > (own and 1 or 0) then d.rows[#d.rows + 1] = { L('panel_crew'), tostring(c.crew) } end
            if c.text then d.note = c.text end
            if not own then d.hint = L(c.crew == 0 and 'hint_take' or 'hint_join', Config.ActionKey)
            elseif not F.protected() and (F.room or c.kind == 'gas') then d.hint = L('hint_mask', Config.ActionKey) end
        end
        d.foot = { { L('panel_done'), tostring(F.state.done) }, { L('panel_total'), '$' .. F.state.total } }
    end
    if d then
        d.action, d.position = 'panel', Config.PanelPosition
        SendNUIMessage(d)
    elseif panelOn then
        SendNUIMessage({ action = 'hide' })
    end
    panelOn = d ~= nil
end

CreateThread(function()
    while true do
        Wait(500)
        if F.state or panelOn then panel() end
    end
end)

RegisterNetEvent('rsg-firefighter:client:duty', function(new)
    local before = F.mine()
    F.state = new
    if not new then
        local veh = F.veh and NetworkDoesNetworkIdExist(F.veh) and NetworkGetEntityFromNetworkId(F.veh) or 0
        F.veh = nil
        if veh ~= 0 and IsPedInVehicle(PlayerPedId(), veh, false) then TaskLeaveVehicle(PlayerPedId(), veh, 0) end
    end
    if before and not F.mine() then F.mask(false) end
    drawBlips()
    panel()
end)
RegisterNetEvent('rsg-firefighter:client:vehicle', function(net) F.veh = net end)

---------------------------------------------------------------- the gas mask
local face -- what the player wore before
local wanted, changing = false, false

local function freemode(ped)
    local model = GetEntityModel(ped)
    return model == `mp_m_freemode_01` or model == `mp_f_freemode_01`
end

local function change(ped, on)
    if on then
        if F.loadAnim('mp_masks@on_foot') then
            TaskPlayAnim(ped, 'mp_masks@on_foot', 'put_on_mask', 8.0, -8.0, 800, 48, 0.0, false, false, false)
            Wait(500)
            ped = PlayerPedId()
        end
        if freemode(ped) then
            face = { GetPedDrawableVariation(ped, 1), GetPedTextureVariation(ped, 1) }
            SetPedComponentVariation(ped, 1, Config.Mask.drawable, Config.Mask.texture, 0)
        end
    elseif face then
        SetPedComponentVariation(ped, 1, face[1], face[2], 0)
        face = nil
    end
    F.masked = on
end

-- Loading the animation takes time and the key can be pressed again meanwhile. One change runs at a time, and it goes on until the
-- mask is what was asked for last, so that what the player sees and what protects them are always the same.
function F.mask(on)
    wanted = on
    if changing then return end
    changing = true
    while F.masked ~= wanted do
        local ok, err = pcall(change, PlayerPedId(), wanted)
        if not ok then print(('^1[rsg-firefighter] mask: %s^0'):format(err)) F.masked = wanted end
    end
    changing = false
end
function F.toggleMask()
    if not changing then F.mask(not F.masked) end
end

-- Safe from smoke and gas: the mask of the job, or a gas mask from the player's own clothes.
function F.protected()
    if F.masked then return true end
    local ped = PlayerPedId()
    if not freemode(ped) then return false end
    local worn = GetPedDrawableVariation(ped, 1)
    if worn == Config.Mask.drawable then return true end
    for _, d in ipairs(Config.Mask.others or {}) do if worn == d then return true end end
    return false
end

---------------------------------------------------------------- the truck
-- It is made by the server and the game does not always start its engine by itself.
CreateThread(function()
    local tries = 0
    while true do
        local wait = 500
        local veh = F.veh and NetworkDoesNetworkIdExist(F.veh) and NetworkGetEntityFromNetworkId(F.veh) or 0
        if veh ~= 0 and DoesEntityExist(veh) and GetPedInVehicleSeat(veh, -1) == PlayerPedId() then
            wait = 200
            if GetIsVehicleEngineRunning(veh) then
                tries = 15 -- started; from now on the driver may switch it off
            elseif tries < 15 or IsControlPressed(0, 71) then -- 71: accelerate
                tries = tries + 1
                local fuel = tonumber(Entity(veh).state.fuel)
                if not (fuel and fuel <= 0) and GetVehicleEngineHealth(veh) > 0 then
                    SetVehicleNeedsToBeHotwired(veh, false)
                    SetVehicleUndriveable(veh, false)
                    SetVehicleEngineOn(veh, true, false, false)
                end
            end
        else
            tries = 0
        end
        Wait(wait)
    end
end)

-- The extinguisher uses no ammo items, so it must never run empty.
if Config.Extinguisher then
    CreateThread(function()
        local ext = joaat(Config.Extinguisher.item.weapon.hash)
        while true do
            Wait(1000)
            local ped = PlayerPedId()
            if HasPedGotWeapon(ped, ext, false) then
                if GetAmmoInPedWeapon(ped, ext) < 500 then SetPedAmmo(ped, ext, 2000) end
                SetPedInfiniteAmmo(ped, true, ext)
            end
        end
    end)
end

---------------------------------------------------------------- the station
local function hire() F.request('hire') end
local function startDuty() F.request('start') end
local function endDuty() F.request('stop') end
local function newVehicle() F.request('vehicle') end

local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function removeZones()
    if GetResourceState('rsg-target') == 'started' then
        for _, z in ipairs(zones) do exports['rsg-target']:removeZone(z) end
    end
    zones = {}
end

local function registerTarget()
    if not useTarget() then return end
    removeZones()
    local dist = Config.CounterDistance
    for i, s in ipairs(Config.Stations) do
        zones[#zones + 1] = exports['rsg-target']:addSphereZone({ coords = s.door, radius = 1.5, name = 'rsg-firefighter:door' .. i, options = {
            { name = 'fire_hire', label = L('target_hire'), icon = 'fa-solid fa-briefcase', distance = dist, canInteract = function() return Config.OpenHiring and not hired() end, onSelect = hire },
            { name = 'fire_start', label = L('target_start'), icon = 'fa-solid fa-bell', distance = dist, canInteract = function() return hired() and not F.state end, onSelect = startDuty },
            { name = 'fire_vehicle', label = L('target_vehicle'), icon = 'fa-solid fa-car', distance = dist, canInteract = function() return F.state ~= nil end, onSelect = newVehicle },
            { name = 'fire_stop', label = L('target_stop'), icon = 'fa-solid fa-flag-checkered', distance = dist, canInteract = function() return F.state ~= nil end, onSelect = endDuty },
        } })
    end
end
AddEventHandler('onClientResourceStart', function(res) if res == 'rsg-target' then zones = {} registerTarget() end end)

CreateThread(function()
    if Config.Blip then
        for i, s in ipairs(Config.Stations) do
            stations[i] = F.blip(s.door, Config.Blip.sprite, Config.Blip.colour, 'blip_station', Config.Blip.scale)
            SetBlipAsShortRange(stations[i], true)
        end
    end
    local tries = 0
    while Config.UseTarget and GetResourceState('rsg-target') ~= 'started' and tries < 100 do Wait(100) tries = tries + 1 end
    if #zones == 0 then registerTarget() end
    while true do
        local wait, ped = 1000, PlayerPedId()
        if not useTarget() and not IsEntityDead(ped) then
            local pos = GetEntityCoords(ped)
            for _, s in ipairs(Config.Stations) do
                local gap, d = #(pos - s.door), s.door
                if gap < 20.0 then
                    wait = 0
                    DrawMarker(1, d.x, d.y, d.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.6, 251, 146, 60, 140, false, false, 2, false, nil, nil, false)
                    if gap < Config.CounterDistance and not IsPedInAnyVehicle(ped, false) and not IsNuiFocused() and (hired() or Config.OpenHiring) then
                        F.help(F.state and 'prompt_stop' or working() and 'prompt_start' or hired() and 'err_switch' or 'prompt_hire')
                        if IsControlJustPressed(0, 38) then CreateThread(F.state and endDuty or hired() and startDuty or hire) end
                    end
                end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- commands
if Config.Command then RegisterCommand(Config.Command, function() if F.state then endDuty() else startDuty() end end, false) end
RegisterCommand(Config.ActionCommand, function()
    if not F.state or F.busy or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) or LocalPlayer.state.gizmoActive then return end
    if F.mine() then
        if not IsPedInAnyVehicle(PlayerPedId(), false) then F.toggleMask() end
        return
    end
    local c = offered()
    if c then F.request('take', c.id) end
end, false)
RegisterKeyMapping(Config.ActionCommand, L('key_action'), 'keyboard', Config.ActionKey)
if Config.DropCommand then RegisterCommand(Config.DropCommand, function() if F.state then F.request('drop') end end, false) end

exports('IsOnDuty', function() return F.state ~= nil end)

-- Once per login: the fires that burn already, and the way out for somebody who logged out in a burning house.
local function ready()
    if asked or not F.player then return end
    asked = true
    CreateThread(function()
        Wait(5000)
        local res = Callback.await('ready')
        if res and res.house then F.outside(res.house) end
    end)
end
AddEventHandler('rsg-core:client:dataChanged', function(data)
    F.player = data
    if data then ready() else asked = false end
end)
ready()

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, b in pairs(blips) do if DoesBlipExist(b) then RemoveBlip(b) end end
    for _, b in pairs(stations) do if DoesBlipExist(b) then RemoveBlip(b) end end
    removeZones()
    F.mask(false)
end)
