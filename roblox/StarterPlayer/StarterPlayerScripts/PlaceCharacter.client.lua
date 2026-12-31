-- PlaceCharacter.client.lua
-- The server moves us far (onto the farm when FARMING starts, FarmRescue):
-- this client simulates our character, so a move made only on the server
-- was undone by our next physics update from where we still stood (the
-- character snapped back to Junk Town and was pulled in again and again).
-- We move it ourselves (Modules/CharacterMove on the server sends where).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemoteEvents = require(ReplicatedStorage.RemoteEvents)

local LocalPlayer = Players.LocalPlayer

RemoteEvents.PlaceCharacter.OnClientEvent:Connect(function(cf)
	if typeof(cf) ~= "CFrame" then return end
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	char:PivotTo(cf)
end)
