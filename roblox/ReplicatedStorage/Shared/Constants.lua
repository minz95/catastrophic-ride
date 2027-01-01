-- Constants.lua
-- Single source of truth for all game-wide values.
-- Every other module must read from here — no magic numbers in logic files.
-- Resolves: Issue #2, #63

local Constants = {}

-- ─── Phase Names ──────────────────────────────────────────────────────────────
Constants.PHASES = {
	LOBBY    = "LOBBY",
	FARMING  = "FARMING",
	CRAFTING = "CRAFTING",
	RACING   = "RACING",
	RESULTS  = "RESULTS",
}

-- ─── Phase Durations (seconds) ────────────────────────────────────────────────
-- FARMING: 90s gives 30s competition window after initial collection
-- CRAFTING: 120s for 6-slot assignment + strategy time (Issue #63)
Constants.PHASE_DURATION = {
	FARMING  = 90,
	CRAFTING = 120,
	RACING   = nil, -- ends on finish, timeout below
	RESULTS  = 30,
}
-- Idle time (2026-10-22, from the Studio match reports): with 100 items for
-- 4 players every inventory was full 15–50 s into FARMING; ready crafters
-- waited for the slowest one up to 2 min; finished racers waited up to the
-- 240 s timeout for the last car.
Constants.FARM_SUPPLY = {
	BASE = 12, PER_PLAYER = 6,        -- items at the start: BASE + PER_PLAYER × players (≤ ITEM_SPAWN_COUNT)
	WAVES = {                         -- more items later, rarer ones (at = share of the phase)
		{ at = 0.35, perPlayer = 1.5, dist = { Common = 30, Uncommon = 35, Rare = 25, Epic = 10 } },
		{ at = 0.65, perPlayer = 1.5, dist = { Common = 15, Uncommon = 35, Rare = 35, Epic = 15 } },
	},
}
function Constants.farmSupply(players)
	local F = Constants.FARM_SUPPLY
	return math.min(Constants.ITEM_SPAWN_COUNT, F.BASE + F.PER_PLAYER * math.max(players or 1, 1))
end
-- Half the players submitted → the rest get 40 s. Estimated (keystroke model,
-- 2026-10-23): an experienced player crafts in 35–50 s, a first-timer in
-- 60–90 s; with 25 s a first-timer was cut off around 65 s.
Constants.CRAFT_HURRY  = { SHARE = 0.5, SECONDS = 40 }
-- s the others get after the winner crosses the line. 45 = FUN_TARGETS
-- finishSpread: a novice is ~1.35× the winner's time, 30-40 s on the
-- 2026-10-22 tracks (30 s cut the Studio SKY novice short)
Constants.FINISH_GRACE = 45
-- …at least; after a slow winner it grows to FINISH_GRACE_SHARE of the
-- winner's time (capped): a fast winner (92 s, Studio 2026-10-23) left the
-- novice 170 studs short with a flat 45 s. Shared/CatchUp.graceFor.
Constants.FINISH_GRACE_SHARE = 0.5
Constants.FINISH_GRACE_MAX   = 75
-- s the race goes on once every player is in and only bots still drive
-- (playtest 2026-11-15: a lone winner waited up to 75 s for bots)
Constants.BOTS_LEFT_WRAPUP = 5
-- Catch-up: a car GAP_START studs or more behind the leader gets up to
-- +MAX top speed, full at GAP_FULL studs (Shared/CatchUp, RacingManager).
-- The leader never gets it, so a build or a driver still wins on merit.
Constants.CATCH_UP = { GAP_START = 60, GAP_FULL = 400, MAX = 0.12 }
-- Racers stay in their car (Modules/RaceSeat): a driver out of the seat (a
-- respawned character, a jump the client did not stop) is put back after
-- RESEAT_AFTER s; checked every CHECK_EVERY s.
Constants.RACE_SEAT = { RESEAT_AFTER = 0.3, CHECK_EVERY = 0.25 }
Constants.RACE_COUNTDOWN = 4 -- s from RACING to GO (cars spawn and seat, then 3-2-1); Modules/RaceStart
Constants.RACING_TIMEOUT = 240 -- failsafe; the slowest build with a novice driver needs ~180 s on the 2026-10-20 tracks

-- ─── Player / Session ─────────────────────────────────────────────────────────
Constants.MAX_PLAYERS    = 10
Constants.SKIN_COUNT     = 10   -- must match ServerStorage/CharacterSkins count
Constants.MIN_TO_START   = 2    -- race place: with this many players the lobby counts down LOBBY.FILL_SECONDS
Constants.SOLO_TEST_MODE = false -- true: start 5 s after the first player, print the balance audit (local testing only)
-- Live lobby (Shared/LobbyStart): no clock until someone presses ▶ PLAY;
-- then FILL_SECONDS for the others, or ALL_READY once everyone in town
-- pressed it (2027-01-01: the old 10 s lone wait left no time for Junk Town).
-- The race place (two places) still starts by itself: a lone player after
-- MAX_WAIT, MIN_TO_START players after FILL_SECONDS (set once).
Constants.LOBBY = { ALL_READY = 5, FILL_SECONDS = 15, MAX_WAIT = 10 }

-- Start pads in the hub place (Shared/Places, Shared/Departure,
-- DepartureManager): whoever stands on a pad leaves together SECONDS after
-- the first stepped on (a pad empties: the clock stops). RADIUS / HEIGHT:
-- the space over a pad that counts. PENDING: s a player sent off is not
-- sent again (the teleport is loading). GAP: s between two PlaceAction calls.
Constants.DEPART = { SECONDS = 8, RADIUS = 5, HEIGHT = 8, PENDING = 30, CHECK = 0.25, GAP = 1.5 }
-- The hub place's server size (Creator Dashboard → the start place →
-- Server size): Junk Town for everyone, no race grid (2026-11-18, "100 in
-- town"). The race place stays at MAX_PLAYERS (its grid).
Constants.HUB_MAX_PLAYERS = 100

-- The shop screen (ShopUI, rules in Shared/ShopTiming) shows the phase
-- clock; under WARN_AT s it turns red. In CRAFTING it closes itself once at
-- CRAFT_CLOSE_AT s left so the player can finish the car (the draft is kept
-- either way); it closes when a round starts (FARMING) and for RACING.
Constants.SHOP = { WARN_AT = 10, CRAFT_CLOSE_AT = 12, NOTICE_SECONDS = 4 }

-- ─── Ride show (RESULTS, Modules/RideShowManager, StarterGui/RideShowUI) ──
-- With MIN_PLAYERS or more players who raced, the results open with every
-- player's ride side by side (grade and bars to compare) for SECONDS; each
-- votes for the funniest one but their own, the winner gets COINS.
Constants.RIDE_SHOW = { MIN_PLAYERS = 2, SECONDS = 12, COINS = 30, VOTE_GAP = 0.3, WINNER_SHOWN = 3 }

-- Legend Rides (2026-11-17, "the winner's own car in the shop, pricey, and
-- they got it for free"): a ride show winner's ride goes on sale for DAYS
-- days or LIMIT copies, whichever ends first (Shared/LegendRides,
-- Modules/LegendStore). COINS buys one (or the Robux product
-- Products.LEGEND); each sale pays the original's owner ROYALTY coins.
-- Owned rides are worn round the waist outside races like a ride-on
-- costume: WEAR_LENGTH studs long, the seat at the waist.
-- SHOWN: listings in the shop at a time; POLL: s between store reads.
Constants.LEGEND = { COINS = 2500, LIMIT = 50, DAYS = 7, ROYALTY = 250, WEAR_LENGTH = 5.5, SHOWN = 6, POLL = 60,
	KEEP = 30 }

-- ─── New cars (Shared/NewCars, Modules/CarDealer) ─────────────────────────
-- Junk Motors on Auto Street (2026-11-18, "a dealership where you buy the
-- car you want at a fixed price, not gacha"): every rideable item as a new
-- car, priced by rarity in coins, worn round the waist like a Legend Ride.
-- TRY_SECONDS: a try-on lasts this long; SHOW_LENGTH: studs a car on the
-- showroom floor is long.
Constants.NEW_CARS = {
	PRICE = { Common = 500, Uncommon = 800, Rare = 1200, Epic = 2000 },
	TRY_SECONDS = 15,
	SHOW_LENGTH = 6.5,
}

-- ─── Junk Grand Prix (Shared/GpLayout, GpCar, GpTiming; GpManager) ──────────
-- The town's open circuit for players who own a car. Unlike a round's race
-- (RACE_SPEED: every build within ±1.5 %), the car's build decides a lot
-- here: its RideRating bars (FOREST) are spread over TOP / ACCEL / GRIP, and
-- its shape (width over height) over STABILITY. Speeds in studs/s.
Constants.GP = {
	LAPS = 3,                 -- timed laps after the out lap, then back to town
	MAX_CARS = 7,             -- players on the circuit at once (boxes 1-7; the bots have 8-12)
	BOTS = 5,                 -- always lapping
	TOP = { 95, 155 },        -- top speed: the worst … best speed bar
	ACCEL = { 24, 54 },       -- from standstill, studs/s²: the accel bar
	GRIP = { 58, 98 },        -- lateral grip, studs/s²: the handling bar
	BRAKE = 82,
	TURN = 2.4,               -- rad/s the nose can turn at low speed
	OVERDRIVE = 1.45,         -- steering can ask this much more than the grip (and slide)
	OVERSTEER = 1.25,         -- the nose turns this much past the grip while sliding
	TRAVEL_FOLLOW = 9,        -- how fast the path follows the nose within the grip
	SLIDE_SCRUB = 55,         -- speed lost per radian of slide per second
	DRAG = 0.12,              -- coasting: share of top speed lost per second
	CRAWL = 18,               -- grass and gravel never slow a car below this
	STABILITY = { 0.92, 1.5 },-- rollover margin over the grip: tall narrow … low wide
	SHAPE = { 0.7, 1.7 },     -- width / height that maps onto STABILITY (Studio 2026-11-20: the 35 cars measure 0.75 Toilet … 3.6 Pizza; at 0.55 even the Toilet could not roll on the road)
	FLIP_HOLD = 0.3,          -- s over the rollover limit before it goes over
	LIFT_AT = 0.85,           -- share of the rollover limit where a wheel lifts (warning)
	LEAN = 0.14,              -- body roll at the grip limit (rad)
	LIFT_LEAN = 0.42,         -- body roll with a wheel up (rad)
	CRASH_DROP = 48,          -- speed lost in one hit that throws the car over
	TYRE = { MIN_GRIP = 0.5, BASE = 0.004, LOAD = 0.012, SLIDE = 0.03, BOX_AT = 0.45 },
	SURFACE = {               -- grip × / rollover limit × / extra drag / top speed ×
		road   = { grip = 1,    roll = 1,    drag = 0,  top = 1 },
		kerb   = { grip = 0.92, roll = 0.8,  drag = 0,  top = 1 },
		grass  = { grip = 0.55, roll = 1,    drag = 25, top = 0.55 },
		gravel = { grip = 0.4,  roll = 0.9,  drag = 60, top = 0.35 },
		pit    = { grip = 1,    roll = 1,    drag = 0,  top = 1 },
	},
	TRACK_LIMIT = 21,         -- |lateral| past this (road half 14 + kerb + a car) spoils the lap
	PIT_LIMIT = 45,
	PIT_STOP = 2.4,           -- s for the crew, plus up to PIT_JITTER
	PIT_JITTER = 0.6,
	PIT_STOP_RADIUS = 6,      -- studs from the box mark, under PIT_STOP_SPEED
	PIT_STOP_SPEED = 6,
	LIGHTS = { STEP = 0.8, HOLD = { 0.4, 1.4 } },   -- five red lights, then out
	RESET_SETTLED = 2.2,      -- s at rest upside down before the marshals put it back
	RESET_MAX = 5,            -- s after a flip at most
	STUCK = 8,                -- s without progress → back on the road
	PINNED = 3,               -- s on the gas without moving (nose in the armco: no reverse) → the marshals
	-- car-to-car touches (Shared/CarBump, GpManager): the cars pass through
	-- each other physically and the server pushes them apart; a player's car
	-- (its client's) used to meet a bot's (the server's) as a wall
	BUMP = { RESTITUTION = 0.5, MIN_PUSH = 3, MAX_PUSH = 20, GAP = 0.3 },
	READY_WAIT = 2,           -- s the lights may wait for the client to say it sits in its car
	-- going over: the movers let go and the car is thrown into a roll (Studio
	-- gp-flip 2026-11-20: at SPIN 7 / UP 20 it was 0.2 s in the air, turned
	-- under 30° and slid on its wheels; every "rollover" read as a skid)
	TUMBLE = { SPIN = 10, UP = 34, SIDE = 10, YAW = 1.5 },
	KMH = 2.1,                -- shown speed = studs/s × KMH
	GEARS = 8,
	BOT_PIT_EVERY = 6,        -- laps
	BOT_SKILL = { 0.86, 0.97 },
	BOARD = 10,               -- best laps on the board
	DONE_SECONDS = 7,         -- the results card, then back to town
}

-- ─── Alpine Luge (2026-11-20: "a luge corner beside it for the cars you buy;
-- not F1 thrills but a cheerful ride down a winding road; friends may bump,
-- a cart does not roll over but may slip off the side") ───────────────────
-- Shared/LugeLayout (the hill, the trough, the chairlift), Shared/LugeCart
-- (one pure step: gravity down the trough, brake, steering, the lips),
-- LugeManager (sessions), StarterPlayerScripts/LugeClient.
Constants.LUGE = {
	WIDTH = 12,               -- the trough between its lips
	GRAVITY = 200,            -- pull along the trough: × its grade (Roblox gravity ≈ 196)
	ROLL = 1.8,               -- rolling resistance, studs/s²
	DRAG = 0.003,            -- air: × speed²
	TOP = 50,                 -- the cart's governor (a round's cars ~ 60-80, the GP 100+)
	PUSH = { ACCEL = 7, UNTIL = 14 },   -- the gas paddles, only slowly (the start, the run-out)
	BRAKE = 38,
	GRIP = { 30, 40 },        -- sideways grip, studs/s²: the handling bar
	TURN = 2.2,               -- rad/s the nose turns at a crawl
	OVERDRIVE = 1.4,          -- steering asks this much over the grip (a slide)
	OVERSTEER = 1.3,          -- the nose turns this much past the path while sliding
	TRAVEL_FOLLOW = 7,        -- how fast the path follows the nose within the grip
	SLIDE_SCRUB = 26,         -- speed lost per radian of slide per second
	LEAN = 0.16,              -- rad the cart leans into a bend at the grip
	BOUNCE = 0.35,            -- share of the sideways speed kept off a lip
	SCRAPE = 0.05,            -- share of the speed lost scraping a lip
	HOP = { LOW = 9, HIGH = 14 },    -- sideways speed that carries a cart over a lip (low; the high, banked outside of a hairpin)
	HIGH_LIP_RADIUS = 20,     -- bends tighter than this (the hairpins) have a high, banked lip outside
	TROUGH = { CENTER = 1, GUIDE = 7 },   -- the U-shaped trough turns a cart near a side back in: wanted sideways speed per stud out, how hard
	ALIGN = 3,                -- rad/s the nose swings back along the trough after a bounce
	ALIGN_SECONDS = 0.45,
	OFF = { GRIP = 0.6, DRAG = 26, TOP = 12, GRAVITY = 0.5, RESET = 8, FAR = 16 },   -- on the grass beside it: slowed to a crawl (DRAG above TOP), half the hill's pull; steer back in
	BUMP = { RESTITUTION = 0.5, MIN_PUSH = 2.5, MAX_PUSH = 9, GAP = 0.35 },   -- friendly: a hard ram (closing 17, Studio luge-wild) knocked both off a trestle at 16
	LIFT_SPEED = 22,          -- studs/s up the chairlift
	START_HOLD = 2.5,         -- s at the gate before the bar lifts
	FINISH_HOLD = 3,          -- s past the line before the chairlift takes the cart again
	MAX_CARTS = 10,
	STUCK = 8,                -- s without progress → back in the trough
	PINNED = 3,               -- s on the gas going nowhere → the marshals
	READY_WAIT = 2,           -- s the gate waits for the client to say it sits in its cart
	KMH = 2.1,
}

-- ─── Friend invites (Shared/Invite button, Modules/Referral) ─────────────
-- A friend who joins through your invite for the first time (never played
-- a round) pays you COINS, for up to MAX_REWARDED friends.
Constants.INVITE = {
	COINS = 100,
	MAX_REWARDED = 20,
	PROMPT = "My junk ride vs yours: come race me in Catastrophic Ride!",
	REPORT_GAP = 2,      -- s between two InviteSent reports a player may send
	MAX_REPORT = 50,     -- friends counted in one report
}

-- ─── Starter junk (Shared/StarterItems, FarmingManager) ─────────────────
-- When FARMING starts, BODY + ENGINE + SPECIAL items wait DIST studs in
-- front of each player, SPREAD apart (one more, rarer, with a Roblox
-- friend in the server), kept for that player RESERVE s. AFTER: s after
-- the phase starts (players are moved to the farm spawns 0.5 s in). A
-- player not on the farm yet (still loading, joined mid-round) is tried
-- again every RETRY s while MIN_LEFT s of FARMING remain.
Constants.STARTER = { DIST = 10, SPREAD = 7, RESERVE = 25, AFTER = 1.2, RETRY = 1, MIN_LEFT = 15 }

-- ─── Inventory ────────────────────────────────────────────────────────────────
Constants.INVENTORY_SIZE       = 8
Constants.STEAL_DISABLE_BEFORE = 5   -- seconds before CRAFTING that stealing locks

-- ─── Item World ───────────────────────────────────────────────────────────────
Constants.ITEM_SPAWN_COUNT = 100
Constants.PICKUP_RANGE     = 10  -- studs
Constants.DROP_TOSS        = 5   -- studs ahead of the dropper a dropped item lands (FarmFx animates the throw)
Constants.STEAL_RANGE      = 5   -- studs

-- ─── Crafting Slots ───────────────────────────────────────────────────────────
Constants.CRAFT_SLOTS = {
	BODY     = "BODY",
	ENGINE   = "ENGINE",
	SPECIAL  = "SPECIAL",
	MOBILITY = "MOBILITY", -- biome-specific: WHEELS / SAIL / WINGS
	HEAD     = "HEAD",
	TAIL     = "TAIL",
}
Constants.MOBILITY_SLOT_NAMES = {
	FOREST = "WHEELS",
	OCEAN  = "SAIL",
	SKY    = "WINGS",
}
Constants.MOBILITY_EMPTY_PENALTY = 0.30  -- 30% reduction to biome core stat

-- ─── Vehicle / Track ──────────────────────────────────────────────────────────
-- Per-biome track dimensions. Races run along -Z from zStart to zFinish.
-- Lengths derived from the per-biome racetrack spec (90s playtime × avg speed):
--   FOREST 4700-stud path / 2600-stud Z-extent (figure-3 + U-bend, path/Z ~1.8)
--   OCEAN  3400-stud path / 2100-stud Z-extent (arc-S + U-bend,    path/Z ~1.6)
--   SKY    7000-stud path / 3500-stud Z-extent (two cloud bends,   path/Z ~2.0)
Constants.TRACK = {
	FOREST = { zStart = 600,  zFinish = -3050, width = 40 },
	OCEAN  = { zStart = 600,  zFinish = -2800, width = 60 },
	SKY    = { zStart = 1500, zFinish = -2000, width = 50 },
}

function Constants.getTrackLength(biome)
	local t = Constants.TRACK[biome]
	assert(t, "Constants.getTrackLength: unknown biome " .. tostring(biome))
	return t.zStart - t.zFinish
end

-- ─── Racing ───────────────────────────────────────────────────────────────────
Constants.BOOST_DURATION   = 2    -- seconds
Constants.BOOST_MULTIPLIER = 1.5
Constants.BOOST_COOLDOWN   = 5
-- Speed buffs (boost, pads, turbos, abilities) multiply, but the product of
-- the ones above 1 is capped at this (SpeedModifiers): a Rocket on a boost
-- on a pad used to reach ×8 and pass through walls.
Constants.SPEED_STACK_MAX  = 2.0
Constants.POSITION_SYNC_RATE = 0.5  -- seconds between PlayerPositionSync broadcasts

-- ─── Fun as numbers (Shared/RaceMetrics, tools/report.luau, PlaytestReport) ──
-- Starting targets, not truths: playtests decide. A report marks each value
-- inside / outside its range so a change can be judged against them.
Constants.FUN = {
	PROGRESS_EVERY = 1,   -- s between race_progress telemetry samples
	MARK_COOLDOWN  = 1,   -- s between playtest markers from one player
}
Constants.FUN_TARGETS = {
	winnerTime   = { min = 60,  max = 120, why = "a race should take about 90 s" },
	finishRate   = { min = 0.9,            why = "almost everyone finishes" },
	finishSpread = {            max = 45,  why = "nobody waits long for the last car" },
	leadChanges  = { min = 1,              why = "the lead changes at least once" },
	closeShare   = { min = 0.25,           why = "the top two race each other a quarter of the time" },
	racingShare  = { min = 0.35,           why = "share of a round spent racing (vs farming / crafting / results)" },
	fastestWinRate = {          max = 0.7, why = "the fastest build should not always win" },
	speedPlaceCorr = { min = -0.6, max = 0.1, why = "the build helps a little; it must not decide the race" },
}

-- Crafting balance (tests/lib/balance.luau, `lune run tools/balance.luau`).
-- An item's value = seconds it saves its owner per race (stats + its E
-- ability), averaged over every partner build; matches are Monte Carlo
-- fields of 6 players crafting from farmed inventories.
Constants.BALANCE_TARGETS = {
	tierStep        = 0.3,   -- s: each rarity tier beats the one below by this much on average
	epicEdge        = { min = 1.0, max = 4.5 },   -- s: Epic vs Common item mean, per slot (~4% of a race)
	maxAboveTier    = 2.0,   -- s: no item this far above its tier's mean
	minItemValue    = 0.2,   -- s: every item is worth equipping
	maxTopItemShare = 0.40,  -- the most common item in one slot of the winners
	minDistinctWinnersPer1000 = 60,  -- distinct BODY+ENGINE+SPECIAL among 1000 winners
	minUpsetRate    = 0.40,  -- the field's rarest build loses at least this often ...
	maxUpsetRate    = 0.80,  -- ... and wins at least 1 − this often
}

-- ─── Drift / DriftCorner ──────────────────────────────────────────────────────
-- Driving through a tagged DriftCorner zone fills the boost gauge by this amount.
-- Key bindings: Shift = drift slide; F = activate boost when gauge is full.
-- 2026-10-29: 0.5 → 0.34 (3 corners = full): FOREST and OCEAN got about
-- twice as many drift corners (tight R 35 / 45 corners, Tracks/*), so a lap
-- still refills the gauge about 3 times.
Constants.DRIFT_CHARGE_PER_CORNER = 0.34  -- 3 corners = full gauge
Constants.DRIFT_CORNER_COOLDOWN   = 8     -- seconds before same zone charges again

-- ─── Farming Contest (button-mash) ────────────────────────────────────────────
Constants.CONTEST_DURATION   = 2.5  -- seconds
Constants.STEAL_COOLDOWN     = 8    -- seconds between steal attempts
Constants.STEAL_INVINCIBLE   = 3    -- seconds of steal immunity after being robbed
Constants.STEAL_DEFEND_WINDOW = 1   -- seconds victim has to defend
Constants.STEAL_DEFEND_PRESSES = 3  -- taps needed to block
Constants.STEAL_DEFENDED_COOLDOWN = 0.5 -- thief may try again this soon after a defended attempt
Constants.STEAL_HOLD         = 0.9  -- s of holding E near someone; the steal starts while still held (FarmingClient)

-- ─── Farming fights (FarmingManager, FarmingRules.punch) ─────────────────────
-- F punches the player in front of you; landed hits pile up on the victim
-- and HITS_TO_DROP of them (each within HIT_MEMORY s of the last) knock a
-- random item out onto the ground, for anyone to grab. Holding G guards:
-- punches on a guarding player are blocked. A knocked-out player cannot be
-- knocked out again for DROP_IMMUNE s.
-- s a picked-up item takes to fly into the picker's hands (FarmingManager)
Constants.PICKUP_FLY = 0.3

Constants.FIGHT = {
	RANGE        = 6,     -- studs between root parts
	ARC          = 0.35,  -- attacker must face the victim: dot(look, toVictim) >= this
	COOLDOWN     = 0.45,  -- s between two punches of one player
	HITS_TO_DROP = 3,     -- (was 4: with each hit knocking the victim out of reach, a knock-out was a chase)
	HIT_MEMORY   = 4,     -- s: hits older than this are forgotten
	DROP_IMMUNE  = 4,     -- s after a knock-out
	KNOCKBACK    = 14,    -- studs/s pushed away on a landed hit (26 sent the victim out of RANGE: the next punch missed)
	KO_KNOCKBACK = 2.0,   -- × KNOCKBACK on the knock-out hit (the big finish)
	GUARD_MAX    = 3,     -- s a guard can be held before it drops
	GUARD_REST   = 0.6,   -- s after a guard drops before the next (server)
	GUARD_SLOW   = 0.5,   -- walk speed × this while guarding
	-- Aim help: the client names the player it turned to (nearest within
	-- RANGE + ASSIST_REACH, in front within ASSIST_ARC); the server takes it
	-- when that player is within RANGE and in front by ASSIST_ARC.
	ASSIST_ARC   = 0.0,   -- dot(look, toVictim): 90° either side
	ASSIST_REACH = 2,
	LUNGE        = 16,    -- studs/s the puncher steps forward (own client)
	BOT_KNOCKBACK = 0.7,  -- × KNOCKBACK for a farm bot that is hit (server pushes it; it stays in reach)
	KNOCK_UP     = 6,     -- studs/s up with a knock-back (players and bots): a hop, never a launch
	-- a landed punch on someone grabbing you (or anyone) breaks the grab:
	-- nothing is taken (FarmingManager _steal, result "punched")
	BREAKS_GRAB  = true,
}

-- ─── Rarity ───────────────────────────────────────────────────────────────────
Constants.RARITY = {
	COMMON   = "Common",
	UNCOMMON = "Uncommon",
	RARE     = "Rare",
	EPIC     = "Epic",
}
Constants.RARITY_SPAWN_DIST = {  -- out of ITEM_SPAWN_COUNT = 100
	Common   = 60,
	Uncommon = 25,
	Rare     = 12,
	Epic     = 3,
}
-- Item stats × this (tools/balance.luau: Epic items save ~2–4 s per race
-- over Common ones; it was 1.3 / 1.6 / 2.0 and an Epic engine + special
-- alone were worth ~25 s).
Constants.RARITY_STAT_MULT = {
	Common   = 1.0,
	Uncommon = 1.15,
	Rare     = 1.3,
	Epic     = 1.5,
}
Constants.EPIC_ABILITY_BONUS = {
	duration  = 1.30,  -- ×1.3 effect duration
	radius    = 1.20,  -- ×1.2 radius
	cooldown  = 0.80,  -- ×0.8 cooldown (shorter)
}

-- Lift abilities raise the car's ride height (studs) for their duration:
-- Modules/VehicleLift sets the chassis "LiftOffset" attribute and
-- VehicleController adds it to the hover target. (An upward BodyForce, as
-- before, could not beat the ride-height BodyPosition: cars rose < 0.3 studs.)
-- FOREST walls are 8 studs high: keep every lift below that.
Constants.ABILITY_LIFT = {
	rise           = 4,     -- Balloon Bunch, Lantern
	hover          = 3.5,   -- Propeller Hat
	emergencyFloat = 3,     -- Rubber Duck
	fullBuoyancy   = 3,     -- Rubber Duck (OCEAN)
	softLanding    = 3,     -- Rubber Duck (SKY)
	groundBounce   = 3,     -- Rubber Duck (FOREST), short hop
	lifeFloat      = 3.5,   -- Life Preserver
	kiteLift       = 4,     -- Kite
	kiteGlide      = 4,     -- Kite (SKY)
	parachute      = 2,     -- Umbrella (SKY)
	RATE           = 12,    -- studs per second the offset moves (up and down)
}

-- Studio harness: how each effect's car is measured (Modules/EffectFx).
Constants.EFFECT_PROBE = {
	STEP     = 0.1,   -- s between samples
	FRACTION = 0.6,   -- of the effect duration
	MIN      = 0.5,   -- s, shortest window (bursts)
	MAX      = 1.5,   -- s, longest window
}

-- ─── Balance Tuning ───────────────────────────────────────────────────────────
-- Centralised here so plytests can adjust without touching formulas (Issue #61)
Constants.BALANCE = {
	BASE_SPEED       = 20,
	BASE_ACCEL       = 10,
	BASE_STAB        = 30,

	powerSpeedBonus  = 0.30,   -- engine power → speed
	powerAccelBonus  = 0.35,   -- engine power → acceleration (0.5 before 2026-10-22)
	weightAccelPenalty = 0.30, -- body weight → accel reduction (0.4 before 2026-10-22)
	weightStabBonus    = 0.80, -- body weight → stability bonus
	gripTurnBonus      = 20,   -- body grip → turn rate
	gripFlyBonus       = 8,    -- body grip → flyability (SKY)
	gripFloatBonus     = 4,    -- body grip → floatability (OCEAN; 0.5 before 2026-10-22)

	STAT_BUDGET      = 100,    -- total stat normalisation cap (Issue #61)
	biomeStatMult    = 1.30,   -- bonus for biome-matched items

	-- SPECIAL boost stat → boost seconds (VehicleStats)
	BOOST_BASE       = 1.6,
	BOOST_PER_POINT  = 0.010,
	BOOST_MAX        = 3.6,
}

-- ─── Biomes ───────────────────────────────────────────────────────────────────
Constants.BIOMES = { "FOREST", "OCEAN", "SKY" }
Constants.VEHICLE_TYPE = {
	FOREST = "Car",
	OCEAN  = "Boat",
	SKY    = "FlyingVehicle",
}

-- ─── Driving model (VehicleController) ────────────────────────────────────────
-- The commanded forward speed ramps instead of jumping to MaxSpeed:
--   acceleration (studs/s²) = ACCEL_BASE + VehicleSeat.Torque * ACCEL_PER_TORQUE
-- so the acceleration stat (Torque = acceleration × 4) matters.
Constants.DRIVE = {
	ACCEL_BASE       = 20,
	ACCEL_PER_TORQUE = 0.3,
	COAST_DECEL      = 30,   -- W released: roll to a stop
	BRAKE_DECEL      = 90,   -- S held, or MaxSpeed dropped below the current speed
	BLOCKED_SLACK    = 10,   -- command may not run more than this ahead of the real speed
	-- Grip: at speed a car cannot turn at its full TurnSpeed; the turn rate
	-- is capped at GRIP_LAT / speed (lateral acceleration, studs/s²). Sharp
	-- corners need a brake, or a drift.
	GRIP_LAT         = { FOREST = 120, OCEAN = 110 },
	-- Drift (Shift + steer above DRIFT_SPEED_RATIO of MaxSpeed): the car
	-- turns faster and is allowed more lateral acceleration, but its travel
	-- direction lags behind where it points (it slides) and it loses a
	-- little speed while sliding. Releasing a long drift gives a mini-turbo.
	-- (Before 2026-10-22 drifting only turned SLOWER, × 0.35: it never helped.)
	DRIFT_TURN_MULT  = 1.35,
	DRIFT_LAT        = { FOREST = 175, OCEAN = 150 },
	TRAVEL_FOLLOW    = 14,     -- 1/s: travel direction follows the nose (grip)
	DRIFT_FOLLOW     = 4.0,    -- 1/s: while drifting (slide angle ≈ turn rate / this)
	DRIFT_DRAG       = 10,     -- studs/s² × sin(slide angle) while drifting
	DRIFT_EXIT_RATIO = 0.35,   -- drift ends below this share of MaxSpeed
	-- Jumps (FOREST): leaving a ramp's lip (the ground under the car drops at
	-- least MIN_DROP studs at once) at MIN_SPEED or more, the car flies an
	-- arcade arc: up at VY studs/s under a lighter GRAVITY until it meets
	-- the ground again. (The suspension used to snap the car straight down
	-- the 4-stud lip: no air at all, it only looked to slow down.)
	-- Over a gap (no ground under the car at all) it launches the same way;
	-- a spring pad (track gapJumps, parts "SpringPad_*" with attributes VY
	-- and MinSpeed) seen in the last SPRING_MEMORY s sets the launch and a
	-- forward speed floor in the air. An arc that finds no ground FALL_GIVE_UP
	-- below its start lets the car fall (a respawn follows).
	JUMP = { MIN_DROP = 1.5, MIN_SPEED = 25, VY = 20, GRAVITY = 80, SPRING_MEMORY = 0.4, FALL_GIVE_UP = 30 },
	DRIFT_TURBO = {            -- released drift → speed × mult for duration (server)
		MIN_SLIDE = 0.15,      -- rad: sliding at least this much counts as drifting
		{ time = 0.6, mult = 1.25, duration = 1.0, label = "MINI TURBO" },
		{ time = 1.4, mult = 1.38, duration = 1.4, label = "SUPER TURBO" },
	},
}

-- ─── Top speed: stat → VehicleSeat.MaxSpeed ──────────────────────────────────
-- The build may not decide the race: every car's top speed sits within
-- ±`spread` of the biome's `center`. The speed stat (p10 `lo` .. p90 `hi` of
-- all item combinations) only picks the place inside that band, so a better
-- build is a little faster and driving, boosts and items decide the rest.
-- Centers put the best build with a good driver at about 85 s per race.
-- (Before 2026-10-21 MaxSpeed was speed × 2.5 / 2.0 / 3.0: the fastest
-- build was 1.8× the slowest and the field finished 50–60 s apart.)
-- (2026-10-22: spread 0.06 → 0.015. tools/balance.luau measured ~1.7 s per
-- stud/s in FOREST, so ±6% made the engine alone worth ~9 s per race.)
Constants.RACE_SPEED = {
	FOREST = { center = 69, spread = 0.015, lo = 22, hi = 33 },
	OCEAN  = { center = 63, spread = 0.015, lo = 20, hi = 40 },
	SKY    = { center = 87, spread = 0.015, lo = 21, hi = 30 },
}

function Constants.maxSpeedFor(biome, stats)
	local t = Constants.RACE_SPEED[biome] or Constants.RACE_SPEED.FOREST
	local f = math.clamp(((stats.speed or 0) - t.lo) / (t.hi - t.lo), 0, 1)
	return t.center * (1 + t.spread * (2 * f - 1))
end

-- Acceleration: VehicleSeat.Torque = acceleration × scale, clamped.
Constants.SEAT_TORQUE = {
	FOREST = { scale = 4, min = 20, max = 200 },
	OCEAN  = { scale = 3, min = 15, max = 120 },
	SKY    = { scale = 5, min = 30, max = 250 },
}

function Constants.torqueFor(biome, stats)
	local t = Constants.SEAT_TORQUE[biome] or Constants.SEAT_TORQUE.FOREST
	return math.clamp((stats.acceleration or 0) * t.scale, t.min, t.max)
end

-- ─── Handling: stat → VehicleSeat.TurnSpeed ───────────────────────────────────
-- Linear map of a biome's handling stat onto [min, max], clamped. The ranges
-- cover roughly the 10th–90th percentile of all item combinations, so BODY and
-- MOBILITY choices change how the vehicle turns.
-- OCEAN / SKY races are decided by turning (tools/balance.luau: 13 / 22 s per
-- rad/s), so their ranges are narrow (2026-10-22: were 1.2–2.0 and 1.0–1.5).
-- SKY tops out at VehicleController.SKY_TURN_CAP (1.5): the old map
-- (flyability × 0.4, clamped 0.5–4.0) put every build at or above the cap, so
-- flyability did nothing for handling.
Constants.TURN_SPEED = {
	FOREST = { stat = "stability",    lo = 20, hi = 100, min = 2.0, max = 3.2 },
	OCEAN  = { stat = "floatability", lo = 10, hi = 45,  min = 1.5, max = 1.85 },
	SKY    = { stat = "flyability",   lo = 8,  hi = 36,  min = 1.5, max = 1.8 },   -- 1.3-1.5 missed the canyon corners
}

function Constants.turnSpeedFor(biome, stats)
	local t = Constants.TURN_SPEED[biome]
	if not t then return 1 end
	local v = stats[t.stat] or 0
	if t.scale then
		return math.clamp(v * t.scale, t.min, t.max)
	end
	local f = math.clamp((v - t.lo) / (t.hi - t.lo), 0, 1)
	return t.min + f * (t.max - t.min)
end

-- ─── Car-to-car hits (Shared/CarImpact, RacingManager, VehicleController) ─────
-- Every contact between two race cars is resolved on the server as an
-- inelastic collision and each driver gets a velocity change ("knock") and
-- a spin that fade out (the drive model overwrites Roblox's own response).
Constants.IMPACT = {
	RESTITUTION  = 0.4,    -- 0 = cars stick, 1 = full bounce
	PUSH         = 1.0,    -- × the physical impulse (arcade feel)
	MIN_CLOSING  = 4,      -- studs/s: slower touches do nothing
	MAX_DV       = 45,     -- studs/s cap per car per hit
	SPIN_PER_DV  = 0.09,   -- rad/s of spin per stud/s of sideways push at the nose/tail
	MAX_SPIN     = 2.5,    -- rad/s
	KNOCK_DECAY  = 2.5,    -- 1/s: sideways slide fades as exp(-KNOCK_DECAY × t)
	SPIN_DECAY   = 3.0,    -- 1/s
	PAIR_COOLDOWN = 0.35,  -- s before the same two cars can hit again
	BIG_HIT      = 18,     -- closing speed that shows a "BANG!" label on both cars
	SHAKE_PER_HIT = 0.02,  -- camera shake per stud/s of closing speed (driver's own car)
}

-- ─── HEAD / TAIL passives (RacingManager) ─────────────────────────────────────
Constants.PASSIVES = {
	CONTACT_COOLDOWN   = 1.0,   -- s between effects for the same pair of cars
	REAR_END_DOT       = 0.5,   -- attacker must face the victim this squarely
	HEAD_SLOW_MULT     = 0.5,   -- Cactus head: victim speed
	HEAD_SLOW_TIME     = 1.0,
	REAR_SLOW_MULT     = 0.5,   -- Cactus tail: attacker speed
	RAM_PUSH           = 30,    -- base shove (studs/s) when rear-ending
	SLIPSTREAM_RANGE   = 25,    -- Toilet Paper tail: car directly behind
	SLIPSTREAM_CONE    = 0.85,  -- dot(leaderLook, toFollower) <= -this
	LEAD_PERIOD        = 0.5,   -- s between lead / momentum / slipstream checks
	MOMENTUM_STEP      = 5,     -- s of clean driving per Flower bonus step
	MOMENTUM_MAX       = 0.15,
	BLIND_TIME         = 1.5,   -- Soda Bottle tail: follower blinded on boost
}

-- ─── Track hazards (HazardManager, see BiomeConfig.hazards) ───────────────────
Constants.HAZARDS = {
	LOG_SIZE          = { 7, 2.2, 2.2 },
	LOG_DROP_HEIGHT   = 22,
	LOG_LIFETIME      = 6,
	LOG_AHEAD_MIN     = 80,     -- studs of track ahead of the leading car
	LOG_AHEAD_MAX     = 260,
	LOG_LATERAL       = 12,     -- max offset from the centerline
	LOG_MIN_GAP       = 12,     -- studs of open lane always left beside a log (HazardPlan)
	LOG_WALL_MARGIN   = 1,
	LOG_SPACING       = 30,     -- studs along the track between logs of one drop
	LOG_FINISH_CLEAR  = 60,     -- no logs this close to the finish
	LOG_KEEP_CLEAR    = 25,     -- ... or to a jump ramp, mud patch or boost pad (HazardPlan.keepClear)
	LOG_CORNER_RADIUS = 60,     -- ... nor in a corner tighter than this (centerline radius) ...
	LOG_CORNER_RUNOUT = 40,     -- ... or this far out of it (a drifting car cannot see a log there)
	LOG_YAW_JITTER    = 0.3,    -- rad
	LOG_WARN          = 1.2,    -- s the landing marker shows before the log drops
	GUST_DURATION     = 2,
	GUST_PULSE        = 0.25,   -- s between sideways shoves while a gust blows
	-- knock (studs/s, sideways) per pulse per unit of BiomeConfig force: 150 →
	-- 4.5 a pulse, a drift of ~10 studs/s at most (knocks fade, IMPACT.KNOCK_DECAY)
	GUST_KNOCK_PER_FORCE = 0.03,
	FLOOD_STEPS       = 10,     -- water rises/falls in this many steps over 1 s
}

-- ─── Collision / Physics ──────────────────────────────────────────────────────
Constants.OBSTACLE_BOUNCE_PENALTY_DURATION = 1.0  -- seconds
Constants.OBSTACLE_BOUNCE_SPEED_MULT       = 0.5
Constants.OBSTACLE_BOUNCE_PUSH             = 30   -- studs/s knock away from the obstacle
Constants.MUD_SPEED_MULT                   = 0.5
Constants.SLOW_ZONE_MULT                   = 0.6  -- off-corridor soft penalty
Constants.RACE_BOOST_PAD_ACTIVE_RATIO      = 0.6  -- fraction of placed BoostPads active per race
Constants.SKY_GRAVITY_MULT                 = 1.2  -- outside updraft zones
-- Updraft (SKY): lifts a plane LIFT studs for DURATION s (VehicleLift),
-- scaled by flyability / FLY_REF within [MIN_SCALE, MAX_SCALE].
-- A race car this far (studs) outside its lane for SECONDS is respawned
-- (RaceProgress.offLane): boats and bots that slipped out onto the open sea.
Constants.OFF_LANE = { MARGIN = 8, SECONDS = 1.5 }

-- SKY height control (Space / Ctrl, ▲ / ▼): the climb a player adds is held
-- within MIN .. MAX studs of the cruise height (VehicleController, chassis
-- attribute "ClimbApplied"). Unbounded, a plane climbed over the fence
-- (playtest 2026-11-13). Lifts (updrafts, abilities) come on top and stay
-- under the lid (SkyTrack.ceilingY).
Constants.SKY_CLIMB = { MIN = -2, MAX = 16 }

-- A racer pinned in place (against a wall, under a ledge) for SECONDS,
-- gaining under MIN_GAIN studs of progress, is put back on the road
-- (RacingManager, reason "stuck"); race bots have BOTS.RACE.STUCK_RESPAWN.
-- Players had only the reset key, and on a phone nobody found it.
Constants.STUCK = { SECONDS = 4, MIN_GAIN = 6 }

-- Touch driving (RacingClient, Shared/TouchDrive): the gas is on by itself
-- and the thumbstick only steers, in proportion; pull it back past
-- BRAKE_PULL to brake / reverse. One stick for both meant pushing it
-- diagonally to turn and the car slowed on every sideways push
-- (playtest 2026-11-13: "mobile controls are just hard").
Constants.TOUCH_DRIVE = { AUTO_GAS = true, BRAKE_PULL = 0.6, DEADZONE = 0.12, FULL_AT = 0.8 }

-- Aimed abilities ("nearest"): the nearest car within NEAR studs, else the
-- nearest car in front within AHEAD (a leader could not be touched)
Constants.ABILITY_REACH = { NEAR = 60, AHEAD = 180 }

-- Rare loot marks its holder (StarterPlayerScripts/RareMark): whoever picks
-- up (or steals) a Rare / Epic item gets an arrow over the head for SECONDS,
-- with a glow for GLOW s, so the others know whom to rob (playtest
-- 2026-11-12). Icon and arrow only: no more floating words.
Constants.RARE_MARK = { SECONDS = 6, GLOW = 1.2, RARITIES = { Rare = true, Epic = true } }

Constants.UPDRAFT = { LIFT = 12, DURATION = 2.5, FLY_REF = 20, MIN_SCALE = 0.7, MAX_SCALE = 1.3 }

-- ─── Progression (saved: Modules/PlayerStore, rules: Shared/Progression) ──────
-- A 5-player round: the winner gets ~110 XP / 40 coins, a finisher ~55 / 15,
-- a DNF 25 / 5. Level L needs XP_BASE + XP_STEP × (L − 1) XP, so level 2
-- takes about two rounds and level 10 (2700 XP) about 35 rounds in total.
Constants.PROGRESSION = {
	XP_BASE = 100, XP_STEP = 50,
	PLAY_XP = 25,  FINISH_XP = 30, PLACE_XP = { 55, 35, 20 },   -- 1st, 2nd, 3rd
	PLAY_COINS = 5, FINISH_COINS = 10, PLACE_COINS = { 25, 15, 8 },
	-- first round of a UTC day: DAILY_COINS + DAILY_STREAK_COINS per extra
	-- day in a row, the streak counting up to DAILY_STREAK_MAX days
	DAILY_COINS = 40, DAILY_STREAK_COINS = 10, DAILY_STREAK_MAX = 7,
	AUTOSAVE_SECONDS = 120,
}

-- ─── Bots (Modules/BotFill, FarmBots, RaceBots): each round a live server
-- draws how many take part (players + bots) between FILL.MIN and FILL.MAX
Constants.BOTS = {
	FILL = { MIN = 4, MAX = 6 },   -- was a fixed FILL_TO = 4 (always 3 bots with one player)
	NAMES = { "Rusty", "Duckie", "Turbo Tom", "Bubbles", "Sparky", "Noodle", "Zippy", "Biscuit" },
	-- mostly average drivers so a new player can beat them; one expert to chase
	PROFILES = { "average", "novice", "expert", "average", "novice", "average", "average", "novice" },
	-- FARMING (Modules/FarmBots): the same bots walk the farm first. Slower than
	-- a player (16), they mash slower in contests, tap to defend a steal now and
	-- then, throw the odd punch at a player in reach, guard and rob now and then. Their items become
	-- their race car (CraftingRules.autoSlots).
	FARM = {
		WALK = 13,          -- studs/s
		THINK = 0.25,       -- s between decisions
		MASH = 5,           -- contest presses per second
		DEFEND = 0.45,      -- chance per think to tap DefendSteal while grabbed
		PUNCH_EVERY = 7,    -- s, average, at a player in reach
		PUNCH_CHANCE = 0.5, -- of taking a swing when one is due
		WANDER = 18,        -- studs: how far a bot with a full bag strolls
		-- steals: now and then a bot walks up to someone with items near it
		-- and grabs (the victim defends as usual)
		STEAL_EVERY = 8,    -- s, average, between two thoughts of stealing
		STEAL_CHANCE = 0.6, -- of going for it when one is due
		STEAL_CHASE = 28,   -- studs: only someone this close (a player walks 16/s, a bot 13)
		CHASE_FOR = 5,      -- s: gives up the chase after this
		KEEP_FREE = 1,      -- bag slots left free for a steal (a car takes 6 of 8)
		PROWL = 0.5,        -- with that bag: chance a stroll heads for someone with items
		PROWL_RANGE = 70,   -- studs
		PROWL_SPREAD = 10,  -- studs round the player a prowling bot walks to
		SPREAD_TRIES = 6,   -- spots tried for a stroll; it takes the one furthest from other bots
		-- guard (G): raised when just hit (chance per hit) or when a player in
		-- reach faces the bot (chance per second); held GUARD_HOLD s, still
		GUARD_HIT = 0.3,    -- (0.5 blocked 9 of 16 punches in Studio: no knock-out)
		GUARD_NEAR = 0.25,
		GUARD_HOLD = 1.2,
		GUARD_REST = 3,     -- s before the next guard
		-- playtest 2026-10-30 "the bots are a bit dumb": they now hit back,
		-- go after whoever robbed them, punch a thief off, pick better
		-- items and give up on ones they cannot reach
		HIT_BACK = 0.6,     -- chance to swing back at once when hit by someone in reach
		REVENGE_FOR = 4,    -- s a bot chases whoever hit or robbed it
		BREAK_GRAB = 0.12,  -- chance per think to punch the one grabbing it (0.5 broke 7 of 9 grabs: robbing a bot was hopeless)
		GREED = 12,         -- studs a bot walks further per rarity point (BotBrain.RARITY_VALUE)
		STUCK_AFTER = 1.2,  -- s without getting 1 stud closer: jump
		GIVE_UP = 3.5,      -- s without getting closer: try another item
		SKIP_FOR = 12,      -- s an item it gave up on is left alone
		HIGH_LOG = 12,      -- root studs over the floor: telemetry farm_bot_high (standing 3, a jump tops out near 10)
		-- someone just got a Rare / Epic (RARE_MARK): a bot this close may
		-- go for them (one look a second)
		RARE_CHASE = 45,
		RARE_CHASE_CHANCE = 0.5,
		-- bots talk (Shared/BotTalk, chat bubbles): one line per bot per GAP
		-- s, one line on the whole farm per ANY_GAP s; IDLE = chance a
		-- second of a line out of nothing
		TALK = { GAP = 8, ANY_GAP = 2, IDLE = 0.01 },
	},
	-- RACING (Modules/RaceBots): bots fire their crafted abilities like a
	-- player's E, a little less eagerly
	RACE = {
		ABILITY_FIRST = 6,  -- s after GO, about, before the first try
		ABILITY_EVERY = 3,  -- s, average, between two tries
		ABILITY_CHANCE = 0.6,
		TARGET_RANGE = 45,  -- studs: aimed abilities wait for a car this close
		MIN_SPEED = 20,     -- studs/s: no abilities below this (stuck, crawling)
		STUCK_RESPAWN = 2.5, -- s pinned (driving, not moving) before a respawn
		BOOST_MAX_ERR = 0.1, -- rad off the line: boosts only going straight (as BotDriver)
		BOOST_MAX_TURN = 0.35, -- rad: no boost if the road turns more within the boost's reach
		BOOST_SETTLE = 1.5,  -- s after the boost, still fast, counted in that reach
		HIGH_LOG = 22,       -- studs over the road: telemetry bot_high (what lifted it)
	},
}

-- ─── Gadgets (shop, FARMING; Shared/Cosmetics "gadget") ───────────────────────
-- Smoke Bomb: USES per round; you vanish in smoke for HIDE s (no punches or
-- steals reach you, and a grab on you ends with nothing taken); the cloud
-- itself lasts CLOUD s. A trick to escape once, not a weapon.
Constants.GADGETS = {
	smoke = { USES = 1, HIDE = 3.5, CLOUD = 6 },
}

-- Race tricks (shop "trick", key T in RACING). Bounce Bomb: the nearest car
-- ahead within RANGE studs hops LIFT studs for LIFT_FOR s and drives at
-- SLOW of its speed for SLOW_FOR s (about a second lost: once a race).
Constants.RACE_TRICKS = {
	bomb = { USES = 1, RANGE = 80, LIFT = 7, LIFT_FOR = 0.7, SLOW = 0.7, SLOW_FOR = 1.5 },
}

-- Item boxes on the race track (2026-11-12: "obstacles are too predictable",
-- "the agent still wins easily"). Each race draws ROWS rows of PER_ROW boxes
-- at new spots (Shared/BoxPlan); driving through one gives a random power
-- (one held at a time, used with T), the odds by place: the leader gets
-- defence, the back of the field the strong ones (ODDS: share of the field
-- ahead of you, 0 = leader … 1 = last). A taken box comes back after RESPAWN s.
Constants.MYSTERY_BOX = {
	ROWS = 4, PER_ROW = 3, SIZE = 4,
	START_CLEAR = 220,  -- studs of road after the grid without boxes
	FINISH_CLEAR = 160, -- … and before the finish
	KEEP_CLEAR = 30,    -- studs from a ramp, pad, gap or tight corner
	LATERAL = 0.62,     -- share of the half width the outer boxes stand at
	FLOAT = { FOREST = 3, OCEAN = 3, SKY = 5 },   -- box centre over the road / water
	REACH = 5.5, REACH_Y = 10,   -- pickup: studs from the car's centre (flat, up/down)
	RESPAWN = 5, CHECK = 0.1, ROLL = 1.2,   -- s: box back, pickup check, the HUD's roulette
	BOT_USE = { 1, 4 },  -- s a race bot holds a power before using it
	POWERS = {
		rocket = { icon = "🚀", name = "Rocket", speed = 1.45, seconds = 2.5, push = 30 },
		bomb   = { icon = "💣", name = "Bomb", range = 180, lift = 7, liftFor = 0.7, slow = 0.6, slowFor = 1.8 },
		oil    = { icon = "🛢", name = "Oil", radius = 5, hitSpeed = 0.45, hitFor = 1.6, lasts = 14 },
		shield = { icon = "🛡", name = "Shield", seconds = 10 },
		zap    = { icon = "⚡", name = "Zap", slow = 0.55, seconds = 2 },
	},
	ODDS = {   -- { up to this share of the field ahead, weights }
		-- no bomb up front: the leader has nobody ahead and held it all race
		-- (Studio bots-forest 2026-11-12: 15 "no car ahead", no box taken after)
		{ 0.34, { oil = 45, shield = 35, rocket = 20 } },
		{ 0.67, { bomb = 35, rocket = 25, oil = 20, shield = 15, zap = 5 } },
		{ 1.00, { rocket = 35, bomb = 30, zap = 25, shield = 5, oil = 5 } },
	},
}

-- Taunts (shop "taunt", key Q in RACING): a bubble over the car for
-- SECONDS, at most one per COOLDOWN s.
-- Race bots taunt too: every BOT_EVERY s a bot just ahead of a player
-- (within BOT_RANGE studs) taunts with chance BOT_CHANCE, at most every
-- BOT_COOLDOWN s, with a random taunt.
Constants.TAUNT = { COOLDOWN = 4, SECONDS = 2.5, BOT_EVERY = 2, BOT_RANGE = 45, BOT_CHANCE = 0.3, BOT_COOLDOWN = 12 }

-- ─── Emotes ───────────────────────────────────────────────────────────────────
Constants.EMOTE_IDS = { "Wave", "Dance", "Laugh" }

return Constants
