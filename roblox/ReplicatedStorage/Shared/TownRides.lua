-- TownRides.lua
-- The Junk Grand Prix and the Alpine Luge in a one-place game (2026-12-14,
-- "open them, so people can play just in the town"; before, they opened
-- only in the hub place, which does not exist yet: the desks said "Soon!").
-- Pure rules (GameManager, GpManager, LugeManager, GpClient, LugeClient):
--   * open in the hub, and in a live one-place server ("single" without a
--     test harness); a harness opens them with `gp` / `luge`
--   * while everyone in town is riding, no round starts: the lobby clock
--     counts only those not riding (a lone rider rides as long as they like)
--   * once the clock runs, riders are told WARN s before the round, a new
--     ride is refused in the last ENTER_CUTOFF s, and the round takes
--     everyone (the ride ends, reason "round")
--   * in a one-place server rides start only in LOBBY (a race's spectators
--     wait: the spectator camera would fight the ride's)

local TownRides = {}

TownRides.ATTRIBUTES = { "GpCar", "LugeCart" }   -- player attributes the managers set while riding
TownRides.WARN = 10
TownRides.ENTER_CUTOFF = 5

--- Whether `which` ("gp" | "luge") takes riders in a server of `mode`
-- (Shared/Places) with `harness` (HarnessConfig, nil live). A harness opens
-- the GP with `gp`, the luge with `luge` or `gp`.
function TownRides.open(which, mode, harness)
	if mode == "hub" then return true end
	if type(harness) == "table" then
		local function on(v) return v ~= nil and v ~= false end
		if which == "gp" then return on(harness.gp) end
		return on(harness.luge) or on(harness.gp)
	end
	return mode == "hub" or mode == "single"
end

--- Whether `player` is on the GP or the luge (its attributes).
function TownRides.riding(player)
	for _, a in ipairs(TownRides.ATTRIBUTES) do
		if player:GetAttribute(a) then return true end
	end
	return false
end

--- How many of `players` the lobby clock counts: those not riding.
function TownRides.waiting(players)
	local n = 0
	for _, p in ipairs(players) do
		if not TownRides.riding(p) then n += 1 end
	end
	return n
end

--- Whether a new ride may start: "ok" or why not ("round": a round runs or
-- is about to). `mode`: the place mode; `phase`: the round phase; `left`:
-- seconds on the lobby clock (nil: no clock).
function TownRides.canStart(mode, phase, left)
	if mode ~= "single" then return "ok" end
	if phase ~= "LOBBY" then return "round" end
	if left and left < TownRides.ENTER_CUTOFF then return "round" end
	return "ok"
end

return TownRides
