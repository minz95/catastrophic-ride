--!nocheck
-- The move onto the farm (2026-12-31, live: "the character is dragged back
-- in place"; Studio first-minute: 3 s into FARMING the player still stood on
-- Junk Town's spawn, x 2599 y 204). A player's character is simulated by its
-- own client: a server-side CFrame there was overwritten by the client's next
-- physics update (sent from where it still stood), so the teleport did not
-- stick and FarmRescue pulled them in, again and again with latency. Every
-- move of a player (FARMING start, FarmRescue) now also goes to the player's
-- client (RemoteEvents.PlaceCharacter → StarterPlayerScripts/PlaceCharacter),
-- which moves its own character; bots (no client) are moved on the server.
local R = require("../lib/runner")
local Server = require("../lib/server")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame

local function farm(opts)
	opts = opts or {}
	local srv = Server.boot({
		players = opts.players or 2,
		scripts = {
			"ServerScriptService.MapBuilders.ForestMapBuilder",
			"ServerScriptService.GameBootstrap",
			"ServerScriptService.CharacterManager",
			"ServerScriptService.FarmingManager",
			"ServerScriptService.CraftingManager",
		},
		harness = { harness = "lune", biome = "FOREST", players = opts.players or 2, lobbyDelay = 0,
			fillBots = opts.fillBots, durations = { FARMING = 90, CRAFTING = 5, RACING = 600 } },
	})
	local e = srv.env
	local FarmBots = e.requirePath("ServerScriptService.Modules.FarmBots")
	FarmBots.kinematic = true
	local hb = e.game:GetService("RunService").Heartbeat
	local function tick(t) srv.advance(t, 1 / 30, function() hb:Fire(1 / 30) end) end
	local FB = e.requirePath("ReplicatedStorage.Shared.FarmBounds")
	return srv, FB, tick, FarmBots
end

local function placed(srv)
	local out = {}
	for _, c in ipairs(rawget(srv.RemoteEvents.PlaceCharacter, "_calls") or {}) do
		if c.method == "FireClient" then table.insert(out, { player = c.args[1], cf = c.args[2] }) end
	end
	return out
end

R.describe("moving a player onto the farm (their client moves its own character)", function()
	R.it("FARMING's move to the farm is sent to each player's client, on the farm", function()
		local srv, FB, tick = farm({ players = 2 })
		tick(1)
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
		R.expect(srv.mock.errors).toBeEmpty("server errors")
		local got = {}
		for _, c in ipairs(placed(srv)) do
			got[c.player] = c.cf
			R.expect(FB.offFarm("FOREST", c.cf.Position)).toBe(nil)
		end
		for _, p in ipairs(srv.players) do
			R.expect(got[p] ~= nil).toBe(true)
			-- the server moved it as well (what it sees until the client's update)
			R.expect(FB.offFarm("FOREST", p.Character.HumanoidRootPart.Position)).toBe(nil)
		end
	end)

	R.it("FarmRescue sends a player's rescue to their client; a bot is moved on the server only", function()
		local srv, FB, tick, FarmBots = farm({ players = 1, fillBots = 2 })
		FarmBots.paused = true
		tick(FB.GRACE + FB.CHECK_EVERY + 0.6)
		local b = FB.get("FOREST")
		local before = #placed(srv)
		local player = srv.players[1]
		local bot = srv.SessionManager.bots()[1]
		-- back on Junk Town's spawn, as the client's stale update left it
		player.Character.HumanoidRootPart.CFrame = CFrame.new(2599, 204, 50)
		bot.Character.HumanoidRootPart.CFrame = CFrame.new(b.cx, b.floorY + 120, b.cz)
		tick(FB.CHECK_EVERY + 0.1)
		local after = placed(srv)
		R.expect(#after).toBe(before + 1)
		R.expect(after[#after].player).toBe(player)
		R.expect(FB.offFarm("FOREST", after[#after].cf.Position)).toBe(nil)
		R.expect(FB.offFarm("FOREST", bot.Character.HumanoidRootPart.Position)).toBe(nil)
		R.expect(srv.mock.errors).toBeEmpty("server errors")
	end)

	R.it("the client moves its own character when told (PlaceCharacter)", function()
		local src = fs.readFile("roblox/StarterPlayer/StarterPlayerScripts/PlaceCharacter.client.lua")
		R.expect(src:find("RemoteEvents.PlaceCharacter.OnClientEvent", 1, true) ~= nil).toBe(true)
		R.expect(src:find(":PivotTo(", 1, true) ~= nil).toBe(true)
	end)
end)
