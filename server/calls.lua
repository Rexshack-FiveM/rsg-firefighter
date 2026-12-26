-- The calls: AI callouts and reports from players. The server picks the place, keeps the strength of every fire and pays.
-- One firefighter's game looks at the place first and says where the flames, the valve or the cat fit; everybody near it then sees the
-- same scene. Nothing in a scene is a networked entity: each game draws its own copy of what the server says.
local core, duty, guarded, fail, notify = F.core, F.duty, F.guarded, F.fail, F.notify
local C = Config.Calls
local calls = {}     -- [id] = the call
local inside = {}    -- [src] = id of the call whose house they are in
local working = {}   -- [src] = { id, what, ms }: a job that takes a few seconds
local stranded = {}  -- [citizenid] = house: logged out in a burning house
local doused = {}    -- [src] = GetGameTimer() of the last report of water on a fire
local reported = {}  -- [citizenid of the caller] = os.time() of their last report that paid
local nextId, nextCall = 0, nil
local BUCKET = 52000 -- plus the id of the call, up to 999
local FIRES = { car = true, house = true, bin = true, spill = true }
local RANGE = { car = 25.0, house = 30.0, bin = 12.0, spill = 15.0, gas = 25.0, cat = 45.0 } -- how far from the place a scene may reach

local function pick(list) return list[math.random(#list)] end
local function v3(t) return vector3(t.x, t.y, t.z) end
local function flat(a, b) return #(vector3(a.x, a.y, 0.0) - vector3(b.x, b.y, 0.0)) end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function world(c) return BUCKET + c.id % 1000 end

---------------------------------------------------------------- telling the players
-- What everybody near the place sees.
local function scene(c)
    return { id = c.id, kind = c.kind, x = c.pos.x, y = c.pos.y, z = c.pos.z, fires = c.fires, hurt = c.hurt, valve = c.valve, cat = c.cat,
        owner = c.owner, models = c.models }
end
local function sendScene(c, to) if c.built then TriggerClientEvent('rsg-firefighter:client:scene', to or -1, c.id, scene(c)) end end

local function burning(c)
    local n = 0
    for _, f in ipairs(c.fires or {}) do if f.hp > 0 then n = n + 1 end end
    return n
end

local function send(src)
    local s = duty[src]
    if not s then return end
    local list = {}
    for _, c in pairs(calls) do
        list[#list + 1] = { id = c.id, kind = c.kind, x = c.pos.x, y = c.pos.y, z = c.pos.z, crew = count(c.crew), mine = c.crew[src] ~= nil,
            text = c.text, house = c.house, built = c.built, left = burning(c), hurt = c.hurt ~= nil, trapped = c.person ~= nil, full = count(c.crew) >= C.crew }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    TriggerClientEvent('rsg-firefighter:client:duty', src, { calls = list, done = s.done, total = s.total })
end
function F.sendAll() for src in pairs(duty) do send(src) end end

---------------------------------------------------------------- in and out of a burning house
-- how: 'door' (walked out) or 'out' (put outside by the server). Without it they are elsewhere already.
local function leaveHouse(src, how)
    local id = inside[src]
    if not id then return end
    inside[src] = nil
    local c = calls[id]
    if GetPlayerRoutingBucket(src) == BUCKET + id % 1000 then
        if how then F.grace(src, 12) end
        SetPlayerRoutingBucket(src, 0)
    end
    if how == 'out' and c then TriggerClientEvent('rsg-firefighter:client:left', src, c.house) end
    if c and c.person == src and how ~= 'door' then c.person = 'in' end -- went back to hide
    return c
end

---------------------------------------------------------------- the end of a call
local function schedule() nextCall = os.time() + math.random(C.every[1], C.every[2]) end

local function close(c, reason)
    if not calls[c.id] then return end
    for src, id in pairs(inside) do if id == c.id then leaveHouse(src, 'out') end end
    calls[c.id] = nil
    TriggerClientEvent('rsg-firefighter:client:scene', -1, c.id, nil)
    for src, w in pairs(working) do if w.id == c.id then working[src] = nil end end
    if reason then for src in pairs(c.crew) do notify(src, reason, 'warn') end end
    if c.auto then schedule() end
    F.sendAll()
end

-- Pays everybody who helped and is still there.
local function finish(c)
    local P, crew, helpers = Config.Pay, {}, 0
    for src, m in pairs(c.crew) do
        local pos = F.pos(src)
        if (m.did or 0) > 0 and F.available(src) and pos and (inside[src] == c.id or #(pos - c.pos) <= P.crewDistance) then
            crew[src], helpers = m, helpers + 1
        end
    end
    close(c)
    local now = os.time()
    local paid = true
    if c.caller then -- the same caller cannot be used to earn money over and over
        local keep = Config.Reports.sameCallerMinutes * 60
        for k, at in pairs(reported) do if now - at >= keep then reported[k] = nil end end
        paid = not reported[c.caller]
        if paid then reported[c.caller] = now end
    end
    for src, m in pairs(crew) do
        local s, sum = duty[src], 0
        if paid then
            local base = (P.base[c.kind] or 0) + P.perKm * math.min(m.km, P.maxKm) + (c.rescued and P.person or 0) + (c.helped == 'crew' and P.hurt or 0)
            if c.kind ~= 'report' then base = base + P.speed * math.max(0, 1 - (now - m.at) / (P.speedMinutes * 60)) end
            sum = F.pay(src, helpers > 1 and base * P.crew / 100 or base, 'job:firefighter')
        end
        s.done, s.total = s.done + 1, s.total + sum
        notify(src, sum > 0 and 'call_paid' or 'call_done', 'success', 'money', sum)
        if paid then F.reputation(src) end
    end
    F.sendAll()
    F.log(Config.LogCalls, 'call', { title = 'Fire department call finished', level = 'success', fields = {
        { name = 'Kind', value = c.kind }, { name = 'Firefighters', value = tostring(helpers) } } })
end

-- Ends the call when everything there has been dealt with.
local function check(c)
    if not c.built or not calls[c.id] then return end
    if FIRES[c.kind] and (burning(c) > 0 or c.hurt or c.person) then return F.sendAll() end
    if c.kind == 'gas' and c.valve then return F.sendAll() end
    if c.kind == 'cat' and c.cat then return F.sendAll() end
    if c.kind == 'report' and not c.handled then return end
    finish(c)
end

---------------------------------------------------------------- new calls
local function open(c)
    repeat nextId = nextId % 999 + 1 until not calls[nextId]
    c.id, c.crew, c.at, c.tries = nextId, {}, os.time(), 0
    calls[c.id] = c
    F.sendAll()
    for src in pairs(duty) do if F.available(src) then notify(src, 'call_' .. c.kind, 'warn') end end
    return c
end

local function randomKind()
    local total = 0
    for _, n in pairs(C.chance) do total = total + n end
    if total <= 0 then return end
    local roll = math.random() * total
    for _, kind in ipairs({ 'car', 'house', 'bin', 'spill', 'gas', 'cat' }) do
        roll = roll - (C.chance[kind] or 0)
        if roll < 0 then return kind end
    end
end

-- A place for this kind of call, not in use and not too close to or far from pos. any: the distance does not matter.
local function randomPlace(kind, pos, any)
    local list = kind == 'house' and Config.Houses or kind == 'cat' and Config.CatSpots or Config.Spots
    local near = {}
    for i, e in ipairs(list) do
        local at = kind == 'house' and e.alarm or vector3(e.x, e.y, e.z)
        local d, free = #(pos - at), true
        for _, c in pairs(calls) do if #(c.pos - at) < 60.0 then free = false end end
        if free and (any or d >= C.distance[1] and d <= C.distance[2]) then near[#near + 1] = i end
    end
    if #near == 0 then return end
    local i = pick(near)
    return i, list[i]
end

local function callout(kind, src, any)
    local pos = F.pos(src)
    local i, e
    if pos and kind then i, e = randomPlace(kind, pos, any) end
    if not i then return end
    local c = { kind = kind, auto = true }
    if kind == 'house' then
        c.house, c.pos, c.heading = i, e.alarm, 0.0
        if e.inside and math.random(100) <= C.trapped then c.person = 'in' end
    else
        c.pos, c.heading = vector3(e.x, e.y, e.z), e.w
    end
    if kind == 'car' then
        c.models = { pick(Config.Wrecks) }
        if math.random() < 0.4 then c.models[2] = pick(Config.Wrecks) end
        c.injured = math.random(100) <= C.injured
    end
    return open(c)
end

-- A player, or another resource, calls the fire department. Returns true when somebody on duty got it.
local function report(pos, text, src)
    if not Config.Reports.enabled then return false end
    local cid = src and core:GetCitizenId(src)
    for _, c in pairs(calls) do
        if c.kind == 'report' and (cid and c.caller == cid or #(c.pos - pos) < 30.0) then return false end -- known already
    end
    local someone = false
    for id in pairs(duty) do if id ~= src and F.available(id) then someone = true end end
    if not someone then return false end
    open({ kind = 'report', pos = pos, text = type(text) == 'string' and text:sub(1, 140) or nil, caller = cid or nil, from = src, built = true })
    F.log(Config.LogReports, 'report', { src = src, title = 'Call to the fire department', level = 'info', text = text })
    return true
end
AddEventHandler('rsg-phone:server:alert', function(src, job, text, pos) -- from the server of rsg-phone; clients cannot send it
    if job == Config.Job and pos then F.try(report, vector3(pos.x, pos.y, pos.z), text, src) end
end)
exports('Report', function(coords, text) return report(vector3(coords.x, coords.y, coords.z), text) end)

---------------------------------------------------------------- the clock
-- Asks one firefighter who is close to look at the place.
local function survey(c, now)
    if c.host and now - c.hostAt < 25 and c.crew[c.host] then return end
    c.host = nil
    if c.tries >= 3 then return close(c, 'call_empty') end
    for src in pairs(c.crew) do
        local pos = F.pos(src)
        if pos and F.available(src) and flat(pos, c.pos) < 120.0 then
            c.host, c.hostAt, c.tries = src, now, c.tries + 1
            TriggerClientEvent('rsg-firefighter:client:survey', src, { id = c.id, kind = c.kind, x = c.pos.x, y = c.pos.y, z = c.pos.z, heading = c.heading,
                house = c.house, cars = c.models and #c.models, injured = c.injured })
            return
        end
    end
end

local function tick(c, now)
    for src in pairs(c.crew) do if not F.available(src) then F.leaveCall(src) end end
    local crew = count(c.crew)
    if crew == 0 then
        c.emptyAt = c.emptyAt or now
        if now - c.emptyAt > (c.auto and C.answerSeconds or Config.Reports.minutes * 60) then return close(c) end
        return
    end
    c.emptyAt = nil
    if now - c.at > C.minutes * 60 then return close(c, 'call_late') end
    if not c.built then return survey(c, now) end
    if c.fires and burning(c) > 0 and now - (c.grewAt or now) >= Config.Fire.regrowSeconds then
        c.grewAt = now
        local changed = false
        for _, f in ipairs(c.fires) do
            if f.hp > 0 and f.hp < 100 then f.hp, changed = math.min(100, f.hp + Config.Fire.regrow), true end
        end
        if changed then c.dirty = true end
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for _, c in pairs(calls) do list[#list + 1] = c end -- a call can close inside tick
        for _, c in ipairs(list) do if calls[c.id] then F.try(tick, c, now) end end
        for src, id in pairs(inside) do -- somebody who goes down in the house is brought outside, where a medic can get to them
            if not calls[id] or core:IsDead(src) ~= false then F.try(leaveHouse, src, 'out') end
        end
        local free, auto = {}, 0
        for src in pairs(duty) do if F.available(src) then free[#free + 1] = src end end
        for _, c in pairs(calls) do if c.auto then auto = auto + 1 end end
        if #free == 0 then nextCall = nil
        elseif C.enabled then
            nextCall = nextCall or now + C.first
            if now >= nextCall and auto < #free then
                schedule()
                F.try(function() callout(randomKind(), pick(free)) end)
            end
        end
    end
end)

-- The strength of the fires changes all the time; twice a second is enough for the eye.
CreateThread(function()
    while true do
        Wait(500)
        for _, c in pairs(calls) do
            if c.dirty then
                c.dirty = nil
                local hp = {}
                for i, f in ipairs(c.fires) do hp[i] = math.floor(f.hp) end
                TriggerClientEvent('rsg-firefighter:client:fires', -1, c.id, hp)
            end
        end
    end
end)

---------------------------------------------------------------- taking and leaving a call
local function mine(src) for _, c in pairs(calls) do if c.crew[src] then return c end end end

function F.leaveCall(src)
    leaveHouse(src, 'out')
    working[src], doused[src] = nil, nil
    local c = mine(src)
    if not c then return end
    c.crew[src] = nil
    if c.host == src then c.host = nil end
    if c.cat and c.cat.carrier == src then c.cat.carrier = nil sendScene(c) end
    F.sendAll()
end

guarded('take', function(src, id)
    if not F.available(src) then return fail('err_not_on_duty') end
    if mine(src) then return fail('err_has_call') end
    local c = math.type(id) == 'integer' and calls[id]
    if not c then return fail('err_no_call') end
    if c.from == src then return fail('err_own_call') end
    if count(c.crew) >= C.crew then return fail('err_full') end
    local pos = F.pos(src)
    if not pos then return fail('err_generic') end
    c.crew[src] = { at = os.time(), km = #(pos - c.pos) / 1000, did = 0, cid = core:GetCitizenId(src) }
    if not c.taken then c.taken, c.at = true, os.time() end -- the time limit starts when the first one takes it
    F.sendAll()
    if c.from and GetPlayerName(c.from) and core:GetCitizenId(c.from) == c.caller then notify(c.from, 'report_taken', 'success') end
    return { ok = true }
end)

guarded('drop', function(src)
    if not mine(src) then return fail('err_no_call') end
    F.leaveCall(src)
    notify(src, 'call_dropped', 'info')
    return { ok = true }
end)

---------------------------------------------------------------- the scene
local function number(n) return type(n) == 'number' and n == n and math.abs(n) < 20000 end
-- A place sent by a client: numbers, and close enough to the call.
local function place(t, c, up)
    if type(t) ~= 'table' or not number(t.x) or not number(t.y) or not number(t.z) then return end
    if flat(t, c.pos) > RANGE[c.kind] or math.abs(t.z - c.pos.z) > (up or 15.0) then return end
    return { x = t.x + 0.0, y = t.y + 0.0, z = t.z + 0.0, h = number(t.h) and t.h + 0.0 or 0.0 }
end

guarded('survey', function(src, id, data)
    local c = math.type(id) == 'integer' and calls[id]
    if not c or c.built or c.host ~= src or not F.available(src) then return fail('err_generic') end
    c.host = nil
    if type(data) ~= 'table' then return fail('err_generic') end -- nothing fits here; the clock tries again or gives up
    local pos = F.pos(src)
    if not pos or flat(pos, c.pos) > 160.0 then return fail('err_generic') end
    if FIRES[c.kind] then
        local want = c.kind == 'car' and #c.models or c.kind == 'house' and 12 or c.kind == 'spill' and 4 or 1
        local fires = {}
        for i = 1, want do
            local f = type(data.fires) == 'table' and place(data.fires[i], c)
            if f then f.hp = 100 fires[#fires + 1] = f end
        end
        if #fires == 0 or c.kind == 'car' and #fires ~= want then return fail('err_generic') end
        c.fires, c.grewAt = fires, os.time()
        if c.injured then
            c.hurt = place(data.hurt, c)
            if c.hurt then c.hurt.model = pick(Config.People) end
        end
    elseif c.kind == 'gas' then
        c.valve = place(data.valve, c)
        if not c.valve then return fail('err_generic') end
    elseif c.kind == 'cat' then
        c.cat, c.owner = place(data.cat, c, 10.0), place(data.owner, c)
        if not c.cat or not c.owner then c.cat, c.owner = nil, nil return fail('err_generic') end
        c.owner.model = pick(Config.People)
    end
    c.built = true
    sendScene(c)
    F.sendAll()
    if c.hurt and GetResourceState('rsg-medic') == 'started' then -- medics on duty may treat them instead
        F.try(function()
            for _, medic in ipairs(exports['rsg-medic']:GetMedics() or {}) do
                notify(medic, 'medic_call', 'warn', 'heart')
                TriggerClientEvent('rsg-firefighter:client:injured', medic, c.id, c.hurt.x, c.hurt.y, c.hurt.z)
            end
        end)
    end
    return { ok = true }
end)

-- Water on the fires. Comes twice a second from everybody who hits one; the server works out what that is worth.
RegisterNetEvent('rsg-firefighter:server:douse', function(id, hits, cannon)
    local src = source
    local c = math.type(id) == 'integer' and calls[id]
    if not c or not c.fires or not c.crew[src] or not F.available(src) or type(hits) ~= 'table' then return end
    if #hits < 1 or #hits > #c.fires or GetPlayerRoutingBucket(src) ~= 0 then return end
    local now = GetGameTimer()
    local dt = math.min(now - (doused[src] or now - 500), 700)
    if dt < 200 then return end
    doused[src] = now
    local rate, reach, pos = Config.Fire.cannon, Config.Fire.cannonDistance, F.pos(src)
    if cannon == true then
        if not F.drivesTruck(src) then return end
    else
        rate, reach = Config.Fire.extinguisher, Config.Fire.extinguisherDistance
        if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 or not F.holdsExtinguisher(src) then return end
    end
    local out, seen = false, {}
    for _, i in ipairs(hits) do
        local f = math.type(i) == 'integer' and not seen[i] and c.fires[i]
        if f and f.hp > 0 and pos and #(pos - v3(f)) <= reach + 2.0 then
            seen[i] = true
            f.hp = math.max(0, f.hp - rate * dt / 1000)
            if f.hp <= 0 then out = true end
            c.dirty, c.crew[src].did = true, 1
        end
    end
    if out then
        if burning(c) == 0 then
            c.dirty = nil
            sendScene(c)
            if c.hurt or c.person then for m in pairs(c.crew) do notify(m, 'fires_out', 'success') end end
        end
        check(c)
    end
end)

---------------------------------------------------------------- work that takes a few seconds
local function isMedic(src)
    if GetResourceState('rsg-medic') ~= 'started' then return false end
    local ok, on = pcall(function() return exports['rsg-medic']:IsOnDuty(src) end)
    return ok and on == true and core:IsDead(src) == false
end

-- Where this job is done, or nil when there is nothing to do.
local function target(src, c, what)
    if what == 'treat' then return c.hurt end
    if what == 'valve' then return c.kind == 'gas' and c.valve end
    if what == 'cat' then return c.cat and not c.cat.carrier and c.cat end
    if what == 'owner' then return c.cat and c.cat.carrier == src and c.owner end
    if what == 'person' then return c.person == 'in' and inside[src] == c.id and Config.Rooms[Config.Houses[c.house].inside].person end
    if what == 'report' then return c.kind == 'report' and c.pos end
end

local function canWork(src, id, what)
    local c = math.type(id) == 'integer' and type(what) == 'string' and Config.Seconds[what] and calls[id]
    if not c or not c.built or core:IsDead(src) ~= false then return end
    if not (c.crew[src] and F.available(src)) and not (what == 'treat' and isMedic(src)) then return end
    local at, pos = target(src, c, what), F.pos(src)
    if not at or not pos then return end
    if GetPlayerRoutingBucket(src) ~= (what == 'person' and world(c) or 0) then return end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return end
    if #(pos - v3(at)) > (what == 'report' and Config.Reports.distance or Config.Reach) + 2.0 then return end
    return c
end

guarded('begin', function(src, id, what)
    local c = canWork(src, id, what)
    if not c then return fail('err_nothing') end
    for other, w in pairs(working) do
        if other ~= src and w.id == id and w.what == what and GetGameTimer() - w.ms < Config.Seconds[what] * 1000 + 3000 then return fail('err_being_done') end
    end
    working[src] = { id = id, what = what, ms = GetGameTimer() }
    return { ok = true }
end)

guarded('done', function(src, id, what)
    local w = working[src]
    working[src] = nil
    local c = canWork(src, id, what)
    if not c or not w or w.id ~= id or w.what ~= what then return fail('err_nothing') end
    if GetGameTimer() - w.ms < Config.Seconds[what] * 1000 - 500 then return fail('err_generic') end
    if c.crew[src] then c.crew[src].did = 1 end
    if what == 'treat' then
        c.hurt = nil
        if c.crew[src] then
            c.helped = 'crew'
            notify(src, 'treated', 'success', 'heart')
        else
            c.helped = 'medic'
            notify(src, 'treated_paid', 'success', 'money', F.pay(src, Config.Pay.medic, 'job:medic'))
        end
    elseif what == 'valve' then
        c.valve = nil
        for m in pairs(c.crew) do notify(m, 'gas_off', 'success') end
    elseif what == 'cat' then
        c.cat.carrier = src
        notify(src, 'cat_got', 'success')
    elseif what == 'owner' then
        c.cat = nil
    elseif what == 'person' then
        c.person = src
        notify(src, 'person_follows', 'success')
        TriggerClientEvent('rsg-firefighter:client:follow', src, c.id)
        for other, at in pairs(inside) do if at == c.id and other ~= src then TriggerClientEvent('rsg-firefighter:client:follow', other, c.id, src) end end
    elseif what == 'report' then
        c.handled = true
    end
    sendScene(c)
    check(c)
    return { ok = true }
end)

---------------------------------------------------------------- the burning house
guarded('enter', function(src, id)
    local c = math.type(id) == 'integer' and calls[id]
    if not c or not c.built or not c.person or not c.crew[src] or not F.available(src) or inside[src] then return fail('err_generic') end
    local h, pos = Config.Houses[c.house], F.pos(src)
    if not pos or GetPlayerRoutingBucket(src) ~= 0 or #(pos - h.door) > Config.Reach + 2.5 or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then
        return fail('err_generic')
    end
    F.grace(src, 12)
    SetRoutingBucketPopulationEnabled(world(c), false)
    SetPlayerRoutingBucket(src, world(c))
    inside[src] = c.id
    return { ok = true, room = h.inside, person = c.person == 'in' and 'in' or c.person, smoke = burning(c) > 0 }
end)

guarded('leave', function(src)
    local id = inside[src]
    local c = id and calls[id]
    local pos = F.pos(src)
    if not c or not pos or #(pos - vector3(Config.Rooms[Config.Houses[c.house].inside].door.xyz)) > Config.Reach + 2.5 then return fail('err_generic') end
    local rescued = c.person == src
    leaveHouse(src, 'door')
    if rescued then
        c.person, c.rescued = nil, true
        for m in pairs(c.crew) do notify(m, 'person_safe', 'success') end
        -- The player is still between the room and the street; pay looks at where they are.
        SetTimeout(2500, function() F.try(check, c) end)
    end
    F.sendAll()
    return { ok = true, house = c.house }
end)

---------------------------------------------------------------- players coming and going
-- Logout or disconnect. Somebody who was in a house is put outside at the next login.
function F.forget(src)
    local c = inside[src] and calls[inside[src]]
    if c and c.crew[src] and c.crew[src].cid then stranded[c.crew[src].cid] = c.house end
    leaveHouse(src)
    working[src], doused[src] = nil, nil
end

Callback.register('ready', function(src)
    local cid = core:GetCitizenId(src)
    for _, c in pairs(calls) do sendScene(c, src) end
    local house = cid and stranded[cid]
    if house then
        stranded[cid] = nil
        F.grace(src, 12)
        return { house = house }
    end
    return {}
end)

function F.stopAll()
    for src in pairs(inside) do
        F.grace(src, 12)
        SetPlayerRoutingBucket(src, 0) -- the client puts itself outside when its half stops
    end
end

-- Staff: /firetest [car|house|bin|spill|gas|cat] makes a call at once, at any distance. The staff member must be on duty.
RegisterCommand('firetest', function(src, a)
    if src == 0 then return print('Use this command in game.') end
    if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
    if not duty[src] then return notify(src, 'err_not_on_duty', 'warn') end
    local kind = C.chance[a[1] or ''] and a[1] or 'car'
    if not (callout(kind, src) or callout(kind, src, true)) then notify(src, 'err_no_call', 'warn') end
end, false)
