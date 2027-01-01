--!nocheck
-- The GP and the luge in a one-place game (2026-12-14, "open them, so people
-- can play just in the town"): open live, the lobby waits while everyone
-- rides, a round takes the riders with it, no new ride while a round runs
-- or is about to (Shared/TownRides, GameManager, GpManager, LugeManager).
local R = require("../lib/runner")
local Loader = require("../lib/loader")
local Server = require("../lib/server")

local function fakePlayer(attrs)
	return { GetAttribute = function(_, k) return attrs[k] end }
end

R.describe("town rides: the rules (Shared/TownRides)", function()
	local env = Loader.boot()
	local T = env.requirePath("ReplicatedStorage.Shared.TownRides")

	R.it("open live in the hub and in a one-place server, not in the race place; a harness opens them by name", function()
		R.expect(T.open("gp", "single", nil)).toBe(true)
		R.expect(T.open("luge", "single", nil)).toBe(true)
		R.expect(T.open("gp", "hub", nil)).toBe(true)
		R.expect(T.open("gp", "race", nil)).toBe(false)
		R.expect(T.open("gp", "single", { harness = "match" })).toBe(false)
		R.expect(T.open("gp", "single", { gp = true })).toBe(true)
		R.expect(T.open("gp", "single", { luge = true })).toBe(false)
		R.expect(T.open("luge", "single", { luge = true })).toBe(true)
		R.expect(T.open("luge", "hub", { harness = "tour" })).toBe(true)
	end)

	R.it("the lobby counts only those not riding", function()
		local players = { fakePlayer({ GpCar = true }), fakePlayer({ LugeCart = true }), fakePlayer({}) }
		R.expect(T.waiting(players)).toBe(1)
		R.expect(T.waiting({ players[1], players[2] })).toBe(0)
	end)

	R.it("a ride starts in the lobby, not during a round nor in its last seconds; the hub always", function()
		R.expect(T.canStart("single", "LOBBY", nil)).toBe("ok")
		R.expect(T.canStart("single", "LOBBY", T.ENTER_CUTOFF + 1)).toBe("ok")
		R.expect(T.canStart("single", "LOBBY", T.ENTER_CUTOFF - 1)).toBe("round")
		R.expect(T.canStart("single", "RACING", nil)).toBe("round")
		R.expect(T.canStart("hub", "LOBBY", 1)).toBe("ok")
	end)
end)

R.describe("town rides: the live lobby", function()
	local function live(n)
		local srv = Server.boot({
			live = true, players = n,
			scripts = { "ServerScriptService.MapBuilders.ForestMapBuilder", "ServerScriptService.GameBootstrap" },
		})
		srv.advance(3)
		local RS = srv.env.game:GetService("ReplicatedStorage")
		return srv, RS, srv.env.requirePath("ReplicatedStorage.Shared.Constants")
	end

	R.it("a lone rider rides as long as they like, ready or not; off the ride, the ready clock runs", function()
		local srv, RS, C = live(1)
		local p = srv.players[1]
		p:SetAttribute("WantsPlay", true)
		p:SetAttribute("GpCar", true)
		srv.advance(1)
		R.expect(RS:GetAttribute("PhaseEndsAt")).toBe(nil)
		srv.advance(60)
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		p:SetAttribute("GpCar", nil)
		p:SetAttribute("LugeCart", true)
		srv.advance(20)
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		p:SetAttribute("LugeCart", nil)
		srv.advance(1)
		R.expect(RS:GetAttribute("PhaseEndsAt") ~= nil).toBe(true)
		srv.advance(C.LOBBY.ALL_READY)
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
	end)

	R.it("one rider and one ready walker: the walker's clock runs and the round starts", function()
		local srv, _, C = live(2)
		srv.players[1]:SetAttribute("GpCar", true)
		srv.players[2]:SetAttribute("WantsPlay", true)
		srv.advance(C.LOBBY.ALL_READY + 1)
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
	end)
end)

R.describe("town rides: a round takes the riders", function()
	local SCRIPTS = {
		"ServerScriptService.GameBootstrap",
		"ServerScriptService.MapManager",
		"ServerScriptService.CharacterManager",
		"ServerScriptService.ProgressionManager",
		"ServerScriptService.ShopManager",
		"ServerScriptService.LegendManager",
		"ServerScriptService.LobbyManager",
		"ServerScriptService.GpManager",
		"ServerScriptService.LugeManager",
	}
	local function events(re, player, kind)
		local out = {}
		for _, c in ipairs(rawget(re, "_calls") or {}) do
			if c.method == "FireClient" and c.args[1] == player and c.args[2].kind == kind then table.insert(out, c.args[2]) end
		end
		return out
	end
	local function prompt(root, attr)
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d:GetAttribute(attr) == "enter" then return d end
		end
	end

	R.it("riders on the GP and the luge go with the round (reason round); no new ride once it runs", function()
		local srv = Server.boot({
			players = 2, scripts = SCRIPTS,
			harness = { harness = "lune", biome = "FOREST", players = 2, lobbyDelay = 40, gp = true },
		})
		srv.advance(23)
		local e = srv.env
		local RE = e.requirePath("ReplicatedStorage.RemoteEvents")
		local PlayerStore = e.requirePath("ServerScriptService.Modules.PlayerStore")
		local circuit, hill = e.workspace:FindFirstChild("JunkGP"), e.workspace:FindFirstChild("AlpineLuge")
		local a, b = srv.players[1], srv.players[2]
		PlayerStore.get(a).cars = { Toilet = true }
		PlayerStore.get(b).cars = { Toilet = true }
		prompt(circuit, "GpAction").Triggered:Fire(a)
		prompt(hill, "LugeAction").Triggered:Fire(b)
		srv.advance(3)
		R.expect(a:GetAttribute("GpCar")).toBe(true)
		R.expect(b:GetAttribute("LugeCart")).toBe(true)
		srv.advance(20)   -- the harness lobby ends: FARMING
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
		R.expect(a:GetAttribute("GpCar")).toBe(nil)
		R.expect(b:GetAttribute("LugeCart")).toBe(nil)
		R.expect(events(RE.GpEvent, a, "ended")[1].reason).toBe("round")
		R.expect(events(RE.LugeEvent, b, "ended")[1].reason).toBe("round")
		prompt(circuit, "GpAction").Triggered:Fire(a)
		srv.advance(0.5)
		R.expect(events(RE.GpEvent, a, "denied")[1].reason).toBe("round")
		R.expect(srv.mock.errors).toBeEmpty("server errors")
	end)
end)
