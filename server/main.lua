-- The firefighter job: stations, duty, fire trucks and pay. server/calls.lua uses the table F.
F = {
    core = exports['rsg-core'],
    duty = {}, -- [src] = the firefighter's shift
}
local core, duty = F.core, F.duty
local busy, startedAt, vehicleAt = {}, {}, {} -- cleared on logout: Enhanced reuses server IDs

function F.fail(err) return { ok = false, err = err } end
local fail = F.fail
function F.notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = icon or 'bell' }) end
local notify = F.notify
function F.log(on, event, data) if on then core:Log('firefighter', event, data) end end

-- Runs a function that must not stop the loop it is called from.
function F.try(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-firefighter] %s^0'):format(err)) end
    return ok
end

function F.pos(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped) end
end

function F.working(src)
    local job = core:GetJob(src)
    return type(job) == 'table' and job.name == Config.Job
end

-- Cuffed or in jail (rsg-police).
local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end

-- A firefighter who can act: on duty, still working the job, not down and not held by the police.
function F.available(src) return duty[src] ~= nil and core:IsDead(src) == false and F.working(src) and not held(src) end

function F.stationAt(src)
    local pos = F.pos(src)
    if not pos or GetPlayerRoutingBucket(src) ~= 0 then return end
    for i, s in ipairs(Config.Stations) do
        if #(pos - s.door) <= Config.CounterDistance + 3.0 then return i end
    end
end

-- Before a script moves a player by itself.
function F.grace(src, seconds)
    if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Grace(src, seconds) end
end

-- One request at a time per player: some of them wait for a vehicle.
function F.guarded(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_busy') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if not ok then print(('^1[rsg-firefighter] %s failed: %s^0'):format(name, res)) return fail('err_generic') end
        return res
    end)
end
local guarded = F.guarded

-- Pays for work. reason: the one in the ledger. Returns what was paid.
function F.pay(src, base, reason)
    local sum = math.floor(tonumber(Economy.Price('fare', math.floor(base))) or 0)
    if sum <= 0 or not core:AddMoney(src, Config.Pay.to, sum, reason) then return 0 end
    return sum
end

-- Honest work: reputation through rsg-reputation when it runs. In its own thread, so the job never waits for it.
function F.reputation(src)
    Employment.Work(src, Config.Job, 1) -- counts for the weekly job report of rsg-jobcentre
    local rep = Config.Reputation
    if not rep or (rep.call or 0) <= 0 or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        F.try(function() exports['rsg-reputation']:Add(src, rep.track, rep.call, 'job_firefighter') end)
    end)
end

---------------------------------------------------------------- the extinguisher
local function inventory() return GetResourceState('rsg-inventory') == 'started' and exports['rsg-inventory'] or nil end

local function ensureItem()
    local ext = Config.Extinguisher
    if not ext then return end
    for _ = 1, 60 do
        local inv = inventory()
        if inv then
            local ok, items = pcall(function() return inv:Items() end)
            if ok and type(items) == 'table' and next(items) then
                if not items[ext.name] then
                    local added, err = inv:AddItemDefinition(ext.name, ext.item)
                    if not added then print(('^1[rsg-firefighter] item %s was not added: %s^0'):format(ext.name, tostring(err))) end
                end
                return
            end
        end
        Wait(1000)
    end
end

-- One that was dropped or given away is only replaced after a while, or it would be an endless supply.
local lentAt = {} -- [src] = time of the last one
local function lend(src)
    local ext, inv = Config.Extinguisher, inventory()
    if not ext or not inv then return end
    F.try(function()
        if (tonumber(inv:GetItemCount(src, ext.name)) or 0) > 0 then return end
        if lentAt[src] and os.time() - lentAt[src] < (ext.again or 300) then return end
        if inv:AddItem(src, ext.name, 1, { serial = 'FD' }) then lentAt[src] = os.time() else notify(src, 'no_room', 'warn') end
    end)
end

local function takeBack(src)
    local ext, inv = Config.Extinguisher, inventory()
    if not ext or not inv then return end
    F.try(function()
        local n = math.tointeger(tonumber(inv:GetItemCount(src, ext.name)) or 0) or 0
        if n > 0 and inv:RemoveItem(src, ext.name, n) then lentAt[src] = nil end -- handed in
    end)
end

function F.holdsExtinguisher(src)
    local inv = inventory()
    if not Config.Extinguisher or not inv then return false end
    local ok, w = pcall(function() return inv:GetCurrentWeapon(src) end)
    return ok and type(w) == 'table' and w.name == Config.Extinguisher.name
end

---------------------------------------------------------------- the fire truck
function F.remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end

local function setFuel(veh)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(veh, Config.Vehicle.fuel)
    else Entity(veh).state:set('fuel', Config.Vehicle.fuel, true) end
end

local function freeBay(station)
    local vehicles = GetAllVehicles()
    for _, bay in ipairs(Config.Stations[station].bays) do
        local clear = true
        for _, v in ipairs(vehicles) do
            if #(GetEntityCoords(v) - vector3(bay.x, bay.y, bay.z)) < 4.0 then clear = false break end
        end
        if clear then return bay end
    end
end

-- Gives a firefighter on duty a truck; the one they had before goes. Returns an error key when that fails.
local function giveVehicle(src, s, station)
    if vehicleAt[src] and os.time() - vehicleAt[src] < Config.VehicleCooldown then return 'err_vehicle_cooldown' end
    if s.veh and DoesEntityExist(s.veh) then
        for seat = -1, 6 do
            local ped = GetPedInVehicleSeat(s.veh, seat)
            if ped and ped ~= 0 then return 'err_vehicle_used' end
        end
        F.remove(s.veh)
        s.veh = nil
        Wait(500)
    end
    local bay = freeBay(station)
    if not bay then return 'err_bays' end
    local veh = CreateVehicleServerSetter(joaat(Config.Vehicle.model), 'automobile', bay.x, bay.y, bay.z + 0.5, bay.w)
    local tries = 0
    while (not veh or veh == 0 or not DoesEntityExist(veh)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not veh or veh == 0 or not DoesEntityExist(veh) then return 'err_generic' end
    if duty[src] ~= s then F.remove(veh) return 'err_generic' end -- went off duty meanwhile
    SetVehicleNumberPlateText(veh, ('%s%04d'):format(Config.Vehicle.plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(veh, 1)
    setFuel(veh)
    s.veh, vehicleAt[src] = veh, os.time()
    TriggerClientEvent('rsg-firefighter:client:vehicle', src, NetworkGetNetworkIdFromEntity(veh))
end

-- Does the player drive a truck of the fire department? Any of them: crews may share.
function F.drivesTruck(src)
    local ped = GetPlayerPed(src)
    local veh = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return false end
    for _, s in pairs(duty) do if s.veh == veh then return true end end
    return false
end

---------------------------------------------------------------- duty
-- now: the player is gone, so nobody has to get out of the truck first.
function F.endDuty(src, reason, now)
    local s = duty[src]
    if not s then return false end
    F.leaveCall(src)
    duty[src] = nil
    takeBack(src)
    TriggerClientEvent('rsg-firefighter:client:duty', src, nil) -- also at the character screen, where the player stays connected
    if now then
        F.remove(s.veh)
    else
        notify(src, reason, reason == 'duty_ended' and 'success' or 'warn')
        if s.done > 0 then notify(src, 'duty_summary', 'info', 'money', s.done, s.total) end
        SetTimeout(6000, function() F.remove(s.veh) end)
    end
    F.sendAll()
    F.log(Config.LogDuty, 'duty', { src = src, title = 'Firefighter went off duty', level = 'info', fields = {
        { name = 'Calls', value = tostring(s.done) }, { name = 'Earned', value = '$' .. s.total },
        { name = 'Minutes', value = tostring((os.time() - s.started) // 60) }, { name = 'End', value = reason } } })
    return true
end

guarded('hire', function(src)
    if not core:GetPlayerData(src) then return fail('err_generic') end
    if not Config.OpenHiring then return fail('err_closed') end
    if core:IsDead(src) or not F.stationAt(src) then return fail('err_counter') end
    if core:HasJob(src, Config.Job) then return fail('err_switch') end
    if Employment.Apply(src, Config.Job) then return { ok = true } end -- rsg-jobcentre decides who gets the job
    if core:JobLimitReached(src, Config.Job) then return fail('err_limit') end
    if not core:SetJob(src, Config.Job, Config.Grade) then return fail('err_generic') end
    F.log(Config.LogHire, 'hire', { src = src, title = 'Hired as a firefighter', level = 'info' })
    notify(src, 'hired', 'success', 'briefcase')
    return { ok = true }
end)

guarded('start', function(src)
    if duty[src] then return fail('err_on_duty') end
    if core:IsDead(src) ~= false then return fail('err_generic') end
    if not F.working(src) then return fail(core:HasJob(src, Config.Job) and 'err_switch' or 'err_job') end
    local station = F.stationAt(src)
    if not station then return fail('err_counter') end
    local now = os.time()
    if startedAt[src] and now - startedAt[src] < Config.StartCooldown then return fail('err_duty_cooldown') end
    startedAt[src] = now
    local s = { started = now, done = 0, total = 0 }
    duty[src] = s
    lend(src)
    F.sendAll()
    notify(src, 'duty_started', 'success')
    local err = giveVehicle(src, s, station) -- on duty with or without one
    if err and duty[src] == s then notify(src, err, 'warn', 'car') end
    return { ok = true }
end)

guarded('stop', function(src)
    if not F.endDuty(src, 'duty_ended') then return fail('err_not_on_duty') end
    return { ok = true }
end)

guarded('vehicle', function(src)
    if not F.available(src) then return fail('err_not_on_duty') end
    local station = F.stationAt(src)
    if not station then return fail('err_counter') end
    lend(src)
    local err = giveVehicle(src, duty[src], station)
    if err then return fail(err) end
    notify(src, 'vehicle_ready', 'success', 'car')
    return { ok = true }
end)

---------------------------------------------------------------- events
AddEventHandler('rsg-core:server:jobChanged', function(src, job)
    if duty[src] and (not job or job.name ~= Config.Job) then F.endDuty(src, 'end_job') end
end)

local function gone(src)
    F.forget(src) -- before the rest: they cannot be walked out of a burning house any more
    F.endDuty(src, 'logout', true)
    busy[src], startedAt[src], vehicleAt[src], lentAt[src] = nil, nil, nil, nil
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)

AddEventHandler('onResourceStart', function(res)
    if res == GetCurrentResourceName() or res == 'rsg-inventory' then CreateThread(ensureItem) end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    F.stopAll()
    for src, s in pairs(duty) do
        F.remove(s.veh)
        takeBack(src)
    end
end)

exports('IsOnDuty', function(src) return duty[tonumber(src)] ~= nil end)
exports('GetFirefighters', function()
    local out = {}
    for src in pairs(duty) do if F.available(src) then out[#out + 1] = src end end
    return out
end)
