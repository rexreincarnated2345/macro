local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local RARE_TIERS = {
	["Enigmation"] = true,
	["Exotic"] = true,
	["Impossible"] = true,
	["Mystery"] = true,
	["Mythic"] = true,
	["Theoretically Possible"] = true,
	["Transgangdent"] = true,
	["Unflammable"] = true,
	["Zenid"] = true,
}

-- Edit these to match your actual route to the destination
local DESTINATION_CHECKPOINTS = {
	{ axis = "Z", dir = -1, duration = 1.0 },
	{ axis = "X", dir = 1, duration = 1.0 },
}

local MINE_RANGE = 12
local MINE_TIMEOUT = 15
local AUTO_RESTART_ON_RESET = true

-- Remove stale GUI on re-execute
local existing = playerGui:FindFirstChild("AutoMovementUI")
if existing then
	existing:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoMovementUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(240, 165)
frame.Position = UDim2.fromScale(0.05, 0.4)
frame.BackgroundColor3 = Color3.fromRGB(28, 30, 36)
frame.BorderSizePixel = 0
frame.Parent = screenGui

local function makeButton(text, yOffset, color)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -20, 0, 32)
	btn.Position = UDim2.fromOffset(10, yOffset)
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Text = text
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Parent = frame
	return btn
end

local startButton = makeButton("Start", 10, Color3.fromRGB(46, 125, 50))
local pauseButton = makeButton("Pause", 48, Color3.fromRGB(180, 120, 20))
local stopButton = makeButton("Stop", 86, Color3.fromRGB(160, 45, 45))
local closeButton = makeButton("Close", 124, Color3.fromRGB(70, 74, 84))

local isRunning = false
local isPaused = false
local isMiningRare = false
local hasReachedDestination = false
local isRestartingFromReset = false
local isMouseHeld = false
local runGeneration = 0
local heldKeys = {}
local rareQueue = {}
local seenOres = {}

local function sendKey(keyCode, down)
	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendKeyEvent(down, keyCode, false, game)
		end)
	end
end

local function setKeyHold(keyCode, hold)
	if heldKeys[keyCode] == hold then return end
	heldKeys[keyCode] = hold
	sendKey(keyCode, hold)
end

local function releaseAllKeys()
	for keyCode, isDown in pairs(heldKeys) do
		if isDown then
			heldKeys[keyCode] = false
			sendKey(keyCode, false)
		end
	end
end

local function setMouseHold(hold)
	if hold == isMouseHeld then return end
	isMouseHeld = hold

	if type(mouse1press) == "function" and type(mouse1release) == "function" then
		pcall(hold and mouse1press or mouse1release)
	end
end

local function releaseCameraAim()
	setMouseHold(false)
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function stopMovementAndInputs()
	releaseAllKeys()
	releaseCameraAim()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:Move(Vector3.zero, false)
	end
end

local function restoreCameraAndInput()
	stopMovementAndInputs()
	player.CameraMode = Enum.CameraMode.Classic
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

local function enterFirstPerson()
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
end

local function setCameraYaw(degrees)
	if not camera then return end
	local pos = camera.CFrame.Position
	camera.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(degrees), 0)
end

local function aimCameraAtOre(orePos)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and orePos then
		local flatTarget = Vector3.new(orePos.X, root.Position.Y, orePos.Z)
		if (flatTarget - root.Position).Magnitude > 0.05 then
			root.CFrame = CFrame.lookAt(root.Position, flatTarget)
		end
	end
	if camera and orePos then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(camera.CFrame.Position, orePos)
	end
end

local function ensureEquippedTool()
	local char = player.Character
	if not char then return nil end
	local tool = char:FindFirstChildOfClass("Tool")
	if tool then return tool end

	local backpack = player:FindFirstChildOfClass("Backpack")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local candidate = backpack and backpack:FindFirstChildOfClass("Tool")
	if candidate and hum then
		hum:EquipTool(candidate)
		return candidate
	end
	return nil
end

local function pulseSingleClick()
	local tool = ensureEquippedTool()
	if tool then
		pcall(function()
			tool:Activate()
		end)
	end

	if type(mouse1click) == "function" then
		pcall(mouse1click)
	end
end

local function triggerFastLocalMine()
	local tool = ensureEquippedTool()
	if tool then
		pcall(function()
			tool:Activate()
		end)
	end

	if _G.ToggleMining ~= nil then
		_G.ToggleMining = true
	end

	if type(mouse1press) == "function" and type(mouse1release) == "function" then
		setMouseHold(true)
	elseif type(mouse1click) == "function" then
		pcall(mouse1click)
	end
end

local function waitWhilePausedOrMining(gen)
	while isRunning and gen == runGeneration and (isPaused or isMiningRare) do
		releaseAllKeys()
		task.wait(0.05)
	end
end

local function getOreTier(inst)
	if not inst then return nil end
	local attrTier = inst:GetAttribute("Tier") or inst:GetAttribute("Rarity")
	if type(attrTier) == "string" then
		return attrTier
	end
	local tierValue = inst:FindFirstChild("Tier") or inst:FindFirstChild("Rarity")
	if tierValue and tierValue:IsA("ValueBase") then
		return tostring(tierValue.Value)
	end
	return nil
end

local function getOrePosition(ore)
	if not ore or not ore.Parent then return nil end
	if ore:IsA("BasePart") then
		return ore.Position
	end
	if ore:IsA("Model") then
		return ore:GetPivot().Position
	end
	return nil
end

local function enqueueIfRare(inst)
	if seenOres[inst] then return end
	local tier = getOreTier(inst)
	if tier and RARE_TIERS[tier] then
		seenOres[inst] = true
		table.insert(rareQueue, inst)
	end
end

Workspace.DescendantAdded:Connect(function(desc)
	task.defer(function()
		enqueueIfRare(desc)
	end)
end)

local function keyForWorldDirection(dirVec)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return Enum.KeyCode.W end

	local localDir = root.CFrame:VectorToObjectSpace(Vector3.new(dirVec.X, 0, dirVec.Z))
	if math.abs(localDir.Z) >= math.abs(localDir.X) then
		return localDir.Z < 0 and Enum.KeyCode.W or Enum.KeyCode.S
	else
		return localDir.X > 0 and Enum.KeyCode.D or Enum.KeyCode.A
	end
end

local function mineRareOreUntilGone(ore, gen)
	if not ore or not ore.Parent then return end
	isMiningRare = true
	releaseAllKeys()

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local startTime = os.clock()

	while isRunning and gen == runGeneration and ore and ore.Parent do
		if isPaused then
			stopMovementAndInputs()
			task.wait(0.05)
			continue
		end

		if os.clock() - startTime > MINE_TIMEOUT then
			break
		end

		local orePos = getOrePosition(ore)
		if root and orePos then
			local delta = orePos - root.Position
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDist > MINE_RANGE then
				releaseCameraAim()
				aimCameraAtOre(orePos)
				local moveKey = keyForWorldDirection(delta.Unit)
				for _, k in ipairs({ Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D }) do
					setKeyHold(k, k == moveKey)
				end
			else
				releaseAllKeys()
				aimCameraAtOre(orePos)
				triggerFastLocalMine()
			end
		else
			releaseAllKeys()
			triggerFastLocalMine()
		end

		RunService.Heartbeat:Wait()
	end

	stopMovementAndInputs()
	isMiningRare = false
end

local function axisToKey(axis, dir)
	if axis == "Z" then
		return dir < 0 and Enum.KeyCode.W or Enum.KeyCode.S
	else
		return dir > 0 and Enum.KeyCode.D or Enum.KeyCode.A
	end
end

local function pulseAxis(axis, dir, duration, allowRareInterrupt, gen)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local key = axisToKey(axis, dir)
	local elapsed = 0

	while isRunning and gen == runGeneration and elapsed < duration do
		if isPaused or (allowRareInterrupt and isMiningRare) then
			releaseAllKeys()
			waitWhilePausedOrMining(gen)
			continue
		end

		setKeyHold(key, true)
		local step = math.min(0.05, duration - elapsed)
		task.wait(step)
		elapsed += step
	end

	setKeyHold(key, false)
end

local function drainRareQueue(gen)
	while isRunning and gen == runGeneration and #rareQueue > 0 do
		while isRunning and gen == runGeneration and isPaused do
			releaseAllKeys()
			task.wait(0.05)
		end
		if not isRunning or gen ~= runGeneration then break end

		local ore = table.remove(rareQueue, 1)
		if ore and ore.Parent then
			setCameraYaw(90)
			mineRareOreUntilGone(ore, gen)
		end
	end
end

local function walkDestinationCheckpoints(gen)
	for _, cp in ipairs(DESTINATION_CHECKPOINTS) do
		if not isRunning or gen ~= runGeneration then return false end
		while isRunning and gen == runGeneration and isPaused do
			releaseAllKeys()
			task.wait(0.05)
		end
		if not isRunning or gen ~= runGeneration then return false end
		-- Do not let rare ores interrupt the initial walk to destination
		pulseAxis(cp.axis, cp.dir, cp.duration, false, gen)
	end
	return isRunning and gen == runGeneration
end

local function startSession(gen)
	isRunning = true
	isPaused = false
	isMiningRare = false
	hasReachedDestination = false
	pauseButton.Text = "Pause"
	enterFirstPerson()

	if not hasReachedDestination then
		local completed = walkDestinationCheckpoints(gen)
		if not completed then
			releaseAllKeys()
			return
		end
		hasReachedDestination = true
	end

	while isRunning and gen == runGeneration do
		drainRareQueue(gen)
		waitWhilePausedOrMining(gen)

		for _, cp in ipairs(DESTINATION_CHECKPOINTS) do
			if not isRunning or gen ~= runGeneration then break end
			drainRareQueue(gen)
			waitWhilePausedOrMining(gen)
			pulseAxis(cp.axis, cp.dir, cp.duration, true, gen)
			if isRunning and gen == runGeneration and not isPaused and not isMiningRare then
				pulseSingleClick()
			end
		end
		task.wait(0.1)
	end

	releaseAllKeys()
end

local function scheduleAutoRestart()
	if not AUTO_RESTART_ON_RESET or isRestartingFromReset then return end
	isRestartingFromReset = true

	task.spawn(function()
		local gen = runGeneration
		local char = player.Character
		if not char then
			char = player.CharacterAdded:Wait()
		else
			-- Wait briefly for respawn if the current character is dying/resetting
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health <= 0 then
				char = player.CharacterAdded:Wait()
			else
				local deadline = os.clock() + 5
				while os.clock() < deadline and player.Character == char do
					task.wait(0.1)
				end
				if player.Character ~= char then
					char = player.Character
				end
			end
		end

		if char then
			char:WaitForChild("HumanoidRootPart", 10)
		end
		task.wait(0.5)

		isRestartingFromReset = false
		if gen == runGeneration and screenGui.Parent then
			startSession(gen)
		end
	end)
end

startButton.MouseButton1Click:Connect(function()
	if isRunning then
		isPaused = false
		pauseButton.Text = "Pause"
		return
	end
	runGeneration += 1
	local gen = runGeneration
	task.spawn(function()
		startSession(gen)
	end)
end)

pauseButton.MouseButton1Click:Connect(function()
	if not isRunning then return end
	isPaused = not isPaused
	pauseButton.Text = isPaused and "Resume" or "Pause"
	if isPaused then
		stopMovementAndInputs()
	end
end)

stopButton.MouseButton1Click:Connect(function()
	runGeneration += 1
	isRunning = false
	isPaused = false
	isMiningRare = false
	hasReachedDestination = false
	isRestartingFromReset = false
	pauseButton.Text = "Pause"
	restoreCameraAndInput()
end)

closeButton.MouseButton1Click:Connect(function()
	runGeneration += 1
	isRunning = false
	isPaused = false
	isMiningRare = false
	hasReachedDestination = false
	isRestartingFromReset = false
	restoreCameraAndInput()
	screenGui:Destroy()
end)

SoundService.DescendantAdded:Connect(function(sound)
	if sound:IsA("Sound") and (sound.Name == "ResetSound" or sound.Name == "CakeCoreSpecialReset") then
		runGeneration += 1
		isRunning = false
		isPaused = false
		isMiningRare = false
		hasReachedDestination = false
		pauseButton.Text = "Pause"
		restoreCameraAndInput()
		scheduleAutoRestart()
	end
end)
