# Catastrophic Ride — notes for AI agents

Roblox racing game (Luau, Rojo). Read `README.md` for the game loop,
`docs/design.md` for principles, track specs, fun targets and the decision
log, and `docs/testing.md` for how to verify changes. This file is the short
version.

## Verify every change

```sh
lune run tests/run.luau      # must stay green; ~1 min
lune run tools/report.luau   # regenerates reports/{forest,ocean,sky}/ (track.svg, summary.md)
```

- Tests run the REAL game modules and server scripts in a mock engine
  (`tests/lib/`). Prefer adding a spec over reasoning about behaviour; write
  the spec first and watch it fail on the bug.
- `R.known(...)` marks a documented bug. When you fix one, the run fails until
  you change that `known` to `it` — do that in the same change.
- Look at `reports/<biome>/track.svg` (render it to PNG if you cannot view
  SVG) after touching map code or track data. "Fun metrics" in
  `summary.md` shows whether a change moved the game toward or away from
  `Constants.FUN_TARGETS`.
- In Studio (MCP): `require(game.ServerScriptService.TestHarness.Runner)`
  → `runRace{ biome = "OCEAN", mode = "run" }` for real physics,
  `runMatch{ biome = "SKY" }` for bot clients. After any Studio playtest,
  `require(game.ServerScriptService.Modules.PlaytestReport).last` holds the
  fun report (also printed at RESULTS); players mark spots with M / N.
- Without MCP (macOS): `python3 tools/studio/sim.py run smoke|core|full`
  runs the saved Studio experiments (`tools/studio/scenarios.json`: races,
  escape tests, bot matches) and writes `reports/studio/`. Run `core` after
  changing driving, maps or track data.

## Where things live

- Track data: `roblox/ReplicatedStorage/Shared/Tracks/{Forest,Ocean,Sky}Track.lua`
  (nodes, widths, walls, triggers and their sizes, scenery positions).
  Shared track parts: `ServerScriptService/Modules/Maps/TrackKit.lua`.
  Biome builders (`Modules/Maps/{Forest,Ocean,Sky}Map.lua`) add scenery only.
  Change numbers in the data file, not the builders.
- Walls come from `TrackGeometry:boundaryRuns`: extended to close the outside
  of every turn, dropped wherever they would stand inside the lane (inside of
  turns). No track crosses itself (a crossing leaves the fence open; SKY's
  old figure-8 let flyers slip out there). `wallGapHalfWidth` > 0 adds doorways
  (currently 0 everywhere: continuous walls). A piece ends where its LANE
  SIDE leaves the lane (`boundaryRuns` `face`, cut found exactly): cut by
  its middle line, its corner stood up to 1.5 studs into the next stretch
  at every bend and cars hugging the wall caught on it (playtest
  2026-11-16; spec "no wall corner sticks into the lane").
- Look of a map or a drop without Studio: `tools/scene_dump.luau` +
  `tools/scene_render.py` (PNG). Layout and where simulated drivers
  slip out: `lune run tools/topview.luau <BIOME>` + `python3 tools/topview.py
  reports/<biome>/topview.json` (top-down PNG, respawns marked). Drift timing: `tools/drift_sim.luau`
  (where each drift was, which paid a turbo). Every flat corner is tight
  (FOREST R 35, OCEAN R 45) with a DriftCorner zone: a wide arc is taken
  flat out and a drift there never slides long enough for a turbo.
- Studio runs are heavy: one small batch at a time, never in parallel with
  another Studio run or the full offline suite.
- Vehicle look: `Modules/VehicleDesign.lua` (car / boat / plane as data:
  parts, slot boxes for the crafted items), built by `Modules/VehicleBuilder`.
  ENGINE, SPECIAL and TAIL boxes are at least `VehicleDesign.SHOWCASE`
  (grown away from what carries them) so every crafted part shows; look:
  `lune run tools/ride_dump.luau <BIOME> "-,Pizza" out.json full`.
  Only the chassis has mass and collision, sized from the stats as before, so
  the look never changes handling. Check a change with
  `lune run tools/vehicle_gallery.luau` (`reports/vehicles/*.svg`, front on
  the left) and `python3 tools/studio/sim.py run vehicles`.
  You ride your BODY item: with one, `VehicleDesign.layout(biome, stats,
  slots)` hides the chassis and body parts (`ride.hide`) and the item is
  stretched over the footprint (at least `VehicleDesign.RIDE_MIN`, so the
  rider does not hide it; wheels / motor, mast and sail / wings, prop and
  tail stay); seat and `onRide` mounts sit on the item's real top.
  Riding, a plane's wings shrink to the item (`RIDE_WING_OVER`) and go
  grey (`ride.recolor`) so the item, not the default plane, shows.
  An item laid down (tip / orient) puts its top to the front (a rocket's
  nose; the old +90° rode them backwards); the spec checks Rocket and
  Soda Bottle.
  `VehicleDesign.RIDE_LOOK` fixes items that ride wrong by default (facing,
  lying down, seat sunk into a tub or onto cushions, `seatAt`: the seat a
  share of the item's real length back from its front). The Toilet stands
  (`yaw = 0`; the best-fit turn laid it on its back) with the seat over the
  bowl (`seatAt`), the tank behind; the gallery report's `fit.profileZ` /
  `profileX` (item top front → back, left → right) tells which end is tall.
  On a ridden car, ENGINE / SPECIAL stay within the item's measured length
  (`fitRide`) and sit on its real surface there (the rocket hung in the air
  past a short toilet). An ability's floating word can be the item's own
  (AbilityConfig `fxLabel`, `EffectFx.play` extra `label`: FLUSH!). Some ENGINE / SPECIAL
  items are rideable too (ItemConfig `ride` = weight and grip as a body;
  `CraftingRules.fits`). See every rideable item as car, boat and plane with
  an avatar seated: `python3 tools/studio/sim.py run gallery` (side and rear
  shots in `reports/vehicles/studio/`, git-ignored: the whole screen; the
  view cropped out of them as contact sheets in `reports/vehicles/gallery/`,
  safe to commit; the screen must be awake and unlocked).
  The HEAD item is the rider's hat (`VehicleDesign.HAT`): built over the
  seat at a seated avatar's head height, moved onto the real head by
  `VehicleBuilder.wearHat` when someone sits (seat Occupant), back by
  `takeOffHat`; the showroom puts it on the avatar copy. A worn hat takes
  the head's Anchored (an anchored hat stays behind when the head moves).
  Quick look: `sim.py run gallery-hats` (report `hats`: offset from the
  head top).
  The MOBILITY item spins where it moves you: the car's four wheels (flush
  with the wheel's outer side, on axles), a boat's side paddle wheels
  (copies round a hub), a propeller in front of each wing nacelle. Mounts
  or parts with `spin` (plain car wheels, the plane's nose propeller too)
  hang on an invisible hub jointed to the chassis by a Motor6D "Spin";
  `StarterPlayerScripts/SpinFx` turns the joint's C0 on every client (never
  the server). The showroom turns them itself (CraftPreview tags each part
  with its hub, attribute SpinHub). Riding, `VehicleDesign.fitRide` moves wheels,
  paddles and propellers against the item's measured box, with axles and
  posts. The boat's mast stands near the bow and the sail runs back to
  just before the deckhouse, sheeted out `VehicleDesign.SHEET` degrees.
  Check: `sim.py run gallery-mobility` (close-ups, report `loose` = parts
  not touching what carries them; the spec checks the same offline);
  the match checks `spin` count cars whose items turned.
  Boats race with the chassis 1 stud over the water (`VehicleDesign.
  WATERLINE`, checked against BiomeConfig): the hull's Keel / ProwSkirt,
  a ridden item's wooden Float, the paddles and the motor leg reach DRAFT
  into it, or the boat and its rider look to hover. A ridden item's seat
  goes down onto its real surface (rays at the collision shape:
  `surfaceUnder`, not the box top of a treadmill's handle or a duck's
  head), up to `SEAT_INTO_CHASSIS` into the invisible chassis. The gallery
  reports `fit.gap` (seat above that surface; > 0.1 floats) and draws the
  water under each boat; `sim.py run gallery-rides` = close-ups of a few.
  Riding, the outboard motor / ENGINE item (flush on the stern, standing on
  the motor leg) and the flag move to the item's back end; the gallery's
  `loose` and the spec check they touch the hull, item or float.
- Driving: `Shared/VehicleController.lua` is the single key → velocity path
  for players (RacingClient), bots and simulators. `Shared/Autopilot.lua` is
  the simulated driver; `Shared/BotBrain.lua` the farming/crafting bot.
- Rules as pure functions: `Shared/FarmingRules.lua` (pickup / contest /
  steal), `Shared/RaceProgress.lua` (progress, respawn), `Shared/RaceMetrics.lua`
  (fun numbers), `Shared/SpeedModifiers.lua` (speed effects).
- All tunable numbers: `Shared/Constants.lua`. No magic numbers in logic.
- Server phase machine: `ServerScriptService/GameManager.lua`. Harness
  overrides come from `Modules/HarnessConfig.lua` and are nil in live games.
- Telemetry: `Modules/Telemetry.lua` (event list in its header).

## Facts that are easy to get wrong

- Only `Modules/VehicleTuning` writes `VehicleSeat.MaxSpeed` / `TurnSpeed`
  during a race (named multipliers). Never save a seat value and restore it
  later: overlapping effects then leave cars permanently fast or slow.
- Harmful effects call `RaceEffects.blocksHit(player)` first (shields,
  Rubber Duck). Enemy abilities target only `_targetable` players.
- Connect Touched handlers once per part (`_once` in RacingManager) and check
  `_active`; connecting on every RACING phase doubles effects from round 2.
- The drive command ramps: acceleration = `ACCEL_BASE + Torque × ACCEL_PER_TORQUE`
  (`Constants.DRIVE`). Reset `VehicleController` state on spawn and respawn.
- Top speed: `Constants.maxSpeedFor(biome, stats)` puts every build within
  ±6% of `Constants.RACE_SPEED[biome].center` (the build must not decide the
  race). VehicleBuilder, the simulators and BotBrain all use it.
- Races start together: cars are held on the grid by `Modules/RaceStart`
  until GO (`RACE_COUNTDOWN` s after RACING begins); the race clock, boosts
  and respawns start at GO. Never unanchor a race car yourself.
- Abilities (E): the server checks the item is in the car's BODY / ENGINE /
  SPECIAL slot (`Shared/AbilitySlots`; VehicleBuilder writes them on the
  model as attributes, RacingClient reads them there) and that the race has
  gone. Every effect that lands on a car calls `Modules/EffectFx.play(key,
  player, ...)` just before it applies: all clients draw it on that car
  (`Shared/EffectLook` + `StarterPlayerScripts/EffectFx`) and the Studio
  harness measures it. A new effect needs an `EffectLook.CAR` entry; a new
  `ScreenEffect` name needs an `EffectLook.SCREEN` entry or a handler.
  Floating words (cars and FarmFx avatars) take their size from
  `EffectLook.TEXT`, one per car (bigger ones overlapped side by side).
- Lift abilities set the chassis attribute `LiftOffset` through
  `Modules/VehicleLift`; an upward BodyForce cannot beat the ride-height
  BodyPosition. Never tween or set a race car's CFrame from a client.
  SKY updrafts (columns on the lane, `SkyTrack.updraftZones`) lift the same
  way (`Constants.UPDRAFT`, once per pass, players and race bots; telemetry
  `updraft`). They used to push with a BodyForce, and two stood 440 studs
  off the lane: they did nothing.
- Car-to-car hits: `RacingManager` resolves every contact with
  `Shared/CarImpact` and sends each driver `RemoteEvents.CarImpact`;
  `VehicleController.knock` adds it to the drive state. A player meeting a
  race bot is a hit too (`_onBotContact`, the bot's half via
  `RaceBots.knock`); without it the player stopped dead as against a wall.
  A seated player's avatar is massless and collides with nothing
  (`Modules/RiderGhost`, every race seat), like a bot's rider: only the
  chassis meets the world (a bot touching the avatar used to be a wall). Never push a race
  car with a second BodyVelocity (it fights `DriveVelocity`; SKY gusts did:
  cars stuck and slid back). Gusts (HazardManager) are sideways knocks to
  players and race bots (`HAZARDS.GUST_KNOCK_PER_FORCE`).
- The race camera is RacingClient's alone (`_updateCamera`, behind the
  chassis' LookVector, which is the nose of car, boat and plane).
  `Modules/CameraController` leaves RACING alone: a second chase cam there
  aimed SKY along RightVector and the view sat ~45° off the plane. Studio
  bot matches report `camera` (camera vs nose angle).
  It comes in front of any solid, opaque, anchored part between the car
  and itself (`Shared/RaceCamera.unblock`; in a bend the outer wall filled
  the screen, playtest 2026-11-16); glass, riders and other cars are
  looked through.
- Drift: one rule, `VehicleController.updateDrift`, for RacingClient,
  RaceSim and the offline sim. While sliding the car travels along
  `state.travelYaw`, so `actualForward` must be measured along
  `VehicleController.travelDir`, not the nose (else the blocked-car clamp
  kills the speed). Mini-turbos are applied by the server (`DriftTurbo`).
- Boost (F): the server keeps the gauge (`Modules/BoostGauge`, full at
  the start, three DriftCorner zones refill it, Backpack fills it) and
  `RequestBoost` needs it full; the client's bar only mirrors it. Race bots
  use the same gauge and boost when going straight with no bend within the
  boost's reach (`Constants.BOTS.RACE.BOOST_*`). The harness player used to
  boost every 5 s on cooldown alone and won every match.
- Ability drops go through `Modules/TrackDrops` (item model on the ground,
  ring, label, hitbox the model's size).
- Client phase timers count down to the `PhaseEndsAt` attribute
  (`Shared/PhaseClock`), not to `Constants.PHASE_DURATION`.
- Handling: `Constants.turnSpeedFor(biome, stats)` maps the stat onto a range.
  SKY is also capped at `VehicleController.SKY_TURN_CAP` (1.8) inside the
  controller; use `VehicleController.turnRate` for the real rate. Planes
  have no grip limit, so every SKY corner must fit the slowest turn at top
  speed (`map_sky` spec "corners a plane can make"; the canyon used to
  need more than the lane and every plane hit the fence).
- Track data `obstacleBand` is the body height band above `trackTop` that
  collides: boats ride over the 1-stud dock, flyers hover at Y 84.
- SKY height (playtest 2026-11-13: planes left over the fence): the climb a
  player adds is held within `Constants.SKY_CLIMB` of cruise height
  (VehicleController, attribute `ClimbApplied`, reset by `resetRide`). The
  hover's BodyPosition beats the invisible lid (Studio: planes went 200 up),
  so the band, not the lid, keeps them in; the fence now reaches into the lid
  (`SkyTrack.wallYHi`), and a player found over it is respawned at once
  (`RaceProgress.overLid`, reason `over_lid`). Studio `escape-sky` adds
  climb cases (gas and climb held into the fence; checks `maxAbove`).
- Stuck players: a car gaining under `Constants.STUCK.MIN_GAIN` in
  `SECONDS` after GO is put back on the road (`RaceProgress.stuckStep`,
  RacingManager, reason `stuck`); before, only bots had this and phone
  players never found the reset icon.
- Touch driving: the gas is automatic and the thumbstick steers in
  proportion; pulled back past `TOUCH_DRIVE.BRAKE_PULL` it brakes
  (`Shared/TouchDrive`, RacingClient; only when no drive key is down).
- Off the lane: a race car more than `Constants.OFF_LANE.MARGIN` studs
  outside its lane for `SECONDS` is respawned (`RaceProgress.offLane` /
  `offLaneStep`, players in RacingManager, bots in RaceBots, reason
  `off_lane`). Boats that slipped out floated on the open sea at the right
  height, so no fall rule saw them. Race bots log `bot_high` (what lifted
  them) when `BOTS.RACE.HIGH_LOG` over the road.
- Race progress is distance along the centerline (`TrackGeometry:progressAt`,
  continuous across kinks), never a raw Z coordinate. Respawns go to
  `RaceProgress.respawnPoint`, on the centerline facing along the track.
- Steals: `DefendSteal` is one call per tap and counts only inside the
  victim's open window (`STEAL_DEFEND_PRESSES` taps defend). One steal at a
  time per thief and per victim; every attempt is logged as `steal_attempt`.
- A full inventory swaps out its weakest item only inside `_giveItem`, when
  the new item is really handed over (logged as `item_drop`); a refused
  pickup or a lost contest must not cost an item.
- The current phase and biome are also `ReplicatedStorage` attributes
  (`Phase`, `Biome`) for client scripts that start after the event went out.
- Craft submissions go through `Shared/CraftingRules.validate` (core slots
  only take their own item type, BODY also an item with `ride`; the rest is
  dropped and logged). The
  crafting screen (`StarterGui/CraftingUI`; `CraftingClient` is not shown)
  sends `CraftDraft` on every change; at the timeout the auto craft keeps the
  draft and fills the rest with `CraftingRules.autoSlots`. Each draft also
  builds a still copy of the vehicle into that player's
  `PlayerGui.CraftPreview` (`Modules/CraftPreview`, the race's
  VehicleBuilder call), which the crafting screen's showroom turns in a
  ViewportFrame with the avatar seated (`sim.py run showroom` screenshots it);
  the screen shows a preview only once all its parts arrived (attribute
  `Parts`): a copy taken early lacked the ridden item. A new item needs
  a line in `Shared/ItemBlurbs`.
- Character poses (FarmFx): avatars may have AnimationConstraint joints and
  no Motor6D; pose through FarmFx's `joint()` handle, never `Motor6D.C0`
  alone.
- Fights (FARMING): `FarmingManager` RequestPunch / SetGuard with the
  pure rules in `FarmingRules.canPunch` / `punch`; knock-outs drop through
  `_dropItem` (reason "knocked_out"). Every fight or steal step is
  broadcast as `RemoteEvents.FarmAction` and drawn by `FarmFx` for all.
  The punch is a jab (2026-11-13, the
  old straight-arm arc read as "waving the arm"): elbows fold with the fists
  up, then the right arm shoots straight out at shoulder height as the elbow
  opens and the shoulder pushes forward (`JAB_OUT`; R6 has no elbow, the
  shoulder push carries it). Your own punch swings at once: FarmingClient turns you to the nearest
  target in reach, sets the LocalPlayer attribute `PunchAt` (FarmFx swings,
  whooshes, lunges) and sends that target as RequestPunch's aim hint
  (taken within RANGE and `FIGHT.ASSIST_ARC`). The echo then draws only
  the hit (POW!). Harness bots punch the same way (PunchAt) and report
  `ownPunch` / `ownKick`. The swing winds up, snaps, holds and comes
  back (FarmFx `SWING`); a landed hit flashes a ball and ring on the
  victim and kicks your view (FOV); the server pushes a hit farm bot
  (`FIGHT.BOT_KNOCKBACK`, a hop of `KNOCK_UP`). Knock-backs are small
  (`KNOCKBACK` 14, the knock-out `KO_KNOCKBACK` ×): 26 sent victims out of
  RANGE and the next punch missed. The server takes the aimed target within
  RANGE + ASSIST_REACH (the client's own reach). A landed punch on someone
  mid-grab breaks the grab (`FIGHT.BREAKS_GRAB`, steal result "punched").
  On your own avatar the Animate script's tracks drowned the posed joints
  (shoulder 117°, arm 15-41° on screen): FarmFx `quietAnim` fades them out
  (and strengthens AnimationConstraint motors) while a swing, kick or
  pick-up plays, put back after the last one. A waist rotation leans
  FORWARD only when negative about X (the old +32° pick-up bow leant back). Pick-ups: the item flies
  into the picker's hands (`PICKUP_FLY`, FarmingManager) and every client
  draws a bow-and-lift (FarmFx `onPickup`). The equipped move's style reaches the client as the
  player attribute `MoveStyle` (ShopHat.refresh).
- Crafting screen info (playtest 2026-11-14: "I can't tell how strong my
  car is or what it does"): under the showroom a grade (S / A / B / C, the
  build's place among every BODY × ENGINE × SPECIAL in the biome) and four
  bars from the race's own numbers (`Shared/RideRating`: maxSpeedFor,
  torqueFor, turnSpeedFor, boost s); the item under the pointer or picked
  shows its change in green / red first. Under the slots, the E abilities in
  E order with their kind (`Shared/AbilityKind`: SPEED / ATTACK / TRAP /
  SHIELD; AbilityManager publishes kind, cooldown and hint as JSON in
  ReplicatedStorage `AbilityInfo`, as AbilityConfig is server only).
- Crafting slots: the screen places an item only where
  `CraftingRules.fits` (else `CraftingRules.whyNot` on the info line);
  picking an item lights the slots it fits.
- Ability strengths are data in `AbilityConfig` (selfSpeed, victimSpeed,
  push, …); `tests/lib/balance.luau` reads the same numbers. After changing
  items, stats or abilities run `lune run tools/balance.luau` and keep
  `Constants.BALANCE_TARGETS` green. Speed buffs stack to `SPEED_STACK_MAX`.
- Shoves (abilities, obstacles) go to the driver as a `CarImpact` knock.
- Every item in every slot it fits, every biome: `tests/specs/item_slots`
  (E abilities with their biome variant land where AbilityConfig says and
  draw a style the EffectFx client has; HEAD / TAIL passives vs a player and
  vs a race bot; MOBILITY bonus). HEAD / TAIL contact passives and the
  Toilet Paper slipstream also work against race bots (RacingManager
  `_onBotContact`, `_slotsOf`): most live races are one player and bots,
  and a Shopping Cart or Cactus did nothing there.
- A server over `MAX_PLAYERS` (the dashboard's server size must be 10; with
  two places that is the race place, the hub is `HUB_MAX_PLAYERS` = 100):
  players past the 10 grid slots get no car and watch (CraftingManager);
  they used to get a car off the track.
- Jumps (FOREST): `VehicleController` flies the car an arcade arc
  (`Constants.DRIVE.JUMP`: up at VY under a lighter GRAVITY, attribute
  "AirT") when the ground under it drops MIN_DROP at once at speed (a
  ramp's lip); `resetRide` ends a jump. Probes ahead also start
  RAMP_PROBE_RISE higher and count only on parts named `JumpRamp_*`, plus
  RAMP_CLEARANCE over them: a ray from the centre started inside the ramp,
  the car hit it and lost half its speed. Studio `race-forest` reports
  `jumps` (approach / launch / landing speed, height, air time, landedOn).
  Gap jumps: track data `gapJumps` (FOREST: one on the S3 climb, ~28 up).
  `TrackKit:buildSurface` cuts the road there, `buildGapJumps` lays the
  spring pad ("SpringPad_<i>", attributes VY / MinSpeed); a car whose
  probes saw a pad launches at its VY and keeps MinSpeed in the air.
  Falling in is a normal "fell" respawn, and `RaceProgress.respawnPoint`
  puts it GAP_RUNUP before the pad. Logs keep off it (`HazardPlan`).
  Checked by `tests/specs/gap_jump` (no floor in the gap, pad, the arc
  clears it with 40 % to spare, respawn before the pad).
- Falling-log spots come from `Shared/HazardPlan` (always a way past; never
  in a corner tighter than `HAZARDS.LOG_CORNER_RADIUS` or just out of it);
  `Autopilot` avoids `state.hazards`. Jump ramps span the whole corridor (a
  narrower wedge's side face snagged cars near the wall). Race bots respawn
  after `BOTS.RACE.STUCK_RESPAWN` s pinned and fire no abilities below
  `MIN_SPEED` (a drop lands in their own way after a respawn).
- Road heights: a track node may be `{ x, z, y }` (road surface Y). Pass
  the car's Y to `TrackGeometry:project` / `progressAt`,
  `RaceProgress.progress` / `respawnPoint` and `Autopilot` state, or a
  road passing over itself (FOREST's spiral) is read on the wrong layer.
  `project` takes a stretch under the car (lane + LAYER_REACH) within
  LAYER_GAP of its height, else the one under it nearest in height (a
  lifted plane once read a stretch 230 studs back and turned round).
  Build things on the road with `TrackKit:segCF` / `trackCF` (they follow
  the height). Suspension rays use `RespectCanCollide = true` (track drops
  do not: OCEAN's water is not solid). Boats (OCEAN) and flyers (SKY)
  hold a height: pass `roadRise = RaceProgress.roadRise(...)` to
  `VehicleController.apply` and call `VehicleController.resetRide` after
  moving a car. A raised stretch's walls / fence stand on the road
  (`TrackKit.RAISED_WALL_DROP`); SKY's lid is per segment
  (`TrackKit:buildCeiling`).
- Phase timers: `GameManager.shortenPhase` (crafting hurry, finish grace).
  A finished car is parked (MaxSpeed 0) and may not respawn; each road has a
  run-off and an end wall (`TrackKit:buildEndWall`).
- Sounds: ids in `Shared/SoundConfig` (only APM / ProSoundEffects /
  DistroKid catalogue ids, which Roblox licenses for every experience),
  played through `Shared/SoundFx.play(key)`; check new ids with
  `python3 tools/studio/sim.py run sounds` (`--set search=[…]` searches
  the Creator Store). Every sound plays through a SoundGroup
  (`SoundConfig.GROUPS`: Music, Ambience, Effects); music stays well under
  the effects and the 🎵 button (SoundClient) mutes it; it stands at
  `GuiService.TopbarInset` (at a fixed X 112 Roblox's newer ☰ / chat
  buttons covered it). In a Studio
  playtest `[` / `]` switch the music through `SoundConfig.TRY` (the
  phase's candidates; Output prints `[MusicTry] …`; the label shows only
  after a press, it used to be in every trailer take) so a person can pick
  by ear; live games never run it. No bangs: GO is a high countdown beep,
  a bump a soft pop at most every `SoundConfig.COLLISION_GAP` s. Two user
  uploads were the bangs heard everywhere (258057783 is an "Explosion",
  on every pickup and item use) and are `SoundConfig.BANNED`; the spec
  rejects crash / explosion titles. Search the Creator Store without
  Studio: `python3 tools/sound_search.py "<words>"` (`--id` names an id). FarmSpawnPoint
  parts are invisible markers.
- Saved progress: `Modules/PlayerStore` (DataStore) holds each player's
  record; `Shared/Progression` the rules (levels, coins, daily streak);
  `ProgressionManager` pays at RESULTS (`RemoteEvents.RewardGranted`,
  leaderstats). A failed load is never saved; bots, harness sessions and
  Studio without API access stay in memory; Studio with it uses its own
  store (`STUDIO_STORE_NAME`), never live players' records. Loading claims
  the record (`_lock`, waits for a server the player just left, takes a
  dead lock over after `LOCK_TRIES`); every write bumps `_n` and a server
  whose record another server wrote since stops saving. Writes for one
  player run one at a time; shop clicks use `saveSoon` (one write per
  `SAVE_SOON` s); BindToClose waits for saves still running. Coin packs
  are granted one receipt at a time per player (buying is refused while one
  is being saved). Add record fields in `Progression.newRecord` (migrate
  fills them in for old saves).
- Never trust a client number (launch audit 2026-10-30): contest presses
  are held to `MAX_PRESS_RATE` a second, defend taps closer than
  `DEFEND_GAP` count once, a guard rests `FIGHT.GUARD_REST` before the next,
  drops wait `DROP_GAP`, drift turbos come a slide apart, never on SKY and
  at most two per drift corner a race, slot tables over `MAX_SLOT_KEYS` are
  refused, the same draft is not rebuilt, abilities and shop calls are
  rate-limited (bucket), and a finish counts only with `FINISH_CREDIT` of
  the road driven at a believable speed (RacingManager `_creditProgress`;
  on in live servers, in harness sessions only with `finishCheck`).
  Abilities are refused once the car finished.
- A phase's map state is one pass (`MapVisibility.applyPhase`, writes only
  what changes; labels in a hidden map's FarmArea / RaceTrack go off). Farm
  items do not bob (anchored; the old per-item Heartbeat replicated a write
  every frame). SKY's fence is 16-stud glass pieces and slow zones one part
  per clear run (14 400 map parts → 5 900). Live servers keep only
  `Telemetry.LIVE_CAPACITY` events.
- Hidden maps are CanTouch / CanQuery false (`MapVisibility`): all three
  maps stand in the place and a hidden one's pads and checkpoints fired
  under the live map. Inactive boost pads carry `Dimmed` so a later
  `show` keeps them dim; RacingManager takes only the live map's pads.
- A phase start that errors goes back to the lobby (`GameManager
  _safely`); race bots that fail to spawn do not skip the race set-up. A
  finisher who leaves stays counted (the race used to end for those still
  driving). Crafting waits only for players still here.
  ReplicatedStorage attribute `Round` counts rounds (with `Phase`, a
  client tells a new phase from a re-sent one).
- Analytics (live servers only): `AnalyticsManager` turns Telemetry events
  (`Telemetry.onRecord`) into Roblox AnalyticsService events through
  `Modules/Analytics` (onboarding funnel, "Round" funnel, coins, levels,
  `ReturnDay`). Retention itself is on the Creator Dashboard. A new step:
  record a Telemetry event, map it there; check engine names with
  `python3 tools/studio/sim.py run api-analytics`.
- Badges: `Modules/Badges` (list, ids from the Creator Dashboard, 0 = off,
  which Telemetry event earns which) and `BadgeManager` (live servers only);
  pictures `assets/badges/` from `tools/store_art.py`. A new badge: a line in
  `Badges.LIST`, a rule in `Badges.forEvent`, a picture in `BADGES`.
- Weather: `Shared/Weather` draws one per round with the biome (GameManager
  `getWeather`, ReplicatedStorage attribute `Weather`; harness sessions get
  "clear" unless the harness arg `weather` names one or "random"). It sets
  lighting over `LightingPresets` and the water look (MapManager,
  `TerrainPainter.waterLook`), changes hazards (`Weather.hazards`: a stormy
  sea floods more and adds gusts, thunder in the sky gusts more) and what
  clients draw (`StarterPlayerScripts/WeatherFx`: rain, lightning flashes,
  headlights on every `Vehicle_*` chassis, a lantern on your avatar at
  night). A weather's lighting may only set properties its biome preset
  sets (else a night stays for the next round; spec `weather`). The
  skybox ignores fog, so overcast weathers also set haze and clouds
  (`Weather.applySky`: an Atmosphere and Terrain Clouds, made while the
  weather lasts). The FARMING toast names it. Look: `sim.py run
  promo-weather` (lighting only, `reports/weather/`); a whole round in a
  storm with the client's WeatherFx: `sim.py run ui-weather`. Gusts per
  weather on real drivers: `lune run tools/gust_sim.luau OCEAN|SKY`.
- Soak: `lune run tools/soak.luau [rounds] [players] [seed]` runs one
  server for many rounds with every server script (random biome and
  weather, bots, an invited friend, the day turning over) and checks
  lighting reset, haze / clouds, storm hazards, the coin ledger, challenge
  state, errors and warnings (`Mock.warnings`). Run it after touching the
  round loop, weather, rewards or challenges.
- Corner notices (`Shared/Notice`, "Challenge done!", "Friend joined!")
  wait while RACING: on a phone the popup covers BOOST / DRIFT.
- Ride show (RESULTS, playtest 2026-11-15 "show off, compare, snapshot"):
  with `RIDE_SHOW.MIN_PLAYERS` players who raced, `RideShowManager` sends
  every player's ride (the parked car model and its slots, RemoteEvents
  `RideShow` open / votes / closed) and `StarterGui/RideShowUI` lays them
  side by side over the results for `SECONDS` (ride and driver via
  `Shared/RideCard` filling the card, the RideRating grade in its corner,
  name and vote under it: with items and bars under a small ride every
  ride looked alike, playtest 2026-11-16); everyone votes the
  funniest but their own (`VoteRide`, `Shared/RideVote`), the winner gets
  `COINS` (telemetry `ride_vote`, in the soak ledger). Counts cross the
  remote as a list (sparse number keys do not). 📸 (`Shared/Snapshot`: a
  full-screen card with the game's name, CaptureService screenshot, then
  the share sheet or the gallery) is on the show and in the crafting
  showroom. Filming (Studio records one client, a lone player gets no
  show): harness `rideShowBots` = n puts n race bots' rides in and they vote,
  `botLoadouts[k]` fixes race bot k's build; the bot client votes through
  RideShowUI (LocalPlayer attribute `RideVoteFor`); `resultsHold` keeps the
  match through the show; `craftShow` gives a loadout bot its loadout's items
  and it builds them on the crafting screen item by item (attributes
  FilmLoadout, CraftPick / CraftPlace). `sim.py run record-bmat`.
  Hall of fame: the vote's winner goes to `Modules/HallOfFame` (the ride
  built still with the winner's own avatar from
  `GetHumanoidDescriptionFromUserId`, their shop hat or crafted HEAD item
  and ride pose) → `ReplicatedStorage.HallOfFame.Winner`, shown turning on
  the lobby's left ("🏆 FUNNIEST RIDE", LobbyUI). Live servers share the
  latest winner through a DataStore (`HallOfFame_v1`, polled every POLL
  s); Studio and harness sessions keep it in memory.
- Legend Rides (2026-11-17, "the vote winner's car in the shop, pricey;
  others envy it, the winner got it free"): the ride show's winner
  (RideShowManager → `Modules/LegendShop.listWinner`) puts their ride on
  sale for `Constants.LEGEND` DAYS or LIMIT copies and owns the original.
  Rules `Shared/LegendRides`; listings and sold counts are one DataStore key
  shared by every server (`Modules/LegendStore`, UpdateAsync, so the last
  copy is sold once; pictures built into `ReplicatedStorage.LegendRides`).
  Bought with coins or the Robux product `Products.LEGEND` (the shop
  remembers the picked listing; sold out by the time Roblox pays → its
  price in coins). Every sale pays the owner ROYALTY coins (at once on the
  same server, the notice naming the buyer and "n/50 sold", else `royalty_<userId>` in the store, claimed when they
  are back: `LegendManager`). Owned rides (`rec.legend`, worn `rec.legendOn`)
  ride round the avatar's waist outside races and results like a ride-on costume
  (a still copy WEAR_LENGTH long, its seat at the waist, massless, seat
  disabled; the 0.5× copy hid between the legs). Shop tab 🚗 Legend; notices `LegendUpdate`.
  Spec `legend_rides`.
- Auto Street and Junk Motors (2026-11-18, "a dealership: buy the car you
  want at a fixed price, not gacha; worn round the waist"): the plaza's
  fence opens at the west gate (`LobbyLayout.GATE_ANGLE`, the Legend pads
  three either side) onto a walled lane and lot (`LobbyLayout.STREET`,
  `onStreet` / `inTown`: LobbyManager's net and respawn checks take both).
  The glass showroom (`LobbyLayout.SHOWROOM`, `carSpot`) shows every
  rideable item as a new car (`Shared/NewCars.catalog`, priced by rarity in
  `Constants.NEW_CARS`), built once at boot into `ReplicatedStorage.NewCars`
  (`Modules/CarDealer.buildStills`, also the shop cards' pictures) and put
  on plinths by `LobbyHub.setNewCars`. Each plinth's prompts (attribute
  `CarAction` "try" / "buy", `Car` = item) go to `CarDealer.prompt`: a
  try-on is worn for TRY_SECONDS, a buy takes the coins, sets `rec.cars`
  and `rec.legendOn = "car:<item>"`. New cars are worn like Legend Rides
  (`LegendShop.worn`) and listed in the shop's 🚗 tab. The salesman is a
  townsperson with `street = true` (off the plaza). Across the road, Junk
  Auto Mart (`LobbyLayout.USED_LOT`, `usedSpot`): every open Legend Ride
  listing (`LegendRides.active(list, now, USED_SLOTS)`, pictures for up to
  KEEP built by LegendStore) parked nose out in back-to-back rows and on
  the parking tower's deck (up a ramp), newest "JUST IN" by the entrance,
  each with a stand in front: the price card and the inspection card
  (builder, biome, votes, sold, days left) with Try on / Buy prompts
  (`LobbyHub.setUsedCars` → `CarDealer.handleUsed`: buying goes through
  `Shop.handle("legend_buy")`, so the copy number and royalty are the
  shop's). Three dealers stand by their offices. The plaza's six pads still
  show the newest six. Spec `auto_street`.
- Junk Grand Prix (2026-11-19, "a bought car earns a race; F1 thrills,
  box box, the release of nearly rolling over"): an open circuit west of
  Auto Street (`Shared/GpLayout`: corners as data, rounded into the
  centerline; `Modules/Maps/GpCircuit` builds road, kerbs, gravel,
  barriers, pit lane, 12 garages, gantry, grandstand, the gate). The
  gate's desk (prompt GpAction "enter") takes only players who own a car
  (`GpCars.ownsAny`); the grandstand is walk-in for anyone
  (`LobbyLayout.STREET.stand`, a gap in the lot's west wall; seats).
  `GpManager`: a garage box (1 … MAX_CARS; bots have 8-12), the ride built
  by VehicleBuilder (`Modules/GpCars`, helmet on), five lights, an out lap
  and `Constants.GP.LAPS` timed laps (`Shared/GpTiming` on the server from
  the car's position: sectors in order, track limits, purple / green /
  yellow), then back at the gate with the best lap on the TOP LAPS board
  (ReplicatedStorage `GpBoard`) and in `rec.gp`. Stopping on your box's
  mark after the timing started is a pit stop (GpEvent "pit", the crew
  drawn for all: "crew"). The car is the build's own: `Shared/GpCar.spec`
  spreads its RideRating bars wide (`Constants.GP`; unlike a round's
  ±1.5 %) and its shape (visible width / height) sets STABILITY: one pure
  step (`GpCar.step`: grip limit, slides, tyre wear, rollover load; kerbs
  lower the limit; a crash throws it over) runs on the driver's client
  (`StarterPlayerScripts/GpClient`, the car's network owner) and for the
  server's bots (`Modules/GpBots` with `Shared/GpDriver`). A rollover lets
  the movers go and physics tumbles the car; the client asks GpAction
  "reset" (the server also resets stuck or flung cars). Open in the hub
  and in a live one-place server (`Shared/TownRides`, 2026-12-14: "open
  them, so people can play just in the town"; harness sessions only with
  `gp`); the race place's desk says it is in Junk Town. One place: while
  everyone in town rides (player attribute GpCar / LugeCart) the lobby
  clock does not run (GameManager counts `TownRides.waiting`); once it
  runs, riders hear WARN s before, no ride starts in the last ENTER_CUTOFF
  s or outside LOBBY, and FARMING ends every ride (reason "round"). Spec
  `town_rides`. Physics check (2026-11-20, "simulated enough? flipping"):
  GpDriver's speed plan is read by distance (`nodeS` / `nodeAt`: nodes are
  8-10 studs apart; read by index / STEP it was up to 48 studs off and the
  bots rolled at the same corner every lap) and slower on worn tyres; it
  sees the other cars (`GpLayout.traffic`, bots and the autopilot): passes
  on the side with room, holds back behind, never moves onto a car
  alongside (bots used to drive into each other and be reset in pairs).
  `Constants.GP.SHAPE` matches the measured cars (`sim.py run gp-drive`,
  gp.shapes: Toilet 0.75 … Pizza 3.6): only the Toilet can go over on the
  road, tall ones on kerbs, flat ones never lift. Going over throws the car
  into a real roll (`GP.TUMBLE`; the old impulse only skidded it on its
  wheels), a car on the gas going nowhere (no reverse) asks the marshals
  after `GP.PINNED` s, an off-grounds car before the timing starts goes back
  to its box. Studio `sim.py run gp-flip` drives past the limit (gp.skill
  1.4): gp_flip / gp_flip_sample (up vector) / gp_flip_end, resets, why a
  lap was spoiled (`gp_invalid`). Offline laps: `lune run tools/gp_sim.luau`
  (also five bots together); layout PNG:
  `lune run tools/gp_layout.luau && python3 tools/gp_layout.py`; Studio:
  `sim.py run gp-drive` (autopilot run, GpClient attribute GpAuto). Spec `gp`.
  The helmet is checked every session step (`GpCars.hasHelmet`): a character that
  respawned just after entering raced bareheaded. Reel footage: `sim.py run record-gp`
  (gp.film: `StarterPlayerScripts/Modules/GpFilm` directs the camera: visor, gantry
  lights, T-cam, trackside telephoto, the face, a forced two-wheel lift and box call on
  lap 2, the crew, the line; the lights wait `gp.hold` s), cut `en-gp` (English
  narration .srt for CapCut TTS; `"hard": true` segments cut without fades;
  `gp.pit` fixes the stop's seconds, the narration names them). The pit stop reads as
  a tyre change (GpClient `pitCrew`: a man kneeling at each wheel with a gun, the old
  tyre off and laid down, a new one with a yellow sidewall on, a stopwatch over the car;
  ten crew round a small car hid the wheels, and GpFilm's crew shot is low at the wheels).
  Cars touching (2026-11-20): GP cars pass through each other (collision
  group GpCar, `GpCars.passThrough`); GpManager finds touching pairs every
  frame (`Shared/CarBump`, `GP.BUMP`) and pushes both (bots `GpBots.knock`,
  players GpEvent "bump" → GpCar `ctx.kick`): a player's car (its client's)
  met a bot's (the server's) as a wall. The lights wait for the client to say
  it sits in its car (GpAction "ready", `GP.READY_WAIT`): the seated root
  leads the car's assembly, and where the client still thought it stood (the
  plaza) the car went at release; a car pulled away all the same goes back
  (telemetry `gp_yank`). The pit lane counts to the garage fronts (a pit lap
  was deleted for track limits). The HUD (Modules/GpHud) is laid out for
  1080 × 640 and scaled down to fit (it covered a small window); while you
  drive the GP or ride the luge `StarterPlayerScripts/TrackFocus` turns the
  town's screens off (NEXT TRACK, players, SHOP …; back on after). The pit
  cam is on the lane side, the tumble cam follows the car. Studio: `gp-contact`
  (two drivers, blind, one on a keyboard, a forced flip: harness `flips`).
- Alpine Luge (2026-11-20, "a luge beside the GP for the cars you buy; not
  F1, a cheerful winding ride down; friends may bump; slip off the side, not
  roll over"): a grassy hill north of Junk Motors, east of the GP
  (`Shared/LugeLayout`: the trough's corners as data, eight legs and seven
  hairpins, its floor never under the hill nor dropping faster than
  MAX_GRADE: trestles there; built by `Modules/Maps/LugeHill`). The ticket
  booth in town (prompt LugeAction "enter", own a car) → `LugeManager`: your
  car at the bottom station, helmet, up the chairlift (anchored, carried
  frame by frame, a hanger to the cable), the gate (two slots, the bell,
  waits for "ready"), down on your client (`Shared/LugeCart`: gravity along
  the trough's grade, roll and air drag, a governor at TOP, the gas only
  paddles, the brake; the U-shaped trough turns a cart near a side back in
  (TROUGH); at a lip a scrape, faster sideways a hop onto the grass (crawl,
  steer back in; the high banked walls outside hairpins hold more), never a
  rollover), past the finish your time (rec.luge), FINISH_HOLD s, the lift
  again; LEAVE back by the booth. Carts pass through each other (group
  LugeCart) and bump through the server (`CarBump`, `LUGE.BUMP`, LugeEvent
  "bump"). Client: `StarterPlayerScripts/LugeClient` + `Modules/LugeHud`
  (it also swings the chairlift's chairs for everyone). Offline: `lune run
  tools/luge_sim.luau` (careful to careless riders, keyboard a moment late,
  two friends), layout PNG `lune run tools/luge_layout.luau && python3
  tools/luge_layout.py`; Studio `sim.py run luge-ride` (two riders, one
  catching the other) and `luge-wild` (careless, keyboards, off the trough).
  Open like the GP (`Shared/TownRides`). Spec `luge`.
  Ad footage: `sim.py run record-luge` (harness luge.film: `StarterPlayerScripts/
  Modules/LugeFilm` directs the camera; luge.crowd: `Modules/LugeCrowd`
  server-driven guests round the hill, luge.follow: one follows the rider
  down and bumps it; luge.whoop throws the rider at a lip once), cut
  `en-luge` (`"look": "vhs"` in cuts.json: a 4:3 picture, sunset titles,
  starburst badges, the VCR's PLAY, a tape's softness, colour bleed, grain,
  scanlines, the camcorder's date; .srt = the announcer for CapCut's TTS); cut `kr-luge` the same in a 90s Korean TV ad's style
  (`"lang": "ko"` with look vhs: gold titles in a red and a white outline, a
  Nanum Brush line, a red starburst, a sky-blue ray card `bg: "burst"`).
- Daily challenges: `Shared/DailyChallenge` (three a UTC day from `POOL`,
  the same everywhere, coins each and `ALL_BONUS`; progress in the record's
  `challenges`), `ChallengeManager` counts Telemetry events
  (`DailyChallenge.eventsOf`), pays and tells the player
  (`ChallengeUpdate`); the results screen shows them (`GetChallenges`).
  A new challenge: a `POOL` line, its event in `eventsOf`.
- Achievements (2026-11-16, "something to show off, a reason to come
  back"): `Shared/Achievements` (lifelong goals, progress in the record's
  `achievements`), `AchievementManager` counts Telemetry events
  (`Achievements.eventsOf`; a win's BODY from SessionManager for Royal
  Flush). Each unlocks a look nobody can buy (Cosmetics items with
  `achievement = key`: hats, a trail, ride poses) and puts it on, awards
  its badge (`Badges` "ach_<key>", pictures from `tools/store_art.py`),
  tells the player (`AchievementUpdate`, a corner notice) and, for each
  avatar item the owner uploaded (`ugc = { { item, id } }`, id 0 = off:
  achievement hats and ride-on toy cars, models from
  `tools/ugc_models.py` in `assets/ugc/`, steps in `docs/ugc.md`), opens
  Roblox's get-item prompt so it is worn outside the game too
  (`AchievementAction` "ugc" again from the shop's 🏆 Awards tab).
  Ride poses (`Shared/RidePoses`, player attribute `RidePose` from
  ShopHat.refresh) are held on seated riders by
  `StarterPlayerScripts/RidePoseFx` (Transform on Stepped, after the
  Animator). A new achievement: a LIST line, its reward item, a badge
  picture (spec `achievements`).
- Friend invites: `Shared/Invite` (INVITE FRIENDS on the lobby list, the
  results screen and while farming (`StarterGui/InviteUI`, next to SHOP /
  ITEMS; on a phone left of the emote icon), Roblox's invite prompt, hidden where invites are not
  allowed) and `InviteManager` + `Modules/Referral`: a friend who joins
  through the invite (join data `ReferredByPlayerId`) and never played a
  round pays the inviter `Constants.INVITE.COINS` (once per friend, record
  `referred`, up to MAX_REWARDED). Telemetry `invite_sent` / `referral`.
- Shop: looks only (`Shared/Cosmetics`: paints recolour VehicleDesign's
  body / accent roles, trails hang on the chassis; no mass or collision).
  `Modules/Shop` buys / equips over the saved record and grants Robux coin
  packs (`Shared/Products`, ids from the Creator Dashboard; 0 = not sold)
  once per PurchaseId and only after the save succeeded.
  `VehicleBuilder.build(…, look)` takes `Cosmetics.look(rec.equipped)`.
  Special rides (`ride`) add material, glow and particles whose Rate the
  client sets from forward speed (`CosmeticFx`, attribute BaseRate). Moves
  only change the punch's look (`style`); gadgets (Smoke Bomb) are one use
  per round (`Constants.GADGETS`, `RemoteEvents.UseGadget`, key T).
  Prices vs earnings: `lune run tools/economy.luau` (reports/economy.md).
  The shop screen (ShopUI, B) opens in every phase but RACING; a buy or
  equip rebuilds the crafting showroom (`CraftPreview.refresh`). It shows
  the phase clock and closes itself when a round starts, for the race and
  once `Constants.SHOP.CRAFT_CLOSE_AT` s before the car is built
  (`Shared/ShopTiming`; the draft is kept either way). Studio: `sim.py run
  shop-ui`. Live lobby: `Constants.LOBBY` (▶ PLAY, `Shared/LobbyStart`).
  Shop cards show each vehicle look on a real car / boat / plane
  (`Modules/ShopPreview`, built at boot into `ReplicatedStorage.ShopPreviews`,
  turned in ViewportFrames; trails as a ribbon). Without Studio: `lune run
  tools/shop_preview_dump.luau <BIOME>` + `tools/scene_render.py`. The results
  screen suggests a buy (`Cosmetics.suggest`) with a SHOP button.
  Race extras (shop "trick" / "taunt", AbilityManager): T throws the
  equipped trick once a race (Bounce Bomb: the nearest car ahead hops via
  VehicleLift and slows, `Constants.RACE_TRICKS`; shields block it), Q
  shows the taunt bubble (`TauntFx`, `Constants.TAUNT`; drivers behind
  the taunter also get it on screen; race bots taunt the player they just
  passed). Studio: `sim.py run race-tricks`. Hats (shop "hat"): parts from
  `Shared/HatDesigns` welded on the avatar's head by `Modules/ShopHat`
  (massless, no collision), hidden while a crafted HEAD item is worn; over
  big hair it sits on the hair (`hairLift`, at most HAIR_LIFT_MAX: the
  Junk Crown vanished in long hair).
- Who races: everyone present when RACING starts except players with the
  `Spectating` attribute (joined during RACING / RESULTS); whoever still has
  no car at GO becomes a spectator. Never count cars at the RACING
  transition: CraftingManager builds them just after it. A running pickup
  contest locks its item for its two players.
- Racers stay in their car: RacingClient turns the humanoid's Jumping state
  off during RACING (Space on a seated humanoid leaves the seat whatever
  its JumpHeight), and `Modules/RaceSeat` (RacingManager, every
  `Constants.RACE_SEAT.CHECK_EVERY`) seats a racer who is out of it again,
  reloads a dead one at once and re-sends VehicleSpawned after a respawn
  (telemetry `reseat`; Studio `eject-ocean`). StarterGui scripts restart on
  a respawn: the HUD turns itself back on when Phase is RACING.
- Race bots have a driver: `Modules/SeatedRider` (also the gallery's rider)
  seats a massless, non-colliding avatar in the bot's car (`Rider`).
- OCEAN's water is Terrain water (`TerrainPlan.WATER`, painted with the
  biome), not parts: race and drop rays set `IgnoreWater = true` (it is
  not ground; boats hold their height). A drop at sea floats at
  `BiomeConfig.waterPlaneY` (+ flood offset) unless a dock is higher
  (`TrackDrops` groundY). waveFlood raises a see-through
  `FloodSurface` sheet only while the sea is up.
- Item guide: `StarterGui/ItemGuideUI` (📖 ITEMS / J, every phase but
  RACING) lists every item by slot with its `ItemBlurbs` line; the first
  pickup of an item in a session shows a NEW card (ItemPickedUp carries
  `item`). A new item needs its ItemBlurbs line (the guide shows it).
- First minute (playbook 2026-11-11): when FARMING starts, each player
  finds a whole car's worth of junk (BODY, ENGINE, SPECIAL) a few steps in
  front (`Shared/StarterItems`, FarmingManager `_giveStarters`,
  `Constants.STARTER`); a player's first round always has the Shopping
  Cart; a Roblox friend in the server (`Modules/FriendsHere`) adds a Rare
  bonus. They are kept for their player RESERVE s (others get "denied:
  reserved", FarmBots skip them, no contest for the owner) and the client
  points at them (`StarterArrow`, remote `StarterItems`). A player not on
  the farm yet (character still loading, joined mid-round) gets theirs on a
  retry every STARTER.RETRY s while MIN_LEFT s remain. The client turns
  you and the camera to them (after the teleport the camera often faced
  you and they lay under the bag); the default camera ignores a CFrame set
  while it runs (back a second later), so it is set while Scriptable for
  one frame. Every pickup
  shows a face-down "???" card that turns over to the ability
  (ItemGuideUI). The results screen's invite reads "MY RIDE VS YOURS?".
  Spec `starter_items`.
  A one-place round starts only when someone presses ▶ PLAY (2027-01-01,
  "let me enjoy Junk Town": a lone player used to be sent to the farm after
  10 s, in Studio after 5 s): `Shared/LobbyStart`, LobbyUI → PlaceAction
  "play" toggles the player attribute WantsPlay; nobody ready, no clock;
  some ready, `LOBBY.FILL_SECONDS`; everyone in town ready, `ALL_READY`
  (riders on the GP / luge not counted; cleared at each LOBBY; a Studio
  Play too, harness sessions keep `lobbyDelay`). The race place (two places)
  still starts by itself (`MAX_WAIT`, FILL_SECONDS once). Spec `lobby`.
- Rare loot (playtest 2026-11-12): picking up or stealing a Rare / Epic
  marks its holder for everyone (`StarterPlayerScripts/RareMark`: icon +
  arrow over the head, a short glow; `Constants.RARE_MARK`), the server
  keeps `data._rareAt` and farm bots within `BOTS.FARM.RARE_CHASE` go for
  them. Bots talk in chat bubbles (`Shared/BotTalk`, FarmBots `say` →
  FarmAction "say" → FarmFx `DisplayBubble`; `BOTS.FARM.TALK` keeps it to
  one line on the farm at a time). Spec `rare_mark`.
- The lobby is Junk Town (2026-11-17, "walk around, chat, see the hall of
  fame, shop, like a Roblox room"; before: a full-screen card, and before
  that a dark "waiting" panel players left within a second): a plaza on a
  floating island far from every track (`Shared/LobbyLayout`, built by
  `Modules/Maps/LobbyHub`, filled by `LobbyManager`). The town round it
  (houses and trees beyond a wooden fence, lamps, benches, the shop,
  barrels, crates, a junk pile, scrap cars) is approved Creator Store models
  (`Shared/LobbyModels`, "it is all rectangles", 2026-11-17): `python3
  tools/studio/store_models.py --set lobby` → `Modules/LobbyModelData`,
  baked by the same StoreModelBake into `ServerStorage.LobbyModels` (Studio
  builds them from data); a missing model falls back to the part-built look.
  Spec `lobby_hub` places stand-ins for them (on the ground or stacked,
  houses outside the fence, nothing overlapping). In LOBBY every race map
  is hidden (MapManager, also once the maps are built at boot): SKY's
  checkpoint labels (AlwaysOnTop, 1 500 studs) floated over the plaza.
  Lobby reel footage: `sim.py run record-lobby` (TestHarness/LobbyFilm:
  the filmer wins the vote, a made-up crowd envies and buys copies;
  camera and walk in StarterPlayerScripts/Modules/LobbyFilmClient; nothing
  is saved, LegendStore.memoryOnly), cut `kr-hof` in cuts.json. The toilet reel (the user's storyboard: a
  plain hangout map, the hall of fame, a dead-serious ad studio, a dance):
  `sim.py run record-toilet` (TestHarness/ToiletAd, Modules/ToiletAdClient),
  cut `kr-toilet`. The statue is `LobbyLayout.WINNER_LENGTH` long whatever
  the ride, its name and the HALL OF FAME header lifted over it (at 2× a
  toilet read as a toy). Everyone
  respawns there (`Player.RespawnLocation` = LobbySpawn): the LOBBY reload,
  joiners during RACING / RESULTS (they watch from it), and a reset on the
  farm (FarmRescue takes them back). A net puts anyone fallen off or over
  the fence back on the spawn. In it: an old TV with the next track and
  the countdown (server text), the hall of fame stage (`HallOfFame.onChanged`
  → setWinner), Legend Rides on pads (`LegendStore.onChanged` → setLegends,
  prompt Opens = "legend"), the trophy room (every achievement's reward,
  Opens = "awards"), the cardboard-box shop (Opens = "shop"), the old
  line-up of junk rides (ReplicatedStorage.LobbyShowcase), and townsfolk
  to talk to (`Shared/LobbyNpcs`, prompt Talk = id; tips that must stay
  true to the game). Clients: `StarterPlayerScripts/LobbyHubClient`
  (opens the shop on a tab, speech box and chat bubbles, idle chatter);
  LobbyUI is only a HUD (countdown, next-track roulette, players, INVITE).
  MapManager gives the lobby clear daylight. Spec `lobby_hub` plays the
  situations (each phase's joiners, resets, falls, whole rounds).
  Someone who joins during a race watches it (`SpectateCam`: behind a car,
  click / tap for the next one).
- Two places (lobby phase 2, 2026-11-17, "a lobby place; a group on a
  start pad goes to a new server together"): `Shared/Places` (HUB = the
  start place, RACE = the round place, 0 = one place as before). GameManager
  sets ReplicatedStorage `PlaceMode` ("single" | "hub" | "race"); in "hub"
  no round ever starts: Junk Town with three start pads where the junk ride
  show stands (`Shared/Departure`, `LobbyHub.departurePads`,
  `DepartureManager`): whoever stands on a pad leaves together
  `DEPART.SECONDS` after the first stepped on, in one TeleportAsync
  (`Modules/PlaceTeleport`; 🏁 RACE = a public race server, 👥 PRIVATE =
  a reserved one). LobbyUI: ▶ PLAY (onto the race pad) in the hub,
  ← JUNK TOWN in the race place (`PlaceAction`). Studio and harness
  sessions always play rounds (teleports do not work there; workspace
  attribute HubTest shows the hub). Spec `places`; steps in
  `docs/launch.md` 2c. Release check of both phases: spec
  `lobby_scenarios` (every phase, R6, full server, crowded pads, leaving
  or failing mid-departure, an hour of the hub with every script) and
  Studio `sim.py run lobby-tour` / `hub-tour` (TestHarness/LobbyTour: a
  bot wearing a Legend Ride pathfinds to every stop; hub: the pads,
  PLAY, the countdown, Studio's refused teleport). The hub also has a
  "coming soon" pad per next series game (`Departure.SOON`,
  `LobbyLayout.SOON`, send nobody). Townsfolk bodies are
  looked through, an invisible post (`LobbyHub.NPC_BLOCK`) blocks the
  way: a half-solid body trapped a walker for good.
- Aimed abilities ("nearest") take the nearest car within
  `ABILITY_REACH.NEAR`, else the car ahead within AHEAD (a leader was never
  hit: Studio, 51 bot abilities, none on the leading player); race bots
  fire them with a car that far.
- Item boxes (2026-11-12, "obstacles too predictable", "the agent still
  wins"): every race lays ROWS rows of "?" boxes at new spots
  (`Shared/BoxPlan`: clear of the grid, finish, ramps, pads, tight corners
  and checkpoint gates; `Modules/MysteryBoxes`, started by RacingManager).
  Driving through one gives a power drawn with the odds of your place
  (`Constants.MYSTERY_BOX.ODDS`: no bomb or zap for the leader), one held at
  a time, used with T before the shop trick (AbilityManager `POWERS`:
  rocket, bomb, oil, shield, zap); race bots use theirs after BOT_USE s.
  Player attributes `BoxPower` (HUD slot left of the boost bar) and `TKey`
  (the T touch button's label, the key strip's row). Boxes spin on the
  clients (`MysteryBoxFx`). Telemetry `box_rows` / `box_pick` / `box_use`;
  `tools/soak.luau` prints the counts (the mock does not drive cars, so
  pickups show only in Studio: `sim.py run bots-forest`). Spec `mystery_box`.
- Free Creator Store models: `python3 tools/model_search.py "<words>" --sheet
  out.png` lists only free, script-free, verified-creator meshes with a
  contact sheet. Nothing goes into the game without the user's approval.
  Approved ones are items (2026-11-13: 22, e.g. Piano, Toilet, Hot Dog):
  `Shared/StoreModels` (name → asset id, creator), then `python3
  tools/studio/store_models.py` reads them in Studio into
  `Modules/StoreModelData` (mesh / texture ids, plain parts, colours),
  which ItemModelPreloader builds like ItemMeshData in Studio only: live
  servers load with CreateMeshPartAsync only meshes the owner owns, so the
  store items were grey cubes live (2026-11-15). Bake them into the published
  place (command bar: `require(game.ServerScriptService.Modules.StoreModelBake)()`,
  then publish; ServerStorage is not Rojo's); the preloader takes them first
  and warns which meshed items fell back to cubes. It refuses models
  with scripts, unions (not rebuildable from data: the first washing
  machine, TV and piano were mostly unions) or a mesh that will not load at
  run time (`--check NAME=ID` tries candidates). Their abilities reuse
  existing effects (AbilityConfig). Look: `sim.py run gallery-store`.
- Arrows on the road are chevrons (`TrackKit.chevron`): a wedge laid flat
  reads as a square from above (SKY's "floating yellow squares"). SKY's
  updrafts are a ForceField cylinder with rising wind (particles follow
  `MapVisibility`). Storms are dusk-dark with thick haze and heavier rain
  (a storm used to be a blue sky with lightning). OCEAN's raised flume is
  water on a blue trough (it was neon on white: glare).
- Moving a player far (FARMING's move onto the farm, FarmRescue) goes through
  `Modules/CharacterMove.to`: the server moves it and the player's client
  moves its own character (`RemoteEvents.PlaceCharacter` →
  `StarterPlayerScripts/PlaceCharacter`). A CFrame set only on the server was
  undone by the client, which simulates its character (live 2026-12-31:
  "dragged back in place"; Studio first-minute: 3 s into FARMING still on
  Junk Town's spawn until FarmRescue). Spec `farm_teleport`. The same for
  LobbyManager's plaza move and fall net, GP / luge exits and Departure's
  PLAY pad: in Studio a character that loaded at the place's old spawn kept
  falling while the server "moved" it. In LOBBY the net catches a fall
  anywhere, not only near the island. Spec `lobby_teleport`.
  Nobody gets a character before the town's spawn stands: the Rojo project
  turns `Players.CharacterAutoLoads` off and `CharacterGate` turns it on once
  `LobbyHub.LobbySpawn` exists (a published place boots for seconds; the
  first player loaded before the town and fell, Studio 2027-01-01). Studio
  `sim.py run spawn-watch` samples each join's first 30 s.
- The farm of each biome is `Shared/FarmBounds` (centre from the track's
  `farm`, wall-to-wall size, floor Y, item area, spawn markers): the map
  builders, `Maps/FarmKit` (invisible walls in FarmArea), FarmingManager
  (item spawns, drops clamped inside), CharacterManager, FarmBots and
  `Modules/FarmRescue` (FARMING: anyone fallen, flung or outside goes back
  to a spawn marker, telemetry `farm_rescue`) all read it. Change the farm
  there, not in a map file (spec `farm_bounds`; FOREST's crop rows and barn
  follow its size). Since 2026-10-30 about 100 × 130, 84 × 112, 88 × 108.
  Studio `sim.py run farm-feel`: one brawler client and three farm bots;
  every sound a client starts is reported (`bot_sound`, with `shopOpen`).
- Racing on a touch screen: BOOST, DRIFT, ITEM (BOMB with a trick, ▲ / ▼ on
  SKY) on the right; reset 🔄 and taunt 😜 are icons top left
  (`TouchLayout.ICONS`, above where the thumbstick starts). Keys held when
  the window loses focus are let go (a Mac's Cmd reads as Ctrl: SKY's dive
  stayed held). Race seats have `HeadsUpDisplay = false`.
- Symbols on screen must be in Montserrat (Gotham) or Twemoji: "✕", "⟲",
  newer emoji (🛟🪄🪣🪤🪵🫖) drew empty boxes; Studio's Noto CJK fallback
  hides the problem. Spec `glyphs` (list in tests/glyphs.txt; add a symbol
  with `python3 tools/glyph_check.py --write`, needs Studio installed).
- Farming on a touch screen: only GRAB, PUNCH, GUARD (and SMOKE with a
  gadget) on the right; DROP is a double tap on a bag slot (FarmingUI: the
  slot turns red "Drop?"), EMOTE the 😀 icon top right (TouchControls), the
  bag two rows of four between the thumbstick and the buttons
  (`TouchLayout.bag`), no Controls button (playtest 2026-10-30: "the farm
  is covered in buttons").
- Farming keys: E grab, hold E steal (`Constants.STEAL_HOLD`, starts while
  held, label over the target), F / left click punch, hold G guard, X drop,
  hold Q emotes, B shop, J item guide. TutorialUI keeps the phase's keys on screen (`KeyStrip`,
  bottom-left, growing up; the SHOP / ITEMS buttons move up clear of it:
  `Shared/SideButtons`; the FARMING toast leaves the keys to the strip,
  CRAFTING and RACING show no toast; FARMING's is one line for
  `TOAST_SECONDS`, and a robbed player gets only ROBBED! over the head, no
  mid-screen line: the farm was covered in text, playtest 2026-11-16). Screen overlaps: `sim.py run
  ui-layout` (a whole round; the bot client reports every visible
  element's box, check `uiOverlap`) and `python3 tools/studio/ui_overlap.py`
  (overlaps at that window and recomputed for 1920×1080 … 1024×640; Roblox's
  top bar, chat and player list as approximate zones). Spots: NEW card
  bottom-right (FARMING only), taunt line bottom-right over the
  speedometer, steal warning mid-screen, E slot right of the boost bar,
  ITEMS in the crafting panel's top-left (SHOP top-right),
  H / F1 opens all. RACING shows no guide toast: the keys are on the
  strip, the objective and tips in RacingClient's RACE START banner under
  the 3-2-1 (the three used to pile up mid-screen).
- Phones (no device needed): touch buttons are placed by the pure
  `Shared/TouchLayout.compute` (TouchControls draws it; right half only,
  over Roblox's jump button, under the race position list, never on the
  thumbstick's left 40 %; race buttons only from GO). `lune run
  tools/phone_layout.luau` checks seven phone / tablet screens (spec
  `phone_layout`); `python3 tools/studio/ui_overlap.py --phone` lays the
  saved ui-layout dump out on them with the buttons and Roblox's mobile
  controls. Things in the bottom right (NEW card, steal warning) stand left
  of `TouchLayout.gridLeft`; on touch-only devices SHOP / ITEMS / Controls
  sit top right (`SideButtons`) and the taunt line top left. Panels fit
  under the top bar with `Shared/ScreenFit` (a UIScale shrinks about the
  AnchorPoint: anchor scaled panels at their centre); `keepReadable`
  keeps scaled text ≥ 9 px. Landscape only (Rojo project).
- Input: gameplay clients take keys through `Shared/KeyInput.began / ended`
  (keyboard, gamepad map, on-screen `TouchControls` buttons), never
  `UserInputService.InputBegan` directly. Touch / gamepad steering comes
  from Roblox's control module move vector (`GetMoveVector`, RacingClient
  `_stickVector`; the seat's ThrottleFloat stayed 0 in a race and a phone
  could not drive), gas / brake also from RT / LT (KeyInput). Layout
  choices for thumbs use `InputHints.touchUI()` (touch-only, or a touch
  screen in use). Try a phone in Studio: Test → Device Simulator, Play,
  tap the screen once (the simulator reports a keyboard). Live-server
  switches and the store page: `docs/launch.md`.
- Catch-up: `Shared/CatchUp` (RacingManager "catchUp" MaxSpeed multiplier
  for cars far behind the leader, never the leader; finish grace
  `CatchUp.graceFor(winner)`). Once every player is in and only bots
  drive, the race ends `BOTS_LEFT_WRAPUP` s later (results show those bots
  as "--"; a lone winner used to wait up to 75 s). A finished player's
  race clock reads "FINISHED #n · k still racing" (`Shared/RaceClockText`,
  ReplicatedStorage `RacersLeft`). The offline match sim uses the same rules
  (second pass + grace cut); compare with `lune run tools/catchup_compare.luau`.
- Race bots (`Modules/RaceBots`): live servers fill the grid to
  this round's head count (`Modules/BotFill`: drawn each FARMING between
  `Constants.BOTS.FILL.MIN` and `MAX`, players + bots; FarmBots and RaceBots
  read the same draw) with server-driven cars (Autopilot +
  VehicleController, hazards via `Shared/RoadHazards`, same catch-up).
  RacingManager counts them as racers and puts them in the live standings
  (`PlayerPositionSync`, raceRank, the lead bonus: without them a lone
  player read "#1" all race); grid slots are drawn again each round
  (`RaceGrid.order`: players always took the front-left ones and won
  nearly every bot race). On a phone-sized screen the HUD list shows the
  top three and you. finishOrder entries have `bot = true`
  and a negative id (ProgressionManager pays only players, but bots take
  places). Harness sessions get bots only with `fillBots`. Grid slots:
  `Modules/RaceGrid`.
- Bots are SessionManager proxies (`SessionManager.addBot`, `bots()`,
  `actors()` = players + bots, `actorById`, `isBot`): a table with UserId,
  Name, isBot, Character. They first farm as NPCs (`Modules/FarmBots`,
  collision group `FarmBot`: bots pass through each other, two that met
  were flung ~30 up; they cannot climb (`HumanoidStateType.Climbing` off;
  players' too in FARMING, FarmingClient): two bots face to face in a
  mutual steal climbed each other and rose together, collision groups or
  not. Bots log `farm_bot_high` over `BOTS.FARM.HIGH_LOG`; Studio
  `sim.py run farm-bots-steal` (bots robbing each other, overrides via the
  harness arg `farmBots`). They hit back, chase a player who hit them or
  anyone who robbed them (`REVENGE_FOR`; bot-on-bot hits only get a swing
  back: feuds left them farming nothing), punch a thief off, weigh rarity (`GREED`), leave an item
  another bot is nearer to, and give up on one they get no closer to
  (`GIVE_UP`, telemetry `give_up`);
  `Constants.BOTS.FARM`) through FarmingManager's own pickup / contest /
  punch / guard / steal / defend functions (they keep a bag slot free to rob
  someone), then race the auto craft of their bag and fire its abilities
  through AbilityManager's handler (`RaceBots.setAbilityHandler`,
  `Constants.BOTS.RACE`). Loop over
  `SessionManager.actors()` where bots take part (targets, contests), and
  never FireClient to a bot (FarmingManager `_fireClient`, AbilityManager
  `_screen`; shoves go to `RaceBots.knock`). Clients find a bot's NPC by the
  tag "FarmBot" and attribute BotUserId.
- Item models: the FBX items are imported in Studio into the published
  place's ServerStorage; `python3 tools/studio/item_meshes.py` copies them
  into `Modules/ItemMeshData` (mesh / texture ids), from which
  `ItemModelPreloader` builds them in any place without an import
  (`AssetService:CreateMeshPartAsync`). Item and car models are
  `ModelStreamingMode.Atomic`.
- Streaming is off (`Workspace.StreamingEnabled = false` in the Rojo
  project): with it on, multi-part item models arrived part by part (looked
  broken) and clients stalled after teleports. Rojo test places never had it.
- Drops (`FarmingManager._dropItem`) land `Constants.DROP_TOSS` studs ahead of
  the dropper and are broadcast as FarmAction "drop" (FarmFx throws the item
  in an arc).
- Player-facing text is English.
- A ScreenGui with `ResetOnSpawn = false` must destroy its old copy at the
  top of its script (the script runs again on every respawn).
- Timed things end on a timer, not on the next client message (contests used
  to wait for one more press and locked items for the round).
- `MapVisibility.restore` must keep a stored `false` (the old
  `x ~= nil and x or true` idiom turned trigger volumes into invisible walls).
- `OnServerInvoke` / `OnInvoke` cannot be read in Roblox, only assigned.
- Lune's `fs` is async: never read files inside mock-managed coroutines
  (the loader caches sources at boot for this reason).
- The offline race sim moves a point at 60 Hz; gates are tested along each
  step's move (a fast car can cross a thin trigger between two steps).

## Release

`docs/launch.md` is the release-day runbook (sync with Rojo into the
published place, publish, Creator Dashboard settings, store page). Store
pictures: `python3 tools/studio/sim.py run promo` (TestHarness/Promo, real
maps and lighting; Device Simulator off) → `assets/store/`, then
`python3 tools/store_art.py` adds the logo and captions → `assets/store/final/`
(what gets uploaded). Chat is the new TextChatService (set
in the Rojo project; the legacy chat scripts errored in Studio clients).
A published place ignores a leftover `HarnessArgs` attribute
(`HarnessConfig`, lobby spec).

Mobile cuts (`mobile-reel` 9:16, `mobile-ad` 16:9 in cuts.json) use takes
`mobile-take1..4`: whole rounds played by touch in Studio's Device Simulator
(iPhone XR) and recorded with `screencapture -v` in 20 s pieces (folder
with take.json, as sim.py writes). Recording them needs Studio frontmost and
the screen unlocked; never send modifier keys while doing it.

Korean voice-over reel (`kr-reel` in cuts.json, `"lang": "ko"`): a label and
title above the footage, the spoken line (`say`) under it; `cut.py build
--clean kr-reel` drops `say` and writes `kr-reel.srt` for CapCut's
text-to-speech. Its ridden-item close-ups come from `sim.py run promo-rides`
(Promo scenes with `reel = true`, → `reports/video/stills/`, never the store
pictures); `record-<biome>-store` records a match with the filmer's car
fixed by `loadouts` (the race camera is behind the car: the item hardly shows).

Trailer videos: `python3 tools/studio/sim.py run record-forest` (also
`record-ocean`, `record-sky`; one at a time, screen unlocked) records the bot
client's window in 10 s pieces; `python3 tools/video/cut.py sheets` shows the
footage every 2 s, `tools/video/cuts.json` is the edit (explainer 16:9, ad
16:9, reel 9:16), `cut.py build` writes `reports/video/*.mp4` (git-ignored,
silent: add music where you post). Needs ffmpeg (`pip install
imageio-ffmpeg`) and Pillow.

A full server (10 players, `Constants.MAX_PLAYERS`; Studio's multiplayer
test stops at 8) is checked offline by `tests/specs/full_server` (three
rounds per biome with every server script).

## What the tests cannot tell you

Real Roblox physics for jumps, waves, updrafts and gusts; car-to-car contact
in a real server; touch controls; network latency; whether it is fun. The
Studio harness covers the first two; playtests with M / N markers cover the
rest.
