-- What everybody near a call sees: flames, burning cars, gas, the injured, the cat and its owner. Every game draws its own copy of what
-- the server says, so nothing here is networked. Also: water on the flames, and the gas.
local PTFX = 'scr_man_oj'
local PAIN = { dict = 'missfbi5ig_0', clip = 'lyinginpain_loop_steve' }
local scenes = {} -- [id] = what the server says
local drawn = {}  -- [id] = the handles this game made for it
local fading = {} -- things of finished calls that stay for a few seconds
local LINGER = 8000

local function loadPtfx()
    if HasNamedPtfxAssetLoaded(PTFX) then return true end
    RequestNamedPtfxAsset(PTFX)
    local limit = GetGameTimer() + 5000
    while not HasNamedPtfxAssetLoaded(PTFX) and GetGameTimer() < limit do Wait(0) end
    return HasNamedPtfxAssetLoaded(PTFX)
end

-- Starts an effect that keeps going. rot: a heading or a vector3. A game build without the firefighter effects gets plain flames.
function F.effect(name, at, rot, scale)
    if loadPtfx() then
        UseParticleFxAsset(PTFX)
    elseif name:find('flames') or name:find('wreck_back') then
        if not HasNamedPtfxAssetLoaded('core') then RequestNamedPtfxAsset('core') Wait(500) end
        UseParticleFxAsset('core')
        name = 'ent_ray_heli_aprtmnt_l_fire'
    else
        return
    end
    rot = type(rot) == 'number' and vector3(0.0, 0.0, rot) or rot
    local fx = StartParticleFxLoopedAtCoord(name, at.x, at.y, at.z, rot.x, rot.y, rot.z, scale or 1.0, false, false, false, false)
    return fx ~= 0 and fx or nil
end
local function stop(fx) if fx and DoesParticleFxLoopedExist(fx) then StopParticleFxLooped(fx, false) end end
local function level(fx, name, value) if fx and DoesParticleFxLoopedExist(fx) then SetParticleFxLoopedEvolution(fx, name, value + 0.0, false) end end

-- A person who is only there for this player. mood: 'hurt' (lies on the ground) or nil (stands).
function F.person(model, at, mood)
    local hash = F.loadModel(model)
    if not hash then return end
    local ped = CreatePed(4, hash, at.x, at.y, at.z, at.h or 0.0, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(ped) then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    if mood == 'hurt' and F.loadAnim(PAIN.dict) then TaskPlayAnim(ped, PAIN.dict, PAIN.clip, 8.0, -8.0, -1, 1, 0.0, false, false, false) end
    return ped
end
local function drop(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end

---------------------------------------------------------------- drawing
-- linger: the car, the people and the cat stay for a moment, so that they do not vanish in front of the crew.
local function erase(id, linger)
    local d = drawn[id]
    if not d then return end
    drawn[id] = nil
    for _, f in pairs(d.fx) do for _, h in ipairs(f) do stop(h) end end
    if linger then
        fading[d] = true
        SetTimeout(LINGER, function()
            fading[d] = nil
            for _, e in pairs(d.ents) do drop(e) end
        end)
    else
        for _, e in pairs(d.ents) do drop(e) end
    end
    if d.blip and DoesBlipExist(d.blip) then RemoveBlip(d.blip) end
end

local function prop(name, at)
    local hash = F.loadModel(name)
    if not hash then return end
    local obj = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(obj) then return end
    SetEntityHeading(obj, at.h or 0.0)
    PlaceObjectOnGroundProperly(obj)
    SetEntityInvincible(obj, true)
    FreezeEntityPosition(obj, true)
    return obj
end

local function wreck(name, at)
    local hash = F.loadModel(name)
    if not hash then return end
    local veh = CreateVehicle(hash, at.x, at.y, at.z + 0.3, at.h, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(veh) then return end
    SetEntityAsMissionEntity(veh, true, true)
    SetVehicleOnGroundProperly(veh)
    SetVehicleDoorsLocked(veh, 2)
    SetVehicleUndriveable(veh, true)
    SetEntityInvincible(veh, true) -- it burns, but it must not explode under the crew
    SetEntityRenderScorched(veh, true)
    FreezeEntityPosition(veh, true)
    return veh
end

local function some(a, b) -- a list without holes
    local out = {}
    if a then out[1] = a end
    if b then out[#out + 1] = b end
    return out
end

local function flames(s, d, i, f)
    if s.kind == 'car' then
        local name, veh = s.models[i], d.ents['car' .. i]
        local at, rot = veh and GetEntityCoords(veh) or f, veh and GetEntityRotation(veh, 2) or f.h
        return some(F.effect(('scr_man_oj_fire_%s_wreck_back'):format(name), at, rot), F.effect(('scr_man_oj_fire_%s_wreck_front'):format(name), at, rot))
    elseif s.kind == 'house' then return some(F.effect('scr_man_oj_fire_window_flames', f, f.h))
    elseif s.kind == 'bin' then return some(F.effect('scr_man_oj_fire_dumpster_flames', f, f.h, 1.5)) end
    return some(F.effect('scr_man_oj_fire_pool_flames', f, f.h))
end

-- Shows how strong the fires are; a fire that is out stops.
local function strength(s, d)
    for i, f in ipairs(s.fires or {}) do
        local fx = d.fx[i]
        if fx and f.hp <= 0 then
            for _, h in ipairs(fx) do stop(h) end
            d.fx[i] = nil
        elseif fx and d.hp[i] ~= f.hp then
            for _, h in ipairs(fx) do level(h, s.kind == 'spill' and 'burn' or 'intensity', math.max(0.15, f.hp / 100)) end
            d.hp[i] = f.hp
        end
    end
end

local function catPlace(s, d)
    local cat = d.ents.cat
    if not cat or not DoesEntityExist(cat) then return end
    local carrier = s.cat and s.cat.carrier
    if carrier == d.carrier then return end
    d.carrier = carrier
    DetachEntity(cat, true, false)
    FreezeEntityPosition(cat, false)
    if carrier then
        local p = GetPlayerFromServerId(carrier)
        local ped = p ~= -1 and GetPlayerPed(p) or 0
        if ped ~= 0 then
            AttachEntityToEntity(cat, ped, GetPedBoneIndex(ped, 24818), 0.05, 0.32, 0.0, 0.0, 90.0, 90.0, false, false, false, false, 2, true)
        else
            d.carrier = nil -- not there yet: again the next time
        end
    else
        SetEntityCoordsNoOffset(cat, s.cat.x, s.cat.y, s.cat.z + 0.2, false, false, false)
        FreezeEntityPosition(cat, true)
    end
end

local function draw(id, s)
    local d = { fx = {}, hp = {}, ents = {} }
    drawn[id] = d
    -- Loading takes time and the call can end meanwhile: then what was made last goes at once.
    local function keep(key, ent)
        if drawn[id] ~= d then drop(ent) return false end
        d.ents[key] = ent
        return true
    end
    for i, f in ipairs(s.fires or {}) do
        if s.kind == 'car' and not keep('car' .. i, wreck(s.models[i], f)) then return end
        if s.kind == 'bin' and not keep('bin', prop(Config.BinModel, f)) then return end
        if f.hp > 0 then
            local fx = flames(s, d, i, f)
            if drawn[id] ~= d then for _, h in pairs(fx) do stop(h) end return end
            d.fx[i] = fx
        end
    end
    if s.hurt and not keep('hurt', F.person(s.hurt.model, s.hurt, 'hurt')) then return end
    if s.valve then
        if not keep('valve', prop(Config.ValveModel, s.valve)) then return end
        local haze, leak = F.effect('scr_man_oj_fire_gas_haze', s.valve, 0), F.effect('scr_man_oj_fire_gas_leak', vector3(s.valve.x, s.valve.y, s.valve.z + 0.8), s.valve.h)
        for name, value in pairs({ fill = 1.0, height = 0.5, opacity = 1.0 }) do level(haze, name, value) end
        if drawn[id] ~= d then stop(haze) stop(leak) return end
        d.fx.gas = some(haze, leak)
    end
    if s.owner and s.cat then
        if not keep('owner', F.person(s.owner.model, s.owner)) then return end
        local cat = F.person(Config.CatModel, s.cat)
        if not keep('cat', cat) then return end
        d.carrier = false
        d.blip = cat and F.blip(s.cat, 273, 5, 'blip_cat', 0.7) or nil
        catPlace(s, d)
    end
    strength(scenes[id] or s, d) -- what the server said meanwhile
end

CreateThread(function()
    while true do
        local pos, away = GetEntityCoords(PlayerPedId()), F.room ~= nil
        for id, s in pairs(scenes) do
            local gap = #(pos.xy - vector2(s.x, s.y))
            if not drawn[id] and gap < Config.DrawDistance and not away then
                local ok, err = pcall(draw, id, s)
                if not ok then print(('^1[rsg-firefighter] scene: %s^0'):format(err)) end
                break -- loading waits, so the list may have changed
            elseif drawn[id] and (gap > Config.DrawDistance + 30.0 or away) then
                erase(id)
            elseif drawn[id] and s.cat then
                catPlace(s, drawn[id])
            end
        end
        Wait(500)
    end
end)

RegisterNetEvent('rsg-firefighter:client:scene', function(id, new)
    local old = scenes[id]
    scenes[id] = new
    local d = drawn[id]
    if not new then return erase(id, true) end
    if not d or not old then return end
    -- Something was dealt with: take it away, leave the rest.
    if old.hurt and not new.hurt then drop(d.ents.hurt) d.ents.hurt = nil end
    if old.valve and not new.valve then
        for _, h in ipairs(d.fx.gas or {}) do stop(h) end
        d.fx.gas = nil
    end
    strength(new, d)
    if new.cat then catPlace(new, d) end
end)

RegisterNetEvent('rsg-firefighter:client:fires', function(id, hp)
    local s = scenes[id]
    if not s or not s.fires then return end
    for i, f in ipairs(s.fires) do f.hp = hp[i] or f.hp end
    if drawn[id] then strength(s, drawn[id]) end
end)

function F.scene(id) return scenes[id] end
function F.allScenes() return scenes end
function F.carriesCat(id)
    local s = scenes[id]
    return s ~= nil and s.cat ~= nil and s.cat.carrier == GetPlayerServerId(PlayerId())
end

---------------------------------------------------------------- water
-- The game can say where the water of every cannon lands. The two functions have no name in FiveM yet, so they are called by number;
-- when that does not work, looking at the fire while the cannon runs counts as a hit.
local MAX, COORDS = 0x56581E7E219D6263, 0xE61CBD3ED80E7327
local native -- nil: not tried, true, false
local function splashes()
    if native == false then return end
    local ok, list = pcall(function()
        local out = {}
        for i = 0, math.min(Citizen.InvokeNative(MAX, Citizen.ResultAsInteger()) or 0, 32) - 1 do
            local at = Citizen.InvokeNative(COORDS, i, Citizen.ResultAsVector())
            if at and #at > 1.0 then out[#out + 1] = at end
        end
        return out
    end)
    if not ok then native = false return end
    if #list > 0 then native = true end
    return list
end

local function lookingAt(point, degrees)
    local rot, cam = GetGameplayCamRot(2), GetGameplayCamCoord()
    local z, x = math.rad(rot.z), math.rad(rot.x)
    local dir = vector3(-math.sin(z) * math.cos(x), math.cos(z) * math.cos(x), math.sin(x))
    local to = point - cam
    local cos = (dir.x * to.x + dir.y * to.y + dir.z * to.z) / math.max(#to, 0.01)
    return math.deg(math.acos(math.max(-1.0, math.min(1.0, cos)))) <= degrees
end

local function middle(s, f) return vector3(f.x, f.y, f.z + (s.kind == 'house' and 0.3 or s.kind == 'spill' and 0.1 or 0.7)) end

local function hits(s, ped, cannon)
    local out, pos = {}, GetEntityCoords(ped)
    local water = cannon and splashes() or nil
    for i, f in ipairs(s.fires) do
        if f.hp > 0 then
            local at = middle(s, f)
            local gap = #(pos - at)
            if cannon then
                local wet = false
                if native then
                    for _, w in ipairs(water or {}) do if #(w - at) <= Config.Fire.waterRadius then wet = true break end end
                else
                    wet = lookingAt(at, Config.Fire.aimDegrees)
                end
                if wet and gap <= Config.Fire.cannonDistance then out[#out + 1] = i end
            elseif gap <= Config.Fire.extinguisherDistance and lookingAt(at, 25.0) then
                out[#out + 1] = i
            end
        end
    end
    return out
end

CreateThread(function()
    local ext = Config.Extinguisher and joaat(Config.Extinguisher.item.weapon.hash)
    local truck = joaat(Config.Vehicle.model)
    local set, sentAt = {}, 0
    while true do
        local wait, c = 500, F.mine()
        local s = c and scenes[c.id]
        if s and s.fires and drawn[c.id] and not F.busy then
            local ped = PlayerPedId()
            local veh = GetVehiclePedIsIn(ped, false)
            local cannon = veh ~= 0 and GetEntityModel(veh) == truck and GetPedInVehicleSeat(veh, -1) == ped
            local spraying
            wait = 100
            if cannon then
                spraying = IsControlPressed(0, 68) or IsControlPressed(0, 69) or IsControlPressed(0, 114) -- aim, attack
                if not spraying and c.left > 0 and #(GetEntityCoords(ped).xy - vector2(s.x, s.y)) < 60.0 then
                    F.help('help_cannon')
                    wait = 0
                end
            else
                spraying = ext and veh == 0 and GetSelectedPedWeapon(ped) == ext and IsPedShooting(ped)
                if ext and veh == 0 and GetSelectedPedWeapon(ped) == ext and IsControlPressed(0, 24) then spraying = true end
            end
            if spraying then for _, i in ipairs(hits(s, ped, cannon)) do set[i] = true end end
            if next(set) and GetGameTimer() - sentAt >= 500 then
                local list = {}
                for i in pairs(set) do list[#list + 1] = i end
                TriggerServerEvent('rsg-firefighter:server:douse', c.id, list, cannon)
                set, sentAt = {}, GetGameTimer()
            end
        else
            set = {}
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- smoke and gas
CreateThread(function()
    local warned = 0
    while true do
        Wait(Config.Smoke.seconds * 1000)
        local ped, bad = PlayerPedId(), F.room ~= nil and F.room.smoke
        if not F.room then
            local pos = GetEntityCoords(ped)
            for _, s in pairs(scenes) do
                if s.valve and #(pos - vector3(s.valve.x, s.valve.y, s.valve.z)) < Config.Smoke.gasRadius then bad = true end
            end
        end
        if bad and not F.protected() and not IsEntityDead(ped) then
            ApplyDamageToPed(ped, Config.Smoke.damage, false)
            if GetGameTimer() - warned > 15000 then
                warned = GetGameTimer()
                F.notify(F.mine() and 'smoke_mask' or 'smoke_leave', 'warn')
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(drawn) do erase(id) end
    for d in pairs(fading) do for _, e in pairs(d.ents) do drop(e) end end
end)
