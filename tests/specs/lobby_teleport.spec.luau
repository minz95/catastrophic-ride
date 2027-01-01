--!nocheck
-- Moving a player onto Junk Town's plaza (2026-12-31, Studio play of the
-- published place: "at the start I only fall, forever; no Junk Town"). The
-- first character can load at the place's old spawn, off the island, before
-- LobbyManager is up; the plaza move and the fall net set a CFrame on the
-- server only, which the player's client (simulating its own character)
-- undid, so they kept falling. The net also ignored anyone more than NEAR
-- from the plaza. Every plaza move now goes to the player's client too
-- (Modules/CharacterMove → RemoteEvents.PlaceCharacter), and in LOBBY anyone
-- under the island is caught wherever they are.
local R = require("../lib/runner")
local Server = require("../lib/server")
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame
local Vector3 = roblox.Vector3

local SCRIPTS = {
	"ServerScriptService.MapBuilders.ForestMapBuilder",
	"ServerScriptService.GameBootstrap",
	"ServerScriptService.MapManager",
	"ServerScriptService.CharacterManager",
	"ServerScriptService.FarmingManager",
	"ServerScriptService.CraftingManager",
	"ServerScriptService.LobbyManager",
}

local function boot(setup)
	local srv = Server.boot({
		players = 1, scripts = SCRIPTS, setup = setup,
		harness = { harness = "lune", biome = "FOREST", players = 1, lobbyDelay = 60,
			durations = { FARMING = 6, CRAFTING = 3, RESULTS = 4 } },
	})
	srv.advance(0.5)
	local L = srv.env.requirePath("ReplicatedStorage.Shared.LobbyLayout")
	return srv, L
end

local function placed(srv, player)
	local out = {}
	for _, c in ipairs(rawget(srv.RemoteEvents.PlaceCharacter, "_calls") or {}) do
		if c.method == "FireClient" and c.args[1] == player then table.insert(out, c.args[2]) end
	end
	return out
end

local function rootOf(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end

R.describe("moving a player onto Junk Town (their client moves its own character)", function()
	R.it("a character that loaded at the old place spawn is sent to the plaza through its client", function()
		local srv, L = boot()
		R.expect(srv.GameManager.getPhase()).toBe("LOBBY")
		local late = srv.mock.addPlayer("Late", 3003, Vector3.new(0, 5, 0))
		srv.advance(1)
		local got = placed(srv, late)
		R.expect(#got >= 1).toBe(true, "no PlaceCharacter for the joiner")
		R.expect(L.onPlaza(got[#got].Position)).toBe(true)
		R.expect(L.onPlaza(rootOf(late).Position)).toBe(true)
		R.expect(srv.mock.errors).toBeEmpty("server errors")
	end)

	R.it("falling under the island is caught by its client too", function()
		local srv, L = boot()
		local p = srv.players[1]
		local before = #placed(srv, p)
		rootOf(p).CFrame = CFrame.new(L.ORIGIN + Vector3.new(30, -40, 10))
		srv.advance(1)
		local got = placed(srv, p)
		R.expect(#got > before).toBe(true)
		R.expect(L.onPlaza(got[#got].Position)).toBe(true)
	end)

	R.it("in the lobby, someone falling far from the island (the old spawn, hidden maps) is caught", function()
		local srv, L = boot()
		local p = srv.players[1]
		rootOf(p).CFrame = CFrame.new(0, -150, 0)   -- through a hidden map at the origin
		srv.advance(1)
		R.expect(L.onPlaza(rootOf(p).Position)).toBe(true)
		local got = placed(srv, p)
		R.expect(#got >= 1).toBe(true)
	end)

	R.it("the place's old spawn is switched off; the hub's spawn is in the world before the rest is built", function()
		local old
		local srv = boot(function(env, Mock)
			old = Mock.Instance.new("SpawnLocation")
			old.Name = "SpawnLocation"
			old.Parent = env.workspace
		end)
		R.expect(old.Enabled).toBe(false)
		local src = require("@lune/fs").readFile("roblox/ServerScriptService/Modules/Maps/LobbyHub.lua")
		local build = src:sub((src:find("function LobbyHub.build", 1, true)))
		local parented = build:find("m.Parent = parent", 1, true)
		R.expect(parented ~= nil and parented < build:find("spawnPad(m)", 1, true)).toBe(true)
		R.expect(build:find("spawnPad(m)", 1, true) < build:find("fence(m)", 1, true)).toBe(true)
		R.expect(srv.mock.errors).toBeEmpty("server errors")
	end)

	-- Studio 2027-01-01, the published place: the player joined at 29.98 s and
	-- got a character at once; the town and LOBBY came at 32.79 s (a heavy
	-- boot), so they fell for seconds. Characters now wait for the spawn.
	R.it("nobody gets a character before the town's spawn stands (CharacterGate)", function()
		local early, loads = nil, 0
		local srv = Server.boot({
			players = 0, setup = function(env, Mock)
				Mock.services.Players.CharacterAutoLoads = false
				early = Mock.addPlayer("Early", 4004, Vector3.new(0, 80, 0))
				early.Character = nil
				rawset(early, "LoadCharacter", function() loads += 1 end)
			end,
			scripts = { "ServerScriptService.GameBootstrap", "ServerScriptService.LobbyManager",
				"ServerScriptService.CharacterGate" },
			harness = { harness = "lune", biome = "FOREST", players = 1, lobbyDelay = 60 },
		})
		srv.advance(0.5)
		R.expect(srv.mock.services.Players.CharacterAutoLoads).toBe(true)
		R.expect(loads).toBe(1)
		local src = require("@lune/fs").readFile("roblox/default.project.json")
		R.expect(src:find('"CharacterAutoLoads": false', 1, true) ~= nil).toBe(true, "the place must start with auto-loading off")
		R.expect(srv.mock.errors).toBeEmpty("server errors")
	end)
end)
