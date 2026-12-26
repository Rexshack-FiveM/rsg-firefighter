Config = {}

Config.Job = 'fire'         -- job name in rsg-core Config.Jobs
Config.Grade = 0            -- grade a new firefighter gets
Config.OpenHiring = true    -- anyone may sign up at a station; false: only staff or a boss can give the job

Config.CounterDistance = 3.0 -- metres from the duty point of a station (shared/locations.lua)
Config.UseTarget = true      -- rsg-target at the station; without it a marker and the E key are used
Config.Command = 'fireduty'  -- goes on duty at a station, off duty anywhere (false for none)
Config.Blip = { sprite = 436, colour = 1, scale = 0.8 } -- station blips (false for none)
Config.StartCooldown = 30    -- seconds between going on duty twice

Config.Vehicle = { model = 'firetruk', plate = 'LSFD', fuel = 100 } -- plate: up to 4 letters, a number is added
Config.VehicleCooldown = 60  -- seconds between two fire trucks for the same firefighter

-- The fire extinguisher, lent to every firefighter on duty and taken back afterwards. The item is added when it is missing.
-- again: seconds until one that was dropped or given away is replaced.
Config.Extinguisher = { name = 'weapon_fireextinguisher', again = 300, item = { label = 'Fire extinguisher', weight = 5000, stack = 1,
    weapon = { hash = 'WEAPON_FIREEXTINGUISHER' }, description = 'Puts out small fires. Property of the fire department.' } }

-- Keys and commands.
Config.ActionCommand = 'fireaction' -- takes a call, or puts the gas mask on and off while you are on one
Config.ActionKey = 'G'              -- default key, players can rebind it
Config.DropCommand = 'firecancel'   -- leaves the call you are on (false for none)
Config.Ace = 'rsg.admin'            -- staff permission for /firetest

-- AI callouts, so that there is work on a quiet server. There are never more of them than firefighters on duty.
Config.Calls = {
    enabled = true,
    first = 20,                   -- seconds after the first firefighter goes on duty
    every = { 45, 120 },          -- seconds between the end of one callout and the next
    answerSeconds = 90,           -- nobody took it by then: it goes away
    distance = { 300.0, 3500.0 }, -- metres from a firefighter
    minutes = 20,                 -- not finished by then: the call is over
    crew = 4,                     -- most firefighters on one call
    -- how often each kind comes up. Set one to 0 to turn it off.
    chance = { car = 30, house = 25, bin = 12, spill = 8, gas = 13, cat = 12 },
    injured = 50,                 -- percent of the car fires with somebody hurt
    trapped = 80,                 -- percent of the house fires (where the house can be entered) with somebody inside
}
-- Alerts that players send to the fire department with the Services app of rsg-phone.
Config.Reports = {
    enabled = true,
    minutes = 10,                 -- not taken by then: the report goes away
    distance = 25.0,              -- metres from the place at which it can be reported as handled
    sameCallerMinutes = 30,       -- reports of the same player pay once in this time
}

-- Putting fires out. A fire has 100 points; these are points a second.
Config.Fire = {
    cannon = 30, cannonDistance = 65.0,          -- the water cannon of the truck
    extinguisher = 14, extinguisherDistance = 9.0,
    regrow = 5, regrowSeconds = 10,              -- a fire that still burns grows by this much, this often
    aimDegrees = 9.0,                            -- used when the game cannot say where the water lands: how well you must aim
    waterRadius = 2.5,                           -- metres between the water and the fire
}

Config.Seconds = { treat = 8, valve = 6, cat = 3, owner = 2, person = 5, report = 5 } -- how long each job takes
Config.Reach = 2.5              -- metres, for the same jobs
Config.DrawDistance = 160.0     -- metres from which everybody sees a fire

-- Smoke in a burning house and gas take health from anybody without a gas mask.
Config.Smoke = { damage = 4, seconds = 2, gasRadius = 9.0 }
Config.Mask = { drawable = 46, texture = 0, -- mask of the freemode characters (component 1)
    others = { 38, 129 } } -- masks from the clothing shops that protect as well; add the numbers of your own gas masks

-- Pay in dollars. rsg-economy's fare multiplier is applied on top. The hourly wage is in rsg-economy Config.Payroll.
Config.Pay = {
    to = 'bank',                -- 'cash' or 'bank'
    base = { car = 60, house = 95, bin = 45, spill = 55, gas = 70, cat = 60, report = 40 },
    perKm = 12, maxKm = 6,      -- straight line from where the call was taken to the place
    speed = 40, speedMinutes = 10, -- extra for a quick job: falls to nothing over this many minutes
    person = 50,                -- somebody brought out of a burning house
    hurt = 35,                  -- somebody helped at a car fire by the crew itself
    medic = 60,                 -- a medic of rsg-medic who treats them instead
    crew = 75,                  -- percent for each firefighter when several worked on the call
    crewDistance = 90.0,        -- metres from the place at the end; only those who did something are paid
}

-- Reputation for honest work (needs rsg-reputation; its daily limits apply). false for none.
Config.Reputation = { track = 'citizen', call = 3 }

Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

-- Discord log (rsg-core webhook channel "firefighter").
Config.LogHire = true
Config.LogDuty = true     -- one entry when a firefighter goes off duty: calls and earnings
Config.LogCalls = false   -- one entry for every finished call
Config.LogReports = true  -- players calling the fire department
