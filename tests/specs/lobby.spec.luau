--!nocheck
-- The live lobby (no harness; a Studio Play too): Junk Town until someone
-- presses ▶ PLAY (Shared/LobbyStart, player attribute WantsPlay), then
-- LOBBY.FILL_SECONDS, or ALL_READY once everyone is ready; an empty server
-- waits; the countdown is PhaseEndsAt. RESULTS shows its end time too.
local R = require("../lib/runner")
local Server = require("../lib/server")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function live(n)
	local srv = Server.boot({
		live = true, players = n,
		scripts = { "ServerScriptService.MapBuilders.ForestMapBuilder", "ServerScriptService.GameBootstrap" },
	})
	srv.advance(3)   -- HarnessConfig polls ~2 s, finds nothing: live
	local C = srv.env.requirePath("ReplicatedStorage.Shared.Constants")
	local RS = srv.env.game:GetService("ReplicatedStorage")
	local function left() return (RS:GetAttribute("PhaseEndsAt") or 0) - srv.env.workspace:GetServerTimeNow() end
	return srv, C, left
end

R.describe("live lobby", function()
	R.it("testing switches are off for release", function()
		local srv, C = live(0)
		R.expect(C.SOLO_TEST_MODE).toBe(false)
		R.expect(C.MIN_TO_START >= 2).toBe(true)
		R.expect(srv.GameManager.getHarness()).toBe(nil)
	end)

	R.it("a published place ignores a leftover HarnessArgs attribute (no test mode live)", function()
		local Loader = require("../lib/loader")
		local env = Loader.boot()
		env.game.ServerScriptService:SetAttribute("HarnessArgs", '{"harness":"match"}')
		local HarnessConfig = env.requirePath("ServerScriptService.Modules.HarnessConfig")
		rawset(env.game, "PlaceId", 74883519312765)   -- a live server of the published place
		R.expect(HarnessConfig.get()).toBe(nil)
	end)

	local function ready(p, on) p:SetAttribute("WantsPlay", on or nil) end

	R.it("a lone player stays in Junk Town as long as they like: no clock until ▶ PLAY", function()
		local srv, C, left = live(1)
		local RS = srv.env.game:GetService("ReplicatedStorage")
		srv.advance(120)
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		R.expect(RS:GetAttribute("PhaseEndsAt")).toBe(nil)
		ready(srv.players[1], true)
		srv.advance(0.5)
		R.expect(left()).toBeNear(C.LOBBY.ALL_READY, 1)   -- everyone (one) is ready
		srv.advance(C.LOBBY.ALL_READY + 0.5)
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
	end)

	R.it("one of two ready: FILL_SECONDS for the other; both ready: ALL_READY", function()
		local srv, C, left = live(2)
		ready(srv.players[1], true)
		srv.advance(0.5)
		R.expect(left()).toBeNear(C.LOBBY.FILL_SECONDS, 1)
		srv.advance(3)
		ready(srv.players[2], true)
		srv.advance(0.5)
		R.expect(left()).toBeNear(C.LOBBY.ALL_READY, 1)
		srv.advance(C.LOBBY.ALL_READY + 0.5)
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
	end)

	R.it("taking ▶ PLAY back stops the clock; a friend joining never restarts a shorter clock", function()
		local srv, C, left = live(1)
		local RS = srv.env.game:GetService("ReplicatedStorage")
		ready(srv.players[1], true)
		srv.advance(1)
		ready(srv.players[1], false)
		srv.advance(1)
		R.expect(RS:GetAttribute("PhaseEndsAt")).toBe(nil)
		srv.advance(30)
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		ready(srv.players[1], true)
		srv.advance(1)
		srv.mock.addPlayer("Friend", 2002, Vector3.new(0, 3, 0))   -- not ready: the clock stays short
		srv.advance(0.5)
		R.expect(left() <= C.LOBBY.ALL_READY).toBe(true)
		srv.advance(C.LOBBY.ALL_READY)
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
	end)

	R.it("the lobby rule's numbers: FILL_SECONDS >= 15 for friends, ALL_READY short", function()
		local _, C = live(0)
		R.expect(C.LOBBY.FILL_SECONDS >= 15).toBe(true)
		R.expect(C.LOBBY.ALL_READY <= 5).toBe(true)
	end)

	R.it("an empty server does not start a round; ready flags are cleared at the next lobby", function()
		local srv, C = live(0)
		srv.advance(60)
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		local p = srv.mock.addPlayer("First", 3003, Vector3.new(0, 3, 0))
		srv.advance(1)
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		ready(p, true)
		srv.advance(C.LOBBY.ALL_READY + 1)
		R.expect(srv.GameManager.getPhase()).toBe("FARMING")
		local t = 0
		while srv.GameManager.getPhase() ~= "LOBBY" and t < 600 do srv.advance(1) t += 1 end
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		R.expect(p:GetAttribute("WantsPlay")).toBe(nil)
	end)
end)
