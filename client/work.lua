-- Work with the E key: treating somebody, closing the valve, the cat, reports, and rescuing people from a burning house.
local ANIMS = {
    treat = { 'mini@cpr@char_a@cpr_str', 'cpr_pumpchest', 1 },
    valve = { 'anim@scripted@freemode@ig11_valve_turn@male@', 'action', 1 },
    cat = { 'random@domestic', 'pickup_low', 0 },
    owner = { 'mp_common', 'givetake1_a', 48 },
    person = { 'mini@cpr@char_a@cpr_str', 'cpr_pumpchest', 1 },
    report = { 'amb@code_human_police_investigate@idle_a', 'idle_b', 49 },
}
local injured = {} -- [call id] = { blip }: told to medics of rsg-medic

local function medicOnDuty()
    if GetResourceState('rsg-medic') ~= 'started' then return false end
    local ok, on = pcall(function() return exports['rsg-medic']:IsOnDuty() end)
    return ok and on == true
end

-- Does one job: the server is told when it starts and when it is finished, and checks both.
local function work(id, what, at)
    if F.busy then return end
    F.busy = true
    if F.request('begin', id, what) then
        local ped, done, from = PlayerPedId(), false, GetEntityCoords(PlayerPedId())
        TaskTurnPedToFaceCoord(ped, at.x, at.y, at.z, 600)
        Wait(600)
        local a = ANIMS[what]
        if F.loadAnim(a[1]) then TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, a[3], 0.0, false, false, false) end
        local limit = GetGameTimer() + Config.Seconds[what] * 1000
        while true do
            Wait(0)
            F.help('help_working')
            DisableControlAction(0, 73, true)
            if IsEntityDead(ped) or IsPedRagdoll(ped) or IsDisabledControlJustPressed(0, 73) or #(GetEntityCoords(ped) - from) > 3.0 then break end
            if GetGameTimer() >= limit then done = true break end
        end
        if not IsEntityDead(ped) then StopAnimTask(ped, a[1], a[2], 2.0) end
        if done then F.request('done', id, what) else F.notify('stopped', 'warn') end
    end
    F.busy = false
end

---------------------------------------------------------------- the burning house
local function fade(out)
    if out then DoScreenFadeOut(400) else DoScreenFadeIn(600) end
    local limit = GetGameTimer() + 2000
    while not (out and IsScreenFadedOut() or not out and IsScreenFadedIn()) and GetGameTimer() < limit do Wait(0) end
end

-- The floor below a place, once the game has loaded it.
local function floor(x, y, z)
    local found, g = GetGroundZFor_3dCoord(x, y, z + 1.0, false)
    return (found == true or found == 1) and math.abs(g - z) < 2.5 and g or z
end

local function move(x, y, z, h)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoords(ped, x, y, z, false, false, false, false)
    SetEntityHeading(ped, h)
    SetGameplayCamRelativeHeading(0.0)
    local limit = GetGameTimer() + 8000
    Wait(200)
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < limit do Wait(50) end
    SetEntityCoords(ped, x, y, floor(x, y, z), false, false, false, false)
    FreezeEntityPosition(ped, false)
end

local function clearRoom()
    local r = F.room
    F.room = nil
    if not r then return end
    if r.ped and DoesEntityExist(r.ped) then DeleteEntity(r.ped) end
    if r.fx and DoesParticleFxLoopedExist(r.fx) then StopParticleFxLooped(r.fx, false) end
end

-- Puts the player on the street in front of house number i.
function F.outside(i)
    local out = Config.Houses[i] and Config.Houses[i].out
    if not out then return end
    fade(true)
    clearRoom()
    move(out.x, out.y, out.z, out.w)
    fade(false)
end
RegisterNetEvent('rsg-firefighter:client:left', function(house) F.outside(house) end)

local function enter(id)
    if F.busy then return end
    F.busy = true
    fade(true)
    local res = F.request('enter', id)
    if res then
        local r = Config.Rooms[res.room]
        local room = { id = id, def = r, smoke = res.smoke, waiting = res.person == 'in' }
        F.room = room
        local interior = GetInteriorAtCoords(r.person.x, r.person.y, r.person.z)
        if interior ~= 0 then PinInteriorInMemory(interior) end
        move(r.door.x, r.door.y, r.door.z, r.door.w)
        if F.room == room then -- not put outside meanwhile
            if res.smoke then
                room.fx = F.effect(r.effect, r.smoke, 0)
                if room.fx then
                    SetParticleFxLoopedEvolution(room.fx, 'fill', 0.7, false)
                    SetParticleFxLoopedEvolution(room.fx, 'density', 0.4, false)
                end
            end
            if room.waiting then
                local p = r.person
                local ped = F.person(Config.People[id % #Config.People + 1], { x = p.x, y = p.y, z = floor(p.x, p.y, p.z), h = p.w }, 'hurt')
                if F.room == room then room.ped = ped elseif ped then DeleteEntity(ped) end
            end
        end
    end
    fade(false)
    F.busy = false
end

local function leave()
    if F.busy then return end
    F.busy = true
    fade(true)
    local res = F.request('leave')
    if res then
        clearRoom()
        local out = Config.Houses[res.house].out
        move(out.x, out.y, out.z, out.w)
    end
    fade(false)
    F.busy = false
end

-- The person gets up and goes with a firefighter. other: server id of a colleague, or nil when it is this player.
RegisterNetEvent('rsg-firefighter:client:follow', function(id, other)
    local r = F.room
    if not r or r.id ~= id then return end
    r.waiting, r.following = false, other == nil
    if not r.ped or not DoesEntityExist(r.ped) then return end
    ClearPedTasksImmediately(r.ped)
    local p = other and GetPlayerFromServerId(other)
    local ped = not other and PlayerPedId() or p ~= -1 and GetPlayerPed(p) or 0
    if ped ~= 0 then TaskFollowToOffsetOfEntity(r.ped, ped, 0.0, -1.0, 0.0, 2.0, -1, 1.0, true) end
end)

---------------------------------------------------------------- the E key
-- What can be done right here: text key, place, and what happens. Only asked for a few times a second.
local function near(ped)
    local pos, reach = GetEntityCoords(ped), Config.Reach
    local function at(p, dist) return p and #(pos - vector3(p.x, p.y, p.z)) <= (dist or reach) end
    if F.room then
        local r, id = F.room, F.room.id
        if r.waiting and at(r.def.person) then return 'help_person', function() work(id, 'person', r.def.person) end end
        if at(r.def.door) then return 'help_leave', leave end
        return
    end
    local c = F.mine()
    local s = c and F.scene(c.id)
    if c and c.kind == 'report' then
        if at(c, Config.Reports.distance) then return 'help_report', function() work(c.id, 'report', c) end end
    elseif s then
        if at(s.hurt) then return 'help_treat', function() work(c.id, 'treat', s.hurt) end end
        if at(s.valve) then return 'help_valve', function() work(c.id, 'valve', s.valve) end end
        if s.cat and not s.cat.carrier and at(s.cat) then return 'help_cat', function() work(c.id, 'cat', s.cat) end end
        if F.carriesCat(c.id) and at(s.owner) then return 'help_owner', function() work(c.id, 'owner', s.owner) end end
        local door = c.trapped and c.house and Config.Houses[c.house].door
        if door and at(door) then return 'help_enter', function() enter(c.id) end end
    end
    if next(injured) and medicOnDuty() then
        for id in pairs(injured) do
            local other = F.scene(id)
            if other and at(other.hurt) then return 'help_treat', function() work(id, 'treat', other.hurt) end end
        end
    end
end

CreateThread(function()
    local key, act, checked = nil, nil, 0
    while true do
        local wait, ped = 500, PlayerPedId()
        if (F.room or F.mine() or next(injured)) and not F.busy and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) then
            wait = 250
            if GetGameTimer() - checked > 200 then
                checked = GetGameTimer()
                key, act = near(ped)
            end
            if key then
                wait = 0
                if not IsNuiFocused() then
                    F.help(key)
                    if IsControlJustPressed(0, 38) then CreateThread(act) Wait(300) checked = 0 end
                end
            end
        else
            key = nil
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- for medics
RegisterNetEvent('rsg-firefighter:client:injured', function(id, x, y, z)
    local old = injured[id]
    if old and DoesBlipExist(old.blip) then RemoveBlip(old.blip) end
    injured[id] = { blip = F.blip(vector3(x, y, z), 153, 17, 'blip_injured') }
end)
RegisterNetEvent('rsg-firefighter:client:scene', function(id, new)
    if injured[id] and not (new and new.hurt) then
        if DoesBlipExist(injured[id].blip) then RemoveBlip(injured[id].blip) end
        injured[id] = nil
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, m in pairs(injured) do if DoesBlipExist(m.blip) then RemoveBlip(m.blip) end end
    if not F.room then return end
    local c = F.mine()
    local out = c and c.house and Config.Houses[c.house].out
    clearRoom()
    if out then SetEntityCoords(PlayerPedId(), out.x, out.y, out.z - 0.9, false, false, false, false) end
    FreezeEntityPosition(PlayerPedId(), false)
    DoScreenFadeIn(500)
end)
