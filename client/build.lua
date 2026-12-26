-- Looks at the place of a call and says where the flames, the injured person, the gas valve or the cat fit. The server asks one
-- firefighter who is close; it checks the answer and shows the scene to everybody.
local WORLD = 1 + 16 -- buildings and objects

local function ray(from, to)
    local test = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, WORLD, PlayerPedId(), 7)
    local _, hit, at, normal = GetShapeTestResult(test)
    if hit == 1 or hit == true then return at, normal end
end

local function ground(x, y, z)
    local at = ray(vector3(x, y, z + 2.5), vector3(x, y, z - 6.0))
    return at and at.z or nil
end

local function around(pos, angle, dist)
    local a = math.rad(angle)
    return pos.x - math.sin(a) * dist, pos.y + math.cos(a) * dist
end

local function point(x, y, z, h) return { x = x, y = y, z = z, h = h or 0.0 } end

-- Somewhere to stand near the place, not on the road and not in a wall.
local function footing(pos, near, distance)
    for _ = 1, 24 do
        local angle = math.random(0, 359)
        local x, y = around(pos, angle, near + math.random() * (distance - near))
        local z = ground(x, y, pos.z)
        if z and math.abs(z - pos.z) < 2.0 and not ray(vector3(pos.x, pos.y, pos.z + 1.2), vector3(x, y, z + 1.2)) then
            return point(x, y, z, (angle + 180.0) % 360)
        end
    end
end

local build = {}

function build.car(c, pos)
    local z = ground(pos.x, pos.y, pos.z)
    if not z then return end
    local fires = { point(pos.x, pos.y, z, c.heading) }
    if c.cars == 2 then
        for _, d in ipairs({ 7.0, -7.0, 8.5, -8.5 }) do
            local x, y = around(pos, c.heading, d)
            local zz = ground(x, y, pos.z)
            if zz and math.abs(zz - z) < 1.5 and not ray(vector3(pos.x, pos.y, z + 1.0), vector3(x, y, zz + 1.0)) then
                fires[2] = point(x, y, zz, (c.heading + math.random(-50, 50)) % 360)
                break
            end
        end
        if not fires[2] then -- no room in line: anywhere close
            local f = footing(pos, 6.5, 10.0)
            if not f then return end
            fires[2] = f
        end
    end
    local hurt = c.injured and footing(vector3(pos.x, pos.y, z), 5.0, 9.0) or nil
    return { fires = fires, hurt = hurt }
end

function build.bin(_, pos)
    local f = footing(pos, 0.5, 6.0)
    return f and { fires = { f } }
end

function build.spill(_, pos)
    local fires = {}
    for i = 0, 3 do
        local x, y = around(pos, i * 90 + math.random(-20, 20), 1.5 + math.random() * 2.0)
        local z = ground(x, y, pos.z)
        if z then fires[#fires + 1] = point(x, y, z, math.random(0, 359) + 0.0) end
    end
    return #fires > 0 and { fires = fires } or nil
end

function build.gas(_, pos)
    local valve = footing(pos, 5.0, 14.0) or footing(pos, 1.0, 5.0)
    return valve and { valve = valve }
end

-- The alarm hangs on the front wall. The free side of that wall is found first, then rays from there find places for flames.
function build.house(c)
    local alarm, front, best = Config.Houses[c.house].alarm, nil, 0
    for angle = 0, 337.5, 22.5 do
        local x, y = around(alarm, angle, 9.0)
        local dir = vector3(x - alarm.x, y - alarm.y, 0.0) / 9.0
        local at, normal = ray(vector3(x, y, alarm.z), alarm - dir * 1.0)
        if at and #(at - alarm) < 1.6 then
            local facing = normal.x * dir.x + normal.y * dir.y
            if facing > best then best, front = facing, dir end
        end
    end
    if not front then return end
    local side, fires = vector3(-front.y, front.x, 0.0), {}
    for _, up in ipairs({ -1.2, 1.6 }) do
        for _, s in ipairs({ -8.0, -5.0, -2.2, 2.2, 5.0, 8.0 }) do
            local mid = alarm + side * s + vector3(0.0, 0.0, up)
            local at, normal = ray(mid + front * 7.0, mid - front * 5.0)
            if at and math.abs(normal.z) < 0.4 and #fires < 10 then
                local f = at + normal * 0.15
                fires[#fires + 1] = point(f.x, f.y, f.z, math.deg(math.atan(-normal.x, normal.y)) % 360)
            end
        end
    end
    return #fires > 0 and { fires = fires } or nil
end

-- A roof that somebody can reach from the top of the fire truck: 2.8 to 5.5 metres up, flat, with an edge next to it.
function build.cat(_, pos)
    local list, n = {}, 0
    local base = ground(pos.x, pos.y, pos.z) or pos.z
    for dist = 7.0, 34.0, 3.0 do
        local steps = math.floor(dist * 1.6)
        for i = 1, steps do
            local x, y = around(pos, i * 360 / steps, dist)
            local at, normal = ray(vector3(x, y, base + 30.0), vector3(x, y, base - 2.0))
            n = n + 1
            if n % 40 == 0 then Wait(0) end
            if at and normal.z > 0.93 and at.z - base > 2.8 and at.z - base < 5.5 then
                for a = 0, 270, 90 do
                    local ex, ey = around(at, a, 2.2)
                    local low = ray(vector3(ex, ey, at.z + 1.0), vector3(ex, ey, base - 3.0))
                    if low and at.z - low.z > 2.4 then list[#list + 1] = point(at.x, at.y, at.z, math.random(0, 359) + 0.0) break end
                end
            end
        end
    end
    local owner = footing(vector3(pos.x, pos.y, base), 4.0, 12.0)
    if #list == 0 or not owner then return end
    return { cat = list[math.random(#list)], owner = owner }
end

RegisterNetEvent('rsg-firefighter:client:survey', function(c)
    CreateThread(function()
        local pos = vector3(c.x, c.y, c.z)
        RequestCollisionAtCoord(pos.x, pos.y, pos.z)
        local limit, data = GetGameTimer() + 15000, nil
        repeat
            local ped = PlayerPedId()
            local far = #(GetEntityCoords(ped).xy - pos.xy) > (c.kind == 'house' and 90.0 or 110.0)
            if not far and (c.kind == 'house' or ground(pos.x, pos.y, pos.z)) then
                local ok, res = pcall(build[c.kind], c, pos)
                if ok then data = res else print(('^1[rsg-firefighter] %s: %s^0'):format(c.kind, res)) end
            end
            if not data then Wait(1000) end
        until data or GetGameTimer() > limit
        Callback.await('survey', c.id, data or false)
    end)
end)
