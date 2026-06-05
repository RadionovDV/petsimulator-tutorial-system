-- TutorialService.lua
-- Server-side tutorial progress persistence handler.
-- Creates UpdateTutorialProgress RemoteEvent in ReplicatedStorage.Remotes
-- and listens for client updates to store in PlayerDataServer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerDataServer = require(ReplicatedStorage.PlayerData.PlayerDataServer)

local TutorialService = {}

function TutorialService.StartListening()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end

	local remote = remotes:FindFirstChild("UpdateTutorialProgress")
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = "UpdateTutorialProgress"
		remote.Parent = remotes
	end

	remote.OnServerEvent:Connect(function(player, progress)
		if typeof(progress) ~= "table" then
			return
		end
		if not PlayerDataServer.hasLoaded(player) then
			return
		end
		PlayerDataServer.setValue(player, "tutorialProgress", progress)
	end)
end

return TutorialService