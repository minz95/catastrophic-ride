-- CharacterMove.lua
-- Moves a character somewhere far (FARMING's move onto the farm, FarmRescue,
-- the plaza and its fall net, back from the GP / luge, onto a start pad).
-- A player's character is simulated by that player's client: a CFrame set
-- only on the server was undone by the client's next physics update, sent
-- from where it still stood (Studio first-minute 2026-12-31: 3 s into
-- FARMING the player still stood on Junk Town's spawn; live: "dragged back in
-- place" over and over as FarmRescue pulled them in). So the server moves it
-- (what the server sees at once) and tells the player's client to move its
-- own character (RemoteEvents.PlaceCharacter → StarterPlayerScripts/
-- PlaceCharacter). Bots have no client: the server's move is the move.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RemoteEvents = require(ReplicatedStorage.RemoteEvents)
local SessionManager = require(ServerScriptService.SessionManager)

local CharacterMove = {}

--- Puts `actor`'s character (player or bot) at `cf`, standing still.
-- Returns true when it had a character to move.
function CharacterMove.to(actor, cf)
	local char = actor and actor.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	local moved = pcall(function() char:PivotTo(cf) end)
	if not moved or (root.Position - cf.Position).Magnitude > 1 then root.CFrame = cf end
	if not SessionManager.isBot(actor) then
		pcall(function() RemoteEvents.PlaceCharacter:FireClient(actor, cf) end)
	end
	return true
end

return CharacterMove
