# rsg-firefighter

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

A firefighter job, as a public service beside police and medics. Players call the fire department with their phone, and AI callouts keep it busy on a quiet server. The calls follow the game's own firefighter job from A Safehouse in the Hills.

## Calls
| Call | What to do |
| --- | --- |
| Car fire | Put out one or two burning cars. Somebody may be hurt: a medic on duty (rsg-medic) can treat them, or the crew does |
| House fire | Put out the flames on the walls. In most houses somebody is trapped: go in with a gas mask and lead them out |
| Dumpster fire, burning fuel | Put it out |
| Gas leak | Put the gas mask on, find the tank and close the valve |
| Cat on a roof | Climb up, the top of the truck helps, and bring the cat to its owner |
| Call from a citizen | Sent with the Services app of rsg-phone. Go there, sort it out and report it as handled |

## For firefighters
1. Go to a **fire station** (El Burro Heights, Davis or Paleto Bay) and sign up at the door. Switch between jobs with `/jobs`.
2. Choose **Go on duty** at the door. A fire truck appears outside and you get a fire extinguisher.
3. New calls show on your map. Press **G** to take one, or to join one that a colleague has taken (up to four firefighters).
4. Aim the water cannon of the truck at the fire, or use the extinguisher from close by. A fire that is left alone grows again.
5. Press **E** for everything else: treat, close the valve, take the cat, enter a house.
6. **G** puts the gas mask on and off during a call. Smoke and gas take health without it.
7. Everybody who helped is paid when the call is finished, and earns Citizen reputation. Quick work and long drives pay more.
8. Go off duty at the door, or anywhere with `/fireduty`. `/firecancel` leaves a call.

## Install
1. Requires rsg-core 2.20.0 or newer (it has the `fire` job). Add `ensure rsg-firefighter` to server.cfg after rsg-core and rsg-inventory.
2. No database tables. The item `weapon_fireextinguisher` (5,000 g) is added to rsg-inventory when it is missing.
3. Used when they run: rsg-target, rsg-inventory, rsg-phone 1.16.0, rsg-medic, rsg-fuel, rsg-economy 1.5.0, rsg-jobcentre 1.1.0, rsg-reputation 1.3.0 and rsg-anticheat 1.4.1.

Settings: `shared/config.lua` and `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details and for what to check in game.

## Discord log
Uses the shared webhook system of rsg-core, channel `firefighter`. Set `set rsg_webhook_firefighter "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: new firefighters (`Config.LogHire`), going off duty with calls and earnings (`Config.LogDuty`), calls from players (`Config.LogReports`) and, off by default, every finished call (`Config.LogCalls`).

## 1.0.1: fixes
A player who is cuffed or in jail (rsg-police) can no longer work on a call, go into a burning house or get a new truck. An extinguisher that was dropped or given away is replaced after `Config.Extinguisher.again` seconds (300) instead of at once.

## 1.0.2: gas mask
Pressing G again while the mask was still being put on left the mask on the face without protection. The mask you see now always protects. A gas mask from the clothing shop also protects: `Config.Mask.others`.

## Lights and siren
With rsg-sirens running: **Q** lights, **,** siren, **.** next tone, hold **E** for the air horn. Without it, the horn key switches lights and siren together.

## 1.0.3: clean-up
Unused code is gone. Nothing works differently.

## 1.0.4: object gizmo
The action key does nothing while the player places a prop with rsg-gizmo, which uses the same key.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
