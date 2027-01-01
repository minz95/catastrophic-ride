-- CharacterGate.server.lua
-- Nobody gets a character before Junk Town's spawn stands.
--
-- The place has Players.CharacterAutoLoads off (Rojo project). In a
-- published place the server's scripts take seconds to boot (baked models,
-- three maps) while the first player is already in: their character loaded
-- at once, before LobbyManager had built the town, and fell through the sky
-- (or stood on the place's old plain platform) until the net caught it
-- (Studio 2027-01-01: joined at 29.98 s, town and LOBBY at 32.79 s). Here
-- we wait for the spawn pad (LobbyHub builds the ground and LobbySpawn
-- first), turn auto-loading on (respawns after a death work as always) and
-- load everyone still without a character. If the town never comes, we
-- let them in anyway after GIVE_UP seconds.

local Players = game:GetService("Players")

local GIVE_UP = 20

local hub = workspace:WaitForChild("LobbyHub", GIVE_UP)
if hub then hub:WaitForChild("LobbySpawn", GIVE_UP) end

Players.CharacterAutoLoads = true

local function load(player)
	if player.Parent and not player.Character then
		pcall(function() player:LoadCharacter() end)
	end
end
-- (anyone joining from now on is loaded by the engine)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(load, p) end
