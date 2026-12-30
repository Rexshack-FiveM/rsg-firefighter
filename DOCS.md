# rsg-firefighter documentation

## How a call works
1. The server picks a kind (`Config.Calls.chance`) and a place that is `distance` away from a firefighter on duty. There are never more AI callouts than firefighters on duty.
2. When a crew member gets close, their game looks at the place and proposes where the flames, the injured person, the gas tank or the cat fit. The server checks that against the place of the call and shows the result to everybody nearby.
3. The server keeps the strength of every fire (100 points). Games report which fires their water hits; the server works out what that is worth, from the time, the distance and what the player really holds or drives.
4. When everything is dealt with, those who did something and are within `Pay.crewDistance` are paid.

A call goes away when nobody takes it in `answerSeconds`, and ends without pay after `minutes`. Burning cars, flames, people and the cat are drawn by each player's own game and are not networked.

## Settings (`shared/config.lua`)
| Setting | Meaning |
| --- | --- |
| `Job`, `Grade`, `OpenHiring` | Job name in rsg-core, the first grade, whether anybody may sign up |
| `Command`, `ActionCommand`, `ActionKey`, `DropCommand`, `Ace` | `/fireduty`, the key G, `/firecancel` and the permission for `/firetest` |
| `Vehicle`, `VehicleCooldown` | The fire truck |
| `Extinguisher` | The lent item; `false` for the truck only |
| `Calls` | AI callouts: timing, distance, crew size, how often each kind comes up, chance of injured and trapped people |
| `Reports` | Calls from players. The same caller pays once in `sameCallerMinutes`, so it cannot be used to make money |
| `Fire` | How fast water works, its reach, and how fast a fire grows |
| `Seconds`, `Reach` | How long the work with E takes and from how far |
| `Smoke`, `Mask` | Damage without a gas mask, and the mask that is worn |
| `Pay` | See below |
| `Reputation` | Citizen points for a finished call |
| `PanelPosition` | Place of the panel |

`shared/locations.lua` has the stations with their truck bays, the ten houses, the rooms, the cat places and the places for cars, dumpsters, fuel and gas.

## Pay
`base` for the kind + `perKm` (up to `maxKm`) + up to `speed` for a quick job + `person` for a rescue + `hurt` when the crew treated the injured person. With several firefighters each gets `crew` percent. The total goes through the fare multiplier of rsg-economy (ledger reason `job:firefighter`). A medic who treats the injured person gets `Pay.medic` (`job:medic`). The hourly wage is `fire` in rsg-economy.

## Commands
| Command | Who | What |
| --- | --- | --- |
| `/fireduty` | Firefighters | On duty at a station, off duty anywhere |
| `/fireaction` (G) | On duty | Take or join a call; gas mask during a call |
| `/firecancel` | On duty | Leave the call |
| `/firetest [car, house, bin, spill, gas or cat]` | `rsg.admin`, on duty | A call of that kind at once |

## For other resources
- Server: `exports['rsg-firefighter']:Report(coords, text)` makes a call for the crew; returns true when somebody on duty got it.
- Server: `IsOnDuty(src)`, `GetFirefighters()`. Client: `IsOnDuty()`.
- It listens to the server event `rsg-phone:server:alert` of rsg-phone.

## Houses
Going in moves the player to one of the game's own rooms in a world of its own (routing buckets 52000 to 52999), so homes with the same room are not disturbed. Somebody who goes down or whose call ends inside is put back on the street; somebody who logs out inside is put there at the next login.

## Check in game
- The bays and doors of the stations. Only the door of El Burro Heights is from the game itself.
- The flames on the houses, and whether a cat can be reached.
- The water cannon. The game function that says where the water lands is called by number. When it gives nothing, aiming at the fire while the cannon runs counts (`Fire.aimDegrees`).
- The gas mask on your clothing setup (`Config.Mask`).
- The amounts of pay.

## Discord log
Channel `firefighter`: `set rsg_webhook_firefighter "https://..."`. Switches: `LogHire`, `LogDuty`, `LogCalls`, `LogReports`.

## 1.0.1: fixes
A player who is cuffed or in jail (rsg-police) can no longer work on a call, go into a burning house or get a new truck. An extinguisher that was dropped or given away is replaced after `Config.Extinguisher.again` seconds (300) instead of at once.

## 1.0.2: gas mask
Pressing G again while the mask was still being put on left the mask on the face without protection. The mask you see now always protects. A gas mask from the clothing shop also protects: `Config.Mask.others`.

## 1.0.3: clean-up
Unused code is gone. Nothing works differently.

## 1.0.4: object gizmo
The action key does nothing while the player places a prop with rsg-gizmo, which uses the same key.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
