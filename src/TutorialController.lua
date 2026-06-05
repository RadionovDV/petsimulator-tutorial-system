-- TutorialController.lua
-- Client-side tutorial state machine. Each step runs in its own task.spawn,
-- waits for its prerequisite condition, then executes the tutorial interaction.
-- Progress is persisted via Remotes -> PlayerDataServer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local PlayerDataClient = require(ReplicatedStorage.PlayerData.PlayerDataClient)
local UpgradeConfig = require(ReplicatedFirst.UpgradeConfig)
local LocationConfig = require(ReplicatedStorage.LocationConfig)
local TutorialArrowManager = require(script.TutorialArrowManager)
local Remotes = ReplicatedStorage.Remotes

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TutorialController = {}

-- Helpers --------------------------------------------------------------------

local function _saveProgress(progress)
	local remote = Remotes:FindFirstChild("UpdateTutorialProgress")
	if remote then
		remote:FireServer(progress)
	end
end

local function _getPlayerPos()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

local function _getPlayerRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function _resolveGui(pathParts)
	local current = playerGui
	for _, name in pathParts do
		local ok, child = pcall(current.WaitForChild, current, name, 2)
		if not ok or not child then return nil end
		current = child
	end
	return current
end

local function _findBuyableTile()
	local board = _resolveGui({ "MenuGui", "Upgrade", "Canvas", "Board" })
	if not board then return nil end
	for _, child in board:GetChildren() do
		if child:IsA("CanvasGroup") then
			local btn = child:FindFirstChild("TileButton")
			if btn and btn:IsA("ImageButton") and btn.Active then
				return btn
			end
		end
	end
	return nil
end

local function _getCombatController()
	return require(script.Parent.CombatController)
end

-- Step definitions -----------------------------------------------------------

local function _stepFirstVisit(progress)
	local rollButton = _resolveGui({ "GameplayGui", "BottomSide", "Roll", "RollButton" })
	if not rollButton then return end

	TutorialArrowManager.ShowUIArrow(rollButton, playerGui)
	rollButton.Activated:Wait()
	TutorialArrowManager.HideAll()
end

local function _stepFirstPet(progress)
	-- Dynamic arrow pointing at nearest enemy
	local CombatController = _getCombatController()
	TutorialArrowManager.ShowWorkspaceArrowDynamic(function()
		local pos = _getPlayerPos()
		if not pos then return nil end
		return CombatController.GetNearestEnemyPosition(pos)
	end)

	-- Count enemy kills
	local kills = progress.firstPetKills or 0
	while kills < 3 do
		Remotes.EnemyDefeated.OnClientEvent:Wait()
		kills = kills + 1
		progress.firstPetKills = kills
		_saveProgress(progress)
	end
	TutorialArrowManager.HideAll()
end

local function _stepFirstUpgrade(progress)
	print("upgrade")
	local menuGui = playerGui:WaitForChild("MenuGui")
	local upgradeWindow = menuGui:WaitForChild("Upgrade")
	local upgradeHudButton = _resolveGui({ "GameplayGui", "BottomSide", "Upgrade", "UpgradeButton" })

	-- 1. Point at HUD Upgrade button; wait for menu to open via button click
	if upgradeHudButton then
		TutorialArrowManager.ShowUIArrow(upgradeHudButton, playerGui)
		upgradeHudButton.Activated:Wait()
	end
	TutorialArrowManager.HideAll()
	task.wait(0.3)


	-- 2. Point at first buyable tile; wait for purchase
	local tileButton = _findBuyableTile()
	if tileButton then
		TutorialArrowManager.ShowUIArrow(tileButton, playerGui)

		local ownedBefore = PlayerDataClient.get("upgrades") or {}
		local countBefore = 0
		for _ in ownedBefore do countBefore = countBefore + 1 end

		while true do
			PlayerDataClient.updated:Wait()
			local ownedNow = PlayerDataClient.get("upgrades") or {}
			local countNow = 0
			for _ in ownedNow do countNow = countNow + 1 end
			if countNow > countBefore then break end
		end
	end
	TutorialArrowManager.HideAll()

	local closeButton = _resolveGui({ "MenuGui", "Upgrade", "CloseButton" })
	if closeButton then
		TutorialArrowManager.ShowUIArrow(closeButton, playerGui)

		local ownedBefore = PlayerDataClient.get("upgrades") or {}
		local countBefore = 0
		for _ in ownedBefore do countBefore = countBefore + 1 end

		while true do
			closeButton.Activated:Wait()
			break
		end
	end
	TutorialArrowManager.HideAll()
	
	-- 3. Workspace arrow on enemy; kill once
	local CombatController = _getCombatController()
	TutorialArrowManager.ShowWorkspaceArrowDynamic(function()
		local pos = _getPlayerPos()
		if not pos then return nil end
		return CombatController.GetNearestEnemyPosition(pos)
	end)
	Remotes.EnemyDefeated.OnClientEvent:Wait()
	TutorialArrowManager.HideAll()

	-- 4. Point at Roll button; wait for player to roll
	local rollButton = _resolveGui({ "GameplayGui", "BottomSide", "Roll", "RollButton"})
	if rollButton then
		TutorialArrowManager.ShowUIArrow(rollButton, playerGui)
		rollButton.Activated:Wait()
	end
	TutorialArrowManager.HideAll()
end

local function _stepAutoRollUpgrade(progress)
	local menuGui = playerGui:WaitForChild("MenuGui")
	local rollWindow = menuGui:WaitForChild("Roll")
	local rollHudButton = _resolveGui({ "GameplayGui", "BottomSide", "Roll" })

	-- 1. Point at HUD Roll button; wait for player to click it
	if rollHudButton then
		TutorialArrowManager.ShowUIArrow(rollHudButton, playerGui)
		rollHudButton.Activated:Wait()
	end
	TutorialArrowManager.HideAll()
	task.wait(0.3)

	-- 2. Point at AutoRoll button; wait for click
	local autoRollBtn = _resolveGui({ "MenuGui", "Roll", "Background", "ViewingRoll", "AutoRoll" })
	if autoRollBtn and autoRollBtn:IsA("ImageButton") then
		TutorialArrowManager.ShowUIArrow(autoRollBtn, playerGui)
		autoRollBtn.Activated:Wait()
		TutorialArrowManager.HideAll()
		task.wait(0.3)
	end

	-- 3. Point at HideRoll button; wait for click
	local hideRollBtn = _resolveGui({ "MenuGui", "Roll", "Background", "ViewingRoll", "HideRoll" })
	if hideRollBtn and hideRollBtn:IsA("ImageButton") then
		TutorialArrowManager.ShowUIArrow(hideRollBtn, playerGui)
		hideRollBtn.Activated:Wait()
		TutorialArrowManager.HideAll()
	end

	-- 4. Brief delay for roll menu to close after HideRoll
	task.wait(0.5)
end

local function _stepNewLocation(progress)
	-- Gate reference
	local billboardAttachment = Workspace:FindFirstChild("Location1")
		and Workspace.Location1:FindFirstChild("Gate")
		and Workspace.Location1.Gate:FindFirstChild("Back")
		and Workspace.Location1.Gate.Back:FindFirstChild("BillboardAttachment")
	
	if not billboardAttachment then return end

	local arrowShown = false
	local hasShownUI = false
	local unlockBtn = nil
	local hbConn

	-- Distance-check loop in Heartbeat
	local hbConn = RunService.Heartbeat:Connect(function()
		local root = _getPlayerRoot()
		if not root then return end
		local dist = (root.Position - billboardAttachment.WorldPosition).Magnitude
		
		if dist > 30 then
			if hasShownUI then
				TutorialArrowManager.HideAll()
				TutorialArrowManager.ShowWorkspaceArrow(billboardAttachment)
				hasShownUI = false
			end
		else
			if not hasShownUI then
				TutorialArrowManager.HideAll()
				local location = playerGui:FindFirstChild("Location1")
				local lockerInfo = location:FindFirstChild("LockerInfo")
				local unlock = lockerInfo:FindFirstChild("Unlock")
				local unlockBtn = unlock:FindFirstChild("UnlockButton")
				
				if unlockBtn then
					TutorialArrowManager.ShowUIArrow(unlockBtn, playerGui)
					hasShownUI = true
				end
			end
		end
	end)

	-- Give Heartbeat at least one frame to assess distance
	task.wait()

	-- Wait for unlock button to appear and be clicked
	while not unlockBtn do
		task.wait(0.2)
	end
	print(unlockBtn)
	if unlockBtn:IsA("ImageButton") then
		unlockBtn.Activated:Wait()
	end
	TutorialArrowManager.HideAll()
end

-- Step registry ---------------------------------------------------------------

local STEPS = {
	--{
	--	id = "FirstVisit",
	--	prerequisite = function()
	--		return true
	--	end,
	--	run = _stepFirstVisit,
	--},
	--{
	--	id = "FirstPet",
	--	prerequisite = function()
	--		return #(PlayerDataClient.get("equippedPets") or {}) > 0
	--	end,
	--	run = _stepFirstPet,
	--},
	--{
	--	id = "FirstUpgrade",
	--	prerequisite = function()
	--		local upgrades = PlayerDataClient.get("upgrades") or {}
	--		local coins = PlayerDataClient.get("coins") or 0
	--		for upgradeId, config in UpgradeConfig do
	--			if not config.nodePosition then continue end
	--			if upgrades[upgradeId] then continue end
	--			if config.requires and not upgrades[config.requires] then continue end
	--			if coins >= config.cost then return true end
	--		end
	--		return false
	--	end,
	--	run = _stepFirstUpgrade,
	--},
	--{
	--	id = "AutoRollUpgrade",
	--	prerequisite = function()
	--		local upgrades = PlayerDataClient.get("upgrades") or {}
	--		return upgrades.autoll == true
	--	end,
	--	run = _stepAutoRollUpgrade,
	--},
	{
		id = "NewLocation",
		prerequisite = function()
			return true
			--local unlockedLocations = PlayerDataClient.get("unlockedLocations") or {}
			--for _, locationId in unlockedLocations do
			--	if locationId == "Location2" then
			--		return false
			--	end
			--end
			--return (PlayerDataClient.get("coins") or 0) >= LocationConfig.Location2.unlockCost
		end,
		run = _stepNewLocation,
	},
}

-- Entry point ----------------------------------------------------------------

function TutorialController.Start()
	if not PlayerDataClient.hasLoaded() then
		PlayerDataClient.loaded:Wait()
	end

	local progress = PlayerDataClient.get("tutorialProgress")
	if type(progress) ~= "table" then
		progress = { completed = {}, firstPetKills = 0 }
	end
	if not progress.completed then progress.completed = {} end
	if not progress.firstPetKills then progress.firstPetKills = 0 end

	-- Cleanup on player leave
	Players.PlayerRemoving:Connect(function(p)
		if p == player then
			TutorialArrowManager.HideAll()
		end
	end)

	-- Launch each pending step in its own thread.
	-- Each step waits for its own prerequisite, then runs.
	for _, def in STEPS do
		if progress.completed[def.id] then
			continue
		end

		task.spawn(function()
			while not def.prerequisite() do
				--local connect
				--connect = PlayerDataClient.updated:Connect(function(key, value)
				--	connect:Disconnect()
				--end)
				PlayerDataClient.updated:Wait()
			end

			def.run(progress)
			progress.completed[def.id] = true
			_saveProgress(progress)
			--local ok, err = pcall(def.run, progress)
			--if ok then
			--	progress.completed[def.id] = true
			--	_saveProgress(progress)
			--else
			--	warn(string.format("TutorialController: step %q error: %s", def.id, tostring(err)))
			--end
		end)
	end
end

return TutorialController