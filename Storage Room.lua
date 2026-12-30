--[[]
Made by Chrono
Fixed by GmdRipper
Credits to noob_playzz
Only for hotel-
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local LocalPlayer = Players.LocalPlayer

local DOOR_URL = "https://github.com/GmdRipper/Custom-Rooms/blob/main/Storage%20Door.rbxm?raw=true"
local ROOM_URL = "https://github.com/GmdRipper/Custom-Rooms/blob/main/StorageRoom.rbxm?raw=true"

local DOOR_FILE = "DoorsStorageDoor.rbxm"
local ROOM_FILE = "DoorsStorageRoom.rbxm"

local DOOR_OFFSET = 0.5
local ROOM_OFFSET = 1
local SPAWN_CHANCE = 1.00

local checkedRooms = {}
local customAssetFn = getcustomasset or getsynasset

local function isValidAssetBytes(data)
	if type(data) ~= "string" or #data < 32 then
		return false
	end
	local head = string.sub(data, 1, 64):lower()
	if head:find("<!doctype html", 1, true) or head:find("<html", 1, true) then
		return false
	end
	return true
end

local function safeDeleteFile(fileName)
	if delfile and isfile and isfile(fileName) then
		pcall(function()
			delfile(fileName)
		end)
	end
end

local function ensureAssetFileCached(url, fileName, forceRedownload)
	if not (writefile and customAssetFn and isfile) then
		return nil
	end

	if forceRedownload then
		safeDeleteFile(fileName)
	end

	if isfile(fileName) then
		local okRead, existing = pcall(function()
			return readfile and readfile(fileName) or nil
		end)
		if okRead and existing and not isValidAssetBytes(existing) then
			safeDeleteFile(fileName)
		end
	end

	if not isfile(fileName) then
		local okFetch, rawData = pcall(function()
			if typeof(request) == "function" then
				local res = request({ Url = url, Method = "GET" })
				if res and res.StatusCode == 200 and type(res.Body) == "string" and isValidAssetBytes(res.Body) then
					return res.Body
				end
			end
			local body = game:HttpGet(url)
			if isValidAssetBytes(body) then
				return body
			end
			return nil
		end)

		if okFetch and rawData then
			local okWrite = pcall(function()
				writefile(fileName, rawData)
			end)
			if not okWrite then
				return nil
			end
		end
	end

	if isfile(fileName) then
		local okAsset, assetId = pcall(function()
			return customAssetFn(fileName)
		end)
		if okAsset and type(assetId) == "string" and assetId ~= "" then
			return assetId
		end
	end

	return nil
end

local function loadAssetModel(url, fileName)
	local assetId = ensureAssetFileCached(url, fileName, false)
	if not assetId then
		return nil
	end

	local okObj, objects = pcall(function()
		return game:GetObjects(assetId)
	end)
	if okObj and type(objects) == "table" and objects[1] then
		return objects[1]
	end

	-- If the cached file failed to load in GetObjects, redownload once and retry
	local freshAssetId = ensureAssetFileCached(url, fileName, true)
	if freshAssetId then
		local okRetry, retryObjects = pcall(function()
			return game:GetObjects(freshAssetId)
		end)
		if okRetry and type(retryObjects) == "table" and retryObjects[1] then
			return retryObjects[1]
		end
	end

	return nil
end

local function getPivotCFrame(obj)
	if not obj then
		return CFrame.new(0, 0, 0)
	end
	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Model") then
		return obj.PrimaryPart and obj.PrimaryPart.CFrame or obj:GetPivot()
	end
	return CFrame.new(0, 0, 0)
end

local function find(instance, path)
	local current = instance
	for _, name in ipairs(path) do
		if not current then
			return nil
		end
		current = current:FindFirstChild(name)
	end
	return current
end

-- Collects up to maxCount direct children with targetName along the given path
local function findFirstNChildrenAt(instance, path, targetName, maxCount)
	local parent = find(instance, path)
	if not parent then
		return {}
	end
	local result = {}
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == targetName then
			table.insert(result, child)
			if #result >= maxCount then
				break
			end
		end
	end
	return result
end

local function hasBlockingRoomObjects(roomFolder)
	if not roomFolder then
		return false
	end

	-- Check specifically inside this current roomFolder for LeverForGate or VentGrate
	local assets = roomFolder:FindFirstChild("Assets")
	if assets and assets:FindFirstChild("LeverForGate", true) then
		return true
	end
	if roomFolder:FindFirstChild("LeverForGate", true) then
		return true
	end
	if roomFolder:FindFirstChild("VentGrate", true) then
		return true
	end

	return false
end

local function collectFakeDoors(roomFolder)
	local doors = {}
	if not roomFolder then
		return doors
	end
	for _, desc in ipairs(roomFolder:GetDescendants()) do
		if desc.Name == "FakeDoor_Hotel" then
			table.insert(doors, desc)
		end
	end
	return doors
end

local function cap(s)
	pcall(function()
		firesignal(ReplicatedStorage.Bricks.Caption.OnClientEvent, s)
	end)
end

local function triggerBreakLights(currentRoom)
	if not currentRoom then
		return
	end

	if not ReplicatedStorage:FindFirstChild("ClientModules") then
		return
	end

	if not ReplicatedStorage.ClientModules:FindFirstChild("Module_Events") then
		return
	end

	local required = require(ReplicatedStorage.ClientModules.Module_Events)
	pcall(function()
		if required.breakLights then
			required.breakLights(currentRoom)
		end
	end)
end

local function giveGuidingCandle()
	pcall(function()
		local Functions = loadstring(game:HttpGet("https://raw.githubusercontent.com/RegularVynixu/Utilities/main/Functions.lua"))()
		local CustomShop = loadstring(game:HttpGet("https://raw.githubusercontent.com/RegularVynixu/Utilities/main/Doors/Custom%20Shop%20Items/Source.lua"))()
		local Candle = game:GetObjects("rbxassetid://11630702537")[1]
		if not Candle then
			return
		end

		local plr = Players.LocalPlayer
		Candle.Parent = plr:WaitForChild("Backpack")

		local Char = plr.Character or plr.CharacterAdded:Wait()
		local Hum = Char:FindFirstChildOfClass("Humanoid") or Char:WaitForChild("Humanoid")
		local RightArm = Char:FindFirstChild("RightUpperArm")
		local LeftArm = Char:FindFirstChild("LeftUpperArm")

		local AnimIdle = Instance.new("Animation")
		AnimIdle.AnimationId = "rbxassetid://9982615727"
		AnimIdle.Name = "IDleloplolo"

		local cam = Workspace.CurrentCamera
		local handle = Candle:FindFirstChild("Handle")
		local top = handle and handle:FindFirstChild("Top")
		local flame = top and top:FindFirstChild("Flame")
		local guidingEffect = flame and flame:FindFirstChild("GuidingLighteffect")
		local candleLight = guidingEffect and guidingEffect:FindFirstChild("EffectLight")

		if candleLight then
			candleLight.LockedToPart = true
			if candleLight:IsA("PointLight") then
				candleLight.Range = 100
			end
		end

		if handle then
			handle.Material = Enum.Material.Salt
		end

		local animator = Hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", Hum)
		local track = animator:LoadAnimation(AnimIdle)
		track.Looped = true

		local Equipped = false
		for _, v in pairs(Candle:GetDescendants()) do
			if v:IsA("BasePart") then
				v.CanCollide = false
			end
		end

		Candle.Equipped:Connect(function()
			Equipped = true
			track:Play()
		end)

		Candle.Unequipped:Connect(function()
			track:Stop()
			if RightArm then
				RightArm.Name = "RightUpperArm"
			end
			Equipped = false
		end)

		if cam then
			cam.ChildAdded:Connect(function(screech)
				if screech.Name == "Screech" and math.random(1, 400) ~= 1 then
					if Equipped then
						Debris:AddItem(screech, 0.05)
					end
				end
			end)
		end

		Candle.TextureId = "rbxassetid://11622366799"
	end)
end

local function setupRoomInteractions(roomFolder, roomModel)
	local charredRoom = roomModel:FindFirstChild("CharredRoom") or roomModel
	local charredFolder = charredRoom:FindFirstChild("Charred")

	-- Grab the first 4 Parts inside Charred before disabling CanTouch on barriers
	local charredParts = findFirstNChildrenAt(charredRoom, {"Charred"}, "Part", 4)
	local collisionPrompt = (charredFolder and charredFolder:FindFirstChild("CollisionPrompt", true)) or charredRoom:FindFirstChild("CollisionPrompt", true)
	local roomStart = (charredFolder and charredFolder:FindFirstChild("RoomStart", true)) or charredRoom:FindFirstChild("RoomStart", true)

	-- Remove barriers
	for _, part in ipairs(charredRoom:GetDescendants()) do
		if part:IsA("BasePart") then
			local isInvisible = part.Transparency == 1
			local isBlack = part.Color == Color3.fromRGB(0, 0, 0)
			local isBarrierName = string.find(string.lower(part.Name), "barrier") or string.find(string.lower(part.Name), "blocker")

			if isInvisible or isBlack or isBarrierName then
				part.CanCollide = false
				part.CanTouch = false
			end
		end
	end

	local strangePaintingModel = (charredFolder and charredFolder:FindFirstChild("Painting_Small"))
		or charredRoom:FindFirstChild("Painting_Small", true)

	local function applyStrangePaintingVisuals()
		if not strangePaintingModel then
			return
		end

		local frameObj = strangePaintingModel:FindFirstChild("Frame", true)
		if frameObj then
			if frameObj:IsA("BasePart") then
				frameObj.Color = Color3.fromRGB(80, 0, 0)
			elseif frameObj:IsA("GuiObject") then
				frameObj.BackgroundColor3 = Color3.fromRGB(80, 0, 0)
			end
		end

		local imageLabel = strangePaintingModel:FindFirstChild("ImageLabel", true)
		if imageLabel and imageLabel:IsA("ImageLabel") then
			local assetId = "rbxassetid://10657365540"
			local okContent = pcall(function()
				imageLabel.ImageContent = Content.fromAssetId(assetId)
			end)
			if not okContent then
				pcall(function()
					imageLabel.Image = assetId
				end)
			end
		end
	end

	applyStrangePaintingVisuals()

	local Charred_Painting_Small = find(charredRoom, {"Charred", "Painting_Small", "InteractPrompt"})
		or find(charredRoom, {"Charred", "Painting_Small", "ProximityPrompt"})
		or (strangePaintingModel and strangePaintingModel:FindFirstChildWhichIsA("ProximityPrompt", true))
	local Painting_VeryBig = find(charredRoom, {"Charred", "Painting_VeryBig", "InteractPrompt"}) or find(charredRoom, {"Charred", "Painting_VeryBig", "ProximityPrompt"})
	local Painting_Small = find(charredRoom, {"73", "Assets", "Painting_Small", "InteractPrompt"}) or find(charredRoom, {"73", "Assets", "Painting_Small", "ProximityPrompt"})

	local Note = find(charredRoom, {"Charred", "Old Note", "InteractPrompt"})
		or find(charredRoom, {"Charred", "Old Note"})
		or find(charredRoom, {"Charred", "Note", "OldNote", "InteractPrompt"})
	local WoodenCrate1 = find(charredRoom, {"73", "Assets", "WoodenCrate1", "InteractPrompt"}) or find(charredRoom, {"73", "Assets", "WoodenCrate1"})
	local CandleCrate = find(charredRoom, {"73", "Assets", "CandleCrate", "Base", "InteractPrompt"})

	if CandleCrate and CandleCrate:IsA("ProximityPrompt") then
		CandleCrate.HoldDuration = 5
	end

	local Bookcase1 = find(charredRoom, {"73", "Assets", "Bookcase1", "InteractPrompt"}) or find(charredRoom, {"73", "Assets", "Bookcase1"})

	local Burnt = find(charredRoom, {"73", "Assets", "Burnt", "InteractPrompt"})
	local Burnt2 = find(charredRoom, {"73", "Assets", "Burnt2", "InteractPrompt"})
	local Burnt3 = find(charredRoom, {"73", "Assets", "Burnt3", "InteractPrompt"})

	local FogPart = find(charredRoom, {"Tools_for_script", "FogPart"})

	local darkSequenceUnlocked = false
	local roomStartTriggered = false
	local isStrangeSoundPlaying = false

	local function onTriggered1()
		if isStrangeSoundPlaying then
			return
		end
		isStrangeSoundPlaying = true

		cap("It emits a strange sound...")
		local s = Instance.new("Sound")
		s.Parent = Workspace
		s.SoundId = "rbxassetid://313948389"
		s.Volume = 1
		s:Play()

		local finished = false
		local function cleanupSound()
			if finished then
				return
			end
			finished = true
			pcall(function()
				if s and s.Parent then
					s:Stop()
					s:Destroy()
				end
			end)
			isStrangeSoundPlaying = false
		end

		s.Ended:Connect(cleanupSound)
		s.Stopped:Connect(cleanupSound)

		task.delay(5, cleanupSound)
		task.wait(1)
	end

	local function onTriggered2()
		cap("Its burnt.")
	end

	local function onTriggered3()
		cap("Its a dusty painting.")
	end

	local function onTriggered4()
		cap("You search the uncharred box, you find nothing in value but a candle.")
		darkSequenceUnlocked = true
		task.wait(2)
		cap("You pick it up and it bursts in blue flame..")
		task.spawn(giveGuidingCandle)
		task.wait(2)
		cap("You don't feel safe with this candle.")
	end

	local function onTriggeredNote()
		cap("You read the note... It says...")
		task.wait(3)
		cap("If you are reading this I do not endorse leaving this room.")
		task.wait(3)
		cap("You're cursed and its the truth, heck if you do leave..")
		task.wait(3)
		cap("God help you if the lights turn a color.")
		task.wait(2)

		local s = Instance.new("Sound")
		s.Parent = Workspace
		s.SoundId = "rbxassetid://4288784832"
		s.Volume = 1
		s:Play()

		cap("... what was that?")

		darkSequenceUnlocked = true
	end

	local function onTriggeredRoomStart()
		game.Lighting.FogEnd = 75
		game.Lighting.FogStart = 10
		game.Lighting.OutdoorAmbient = Color3.fromRGB(54, 58, 76)

		cap("Why is it so dark?")

		task.wait(6)
		local currentRoom = Workspace.CurrentRooms:FindFirstChild(tostring(ReplicatedStorage.GameData.LatestRoom.Value)) or roomFolder
		triggerBreakLights(currentRoom)

		task.wait(0.5)
		cap("...")
	end

	local function onTriggeredText()
		cap("The smell of dust fills your nose.")
	end

	local function onTriggeredCollisionPrompt()
		task.wait(1)
		cap("Something doesn't feel right...")
		task.wait(3)
		cap("Its so dusty, like a fire broke out..")
		task.wait(3)
		cap("Maybe I should scavenge and see what I can find..")
	end

	local function connectPrompt(obj, handler)
		if not obj then
			return
		end
		if obj:IsA("ProximityPrompt") then
			obj.Triggered:Connect(handler)
			return
		end
		local p = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
		if p then
			p.Triggered:Connect(handler)
		end
	end

	connectPrompt(Charred_Painting_Small, onTriggered1)
	connectPrompt(Painting_VeryBig, onTriggered3)
	connectPrompt(Painting_Small, onTriggered3)
	connectPrompt(Note, onTriggeredNote)
	connectPrompt(WoodenCrate1, onTriggered4)
	connectPrompt(CandleCrate, onTriggered4)

	connectPrompt(Bookcase1, onTriggered2)
	connectPrompt(Burnt, onTriggered2)
	connectPrompt(Burnt2, onTriggered2)
	connectPrompt(Burnt3, onTriggered2)

	-- Triggers on any of the 4 Parts in Charred: waits 3s (ignoring new touches), shows text, then listens again
	local isWaitingForDustText = false
	for _, part in ipairs(charredParts) do
		if part and part:IsA("BasePart") then
			part.CanTouch = true
			part.Touched:Connect(function(hit)
				if isWaitingForDustText then
					return
				end
				local character = LocalPlayer.Character
				if character and hit and hit:IsDescendantOf(character) then
					isWaitingForDustText = true
					task.spawn(function()
						task.wait(3)
						onTriggeredText()
						isWaitingForDustText = false
					end)
				end
			end)
		end
	end

	-- Fires once after touching CollisionPrompt
	if collisionPrompt then
		local hasTriggeredCollisionPrompt = false
		local promptParts = collisionPrompt:IsA("BasePart") and { collisionPrompt } or collisionPrompt:GetDescendants()
		for _, part in ipairs(promptParts) do
			if part:IsA("BasePart") then
				part.CanTouch = true
				part.Touched:Connect(function(hit)
					if hasTriggeredCollisionPrompt then
						return
					end
					local character = LocalPlayer.Character
					if character and hit and hit:IsDescendantOf(character) then
						hasTriggeredCollisionPrompt = true
						task.spawn(onTriggeredCollisionPrompt)
					end
				end)
			end
		end
	end

	-- Fog, dialogue, light breaking, and "..." on touching RoomStart after reading the note or searching the box (once)
	if roomStart then
		local startParts = roomStart:IsA("BasePart") and { roomStart } or roomStart:GetDescendants()
		for _, part in ipairs(startParts) do
			if part:IsA("BasePart") then
				part.CanTouch = true
				part.Touched:Connect(function(hit)
					if not darkSequenceUnlocked or roomStartTriggered then
						return
					end
					local character = LocalPlayer.Character
					if character and hit and hit:IsDescendantOf(character) then
						roomStartTriggered = true
						task.spawn(onTriggeredRoomStart)
					end
				end)
			end
		end
	end

	if FogPart and FogPart:IsA("BasePart") then
		FogPart.CanCollide = false
	end
end

local function spawnRoomImmediately(roomFolder, roomSpawnCFrame, preloadedRoom, roomSpawnState)
	if roomSpawnState and roomSpawnState.roomSpawned then
		return
	end
	if roomSpawnState then
		roomSpawnState.roomSpawned = true
	end

	local newRoom = preloadedRoom or loadAssetModel(ROOM_URL, ROOM_FILE)
	if not newRoom then
		if roomSpawnState then
			roomSpawnState.roomSpawned = false
		end
		return
	end

	newRoom.Parent = Workspace
	if newRoom:IsA("Model") then
		newRoom:PivotTo(roomSpawnCFrame)
	elseif newRoom:IsA("BasePart") then
		newRoom.CFrame = roomSpawnCFrame
	end

	setupRoomInteractions(roomFolder, newRoom)
end

local function getDoorWidthAndPart(doorModel)
	local bestPart = nil
	local maxArea = -1
	local list = doorModel:IsA("BasePart") and { doorModel } or doorModel:GetDescendants()

	for _, obj in ipairs(list) do
		if obj:IsA("BasePart") then
			local area = obj.Size.X * obj.Size.Y
			if area > maxArea then
				maxArea = area
				bestPart = obj
			end
		end
	end

	return bestPart
end

local function animateDoorOpen(doorModel)
	local doorPart = getDoorWidthAndPart(doorModel)
	if not doorPart then
		return
	end

	local parts = {}
	if doorModel:IsA("BasePart") then
		table.insert(parts, doorModel)
	else
		for _, desc in ipairs(doorModel:GetDescendants()) do
			if desc:IsA("Weld") or desc:IsA("WeldConstraint") or desc:IsA("Motor6D") or desc:IsA("RigidConstraint") then
				pcall(function()
					desc:Destroy()
				end)
			elseif desc:IsA("BasePart") then
				table.insert(parts, desc)
			end
		end
	end

	for _, part in ipairs(parts) do
		part.Anchored = true
	end

	local startCf = doorModel:IsA("Model") and doorModel:GetPivot() or doorPart.CFrame
	local hingeCf = startCf * CFrame.new(doorPart.Size.X / 2, 0, 0)
	local offsetFromHinge = hingeCf:ToObjectSpace(startCf)

	local duration = 3.0
	local elapsed = 0
	local targetAngle = math.rad(-90)

	while elapsed < duration do
		local dt = RunService.RenderStepped:Wait()
		elapsed = math.min(elapsed + dt, duration)
		local t = elapsed / duration
		-- Slightly softer start with gentle deceleration at the end
		local outQuad = 1 - (1 - t) * (1 - t)
		local softStart = t ^ 1.35
		local eased = softStart * (1 - t) + outQuad * t
		local currentCf = hingeCf * CFrame.Angles(0, targetAngle * eased, 0) * offsetFromHinge

		if doorModel:IsA("Model") then
			doorModel:PivotTo(currentCf)
		else
			doorModel.CFrame = currentCf
		end
	end

	for _, part in ipairs(parts) do
		part.CanCollide = false
	end
end

local function evaluateCurrentRoom(roomFolder)
	if not roomFolder or checkedRooms[roomFolder] then
		return
	end
	checkedRooms[roomFolder] = true

	-- Give the newly entered room a brief moment to finish loading children
	task.wait(0.25)
	if not roomFolder.Parent then
		return
	end

	-- No chance to spawn in this current room if LeverForGate or VentGrate is present here
	if hasBlockingRoomObjects(roomFolder) then
		return
	end

	local fakeDoors = collectFakeDoors(roomFolder)
	if #fakeDoors == 0 then
		return
	end

	-- 30% chance to spawn the custom door and room when FakeDoor_Hotel exists
	if math.random() > SPAWN_CHANCE then
		return
	end

	-- Pick only one random FakeDoor_Hotel and leave all other fake doors untouched
	local chosenFakeDoor = fakeDoors[math.random(1, #fakeDoors)]
	local targetCFrame = getPivotCFrame(chosenFakeDoor)
	if chosenFakeDoor and chosenFakeDoor.Parent then
		chosenFakeDoor:Destroy()
	end

	-- Offset the door by DOOR_OFFSET (0.5) and the room separately by ROOM_OFFSET (1)
	local shiftedDoorBaseCFrame = targetCFrame - (targetCFrame.LookVector * DOOR_OFFSET)
	local shiftedRoomBaseCFrame = targetCFrame - (targetCFrame.LookVector * ROOM_OFFSET)
	local doorSpawnCFrame = shiftedDoorBaseCFrame * CFrame.Angles(0, math.rad(180), 0)
	local roomSpawnCFrame = shiftedRoomBaseCFrame * CFrame.Angles(0, math.rad(180), 0)

	-- Load the door separately and place it at the offset position
	local doorModel = loadAssetModel(DOOR_URL, DOOR_FILE)
	if not doorModel then
		return
	end

	-- Track room spawning strictly per room so at most 1 custom room spawns in this room
	local roomSpawnState = { roomSpawned = false }
	doorModel.Parent = roomFolder
	if doorModel:IsA("Model") then
		doorModel:PivotTo(doorSpawnCFrame)
	elseif doorModel:IsA("BasePart") then
		doorModel.CFrame = doorSpawnCFrame
	end

	-- Preload the room in the background so it spawns immediately when the door opens
	local preloadedRoom = nil
	task.spawn(function()
		preloadedRoom = loadAssetModel(ROOM_URL, ROOM_FILE)
	end)

	local doorPart = getDoorWidthAndPart(doorModel)
	if not doorPart then
		return
	end

	local prompt = doorModel:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = "Storage Door"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.Parent = doorPart
	end

	local isDoorOpen = false

	prompt.Triggered:Connect(function(player)
		if player ~= LocalPlayer or isDoorOpen or roomSpawnState.roomSpawned then
			return
		end
		isDoorOpen = true
		prompt.Enabled = false

		-- Spawn at most one custom room for this room when the door opens
		spawnRoomImmediately(roomFolder, roomSpawnCFrame, preloadedRoom, roomSpawnState)

		local s = Instance.new("Sound")
		s.Parent = Workspace
		s.SoundId = "rbxassetid://320946744"
		s.Volume = 0.8
		s:Play()

		animateDoorOpen(doorModel)
	end)
end

local function watchCurrentRoom()
	local currentRoomsFolder = Workspace:WaitForChild("CurrentRooms")
	local gameData = ReplicatedStorage:WaitForChild("GameData")
	local latestRoom = gameData:WaitForChild("LatestRoom")

	local function checkLatestRoom()
		local currentRoom = currentRoomsFolder:FindFirstChild(tostring(latestRoom.Value))
		if currentRoom then
			task.spawn(evaluateCurrentRoom, currentRoom)
		end
	end

	if latestRoom:IsA("ValueBase") then
		checkLatestRoom()
		latestRoom:GetPropertyChangedSignal("Value"):Connect(checkLatestRoom)
	end
end

watchCurrentRoom()
