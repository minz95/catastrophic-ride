-- LobbyStart.lua
-- When a one-place game's round starts (2027-01-01, "let me enjoy Junk Town";
-- before, a lone player was sent to the farm after 10 s, and in Studio after
-- 5 s). Nobody is rushed: the round starts only once someone presses ▶ PLAY
-- (LobbyUI → PlaceAction "play" toggles the player attribute WantsPlay).
--   * nobody ready → no clock: hang out as long as you like
--   * everyone in town ready → Constants.LOBBY.ALL_READY s
--   * some ready → FILL_SECONDS s (time for the others to finish and press)
-- Riders on the GP / luge (Shared/TownRides) are not counted. GameManager
-- only ever shortens a running clock; WantsPlay is cleared at each LOBBY.

local Constants = require(script.Parent.Constants)
local TownRides = require(script.Parent.TownRides)

local LobbyStart = {}

LobbyStart.ATTRIBUTE = "WantsPlay"

--- The ready and the waiting (not riding) among `players`.
function LobbyStart.count(players)
	local waiting, ready = 0, 0
	for _, p in ipairs(players) do
		if not TownRides.riding(p) then
			waiting += 1
			if p:GetAttribute(LobbyStart.ATTRIBUTE) then ready += 1 end
		end
	end
	return waiting, ready
end

--- When the round should start (server time) given `players` at `now`, or
-- nil (no clock).
function LobbyStart.target(players, now)
	local waiting, ready = LobbyStart.count(players)
	if ready == 0 then return nil end
	local L = Constants.LOBBY
	return now + (ready >= waiting and L.ALL_READY or L.FILL_SECONDS)
end

return LobbyStart
