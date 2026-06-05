-- TutorialArrowManager.lua
-- Client-side arrow lifecycle: UI arrow (Tween animation in PlayerGui) and
-- Workspace arrow (Heartbeat-driven 3D model pointing at a target).
-- Only one arrow is visible at a time; ShowXxx automatically hides the prior one.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local tutorialArrowTemplate = ReplicatedStorage.UI.Objects:WaitForChild("TutorialArrow")

local player = Players.LocalPlayer
local playerGui = player.PlayerGui

local TutorialArrowManager = {}

-- Internal state -------------------------------------------------------------
local active = {
	kind = nil, -- "ui" | "workspace" | nil
	arrowInstance = nil,
	heartbeatConn = nil,
	tweenConn = nil,
	tween = nil,
	connections = {},
}

local function _reset()
	if active.tween then
		active.tween:Cancel()
	end
	if active.tweenConn then
		active.tweenConn:Disconnect()
	end
	if active.heartbeatConn then
		active.heartbeatConn:Disconnect()
	end
	for _, c in active.connections do
		c:Disconnect()
	end
	if active.arrowInstance then
		active.arrowInstance:Destroy()
	end
	active.kind = nil
	active.arrowInstance = nil
	active.heartbeatConn = nil
	active.tweenConn = nil
	active.tween = nil
	active.connections = {}
end

-- Helper: get player root part (handles character changes)
local function _getRootPart()
	local char = player.Character
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
end

-- Helper: convert a GUI element's screen position to UDim2 offset
local function _screenPosToOffset(element)
	local absPos = element.AbsolutePosition
	local absSize = element.AbsoluteSize
	return UDim2.fromOffset(absPos.X + absSize.X / 2, absPos.Y + absSize.Y / 2)
end

-- Public API -----------------------------------------------------------------

--- Shows a UI arrow positioned on top of the target UI element.
--- The arrow bounces via Tween on IconLabel.Position.
--- @param targetFrame Instance - the GUI element to point at
--- @param playerGui Instance - the player's PlayerGui
function TutorialArrowManager.ShowUIArrow(targetFrame, playerGui)
	_reset()
	active.kind = "ui"

	local template = ReplicatedStorage.UI.Objects:FindFirstChild("TutorialGui")
		or game:GetService("StarterGui"):FindFirstChild("TutorialGui")
	if not template then
		warn("TutorialArrowManager: TutorialGui template not found")
		return
	end

	local gui = template:Clone()
	gui.Parent = playerGui
	gui.ResetOnSpawn = false
	active.arrowInstance = gui

	local background = gui:WaitForChild("Background")
	local arrowFrame = background:WaitForChild("TutorialArrow")
	local iconLabel = arrowFrame:WaitForChild("IconLabel")

	-- Position the arrow at the target element
	task.wait()
	arrowFrame.Position = _screenPosToOffset(targetFrame)

	-- Start bounce Tween loop
	local function bounceLoop()
		iconLabel.Position = UDim2.new(0, 0, 0, 0)
		local tweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		active.tween = TweenService:Create(iconLabel, tweenInfo, { Position = UDim2.fromScale(0, 0.1) })
		active.tweenConn = active.tween.Completed:Connect(function()
			if active.kind ~= "ui" then return end
			bounceLoop()
		end)
		active.tween:Play()
	end
	bounceLoop()
end

--- Shows a Workspace arrow that always looks at a fixed target instance.
--- Arrow is positioned 5 studs from the player toward the target.
--- @param targetInstance Instance - a BasePart or Model to point at
function TutorialArrowManager.ShowWorkspaceArrow(targetInstance)
	_reset()
	active.kind = "workspace"

	local template = ReplicatedStorage:FindFirstChild("Assets")
		and ReplicatedStorage.Assets:FindFirstChild("TutorialArrow")
	if not template then
		warn("TutorialArrowManager: TutorialArrow model not found in ServerStorage.Assets")
		return
	end

	local arrow = template:Clone()
	arrow.Parent = workspace
	active.arrowInstance = arrow

	local primaryPart = arrow.PrimaryPart or arrow:FindFirstChildWhichIsA("BasePart")
	if not primaryPart then
		arrow:Destroy()
		active.arrowInstance = nil
		warn("TutorialArrowManager: arrow model has no PrimaryPart or BasePart")
		return
	end

	active.heartbeatConn = RunService.Heartbeat:Connect(function()
		local root = _getRootPart()
		if not root then return end
		
		local rawTarget = targetInstance:IsA("BasePart") and targetInstance.Position
			or (targetInstance:IsA("Model") and targetInstance:GetPrimaryPartCFrame())
			or targetInstance:IsA("Attachment") and targetInstance.WorldPosition
			or nil
		
		if not rawTarget then
			_reset()
			return
		end

		local targetPos = typeof(rawTarget) == "CFrame" and rawTarget.Position or rawTarget
		local direction = (targetPos - root.Position).Unit
		local arrowPos = root.Position + direction * 5
		arrow:PivotTo(CFrame.lookAt(arrowPos, targetPos))
	end)
end

--- Shows a Workspace arrow that dynamically tracks a target each frame.
--- Arrow is positioned 5 studs from the player toward the target.
--- If getTargetFn returns nil (no enemy), the arrow is hidden.
--- @param getTargetFn function - returns a Vector3 or CFrame target position
function TutorialArrowManager.ShowWorkspaceArrowDynamic(getTargetFn)
	_reset()
	active.kind = "workspace"

	local template = ReplicatedStorage:FindFirstChild("Assets")
		and ReplicatedStorage.Assets:FindFirstChild("TutorialArrow")
	if not template then
		warn("TutorialArrowManager: TutorialArrow model not found")
		return
	end

	local arrow = template:Clone()
	arrow.Parent = workspace
	active.arrowInstance = arrow

	arrow:PivotTo(CFrame.new(0, -100, 0))

	active.heartbeatConn = RunService.Heartbeat:Connect(function()
		local root = _getRootPart()
		if not root then return end

		local rawTarget = getTargetFn()
		if not rawTarget then
			_reset()
			return
		end

		local targetPos = typeof(rawTarget) == "CFrame" and rawTarget.Position or rawTarget
		local direction = (targetPos - root.Position).Unit
		local arrowPos = root.Position + direction * 5
		arrow:PivotTo(CFrame.lookAt(arrowPos, targetPos))
	end)
end

--- Hides and destroys the currently active arrow.
function TutorialArrowManager.HideAll()
	_reset()
end

return TutorialArrowManager