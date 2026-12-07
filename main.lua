local TS = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Teams = game:GetService("Teams")

local LP = Players.LocalPlayer
local SAFE_GUN_POS = Vector3.new(817.49, 92.39, 2229.61)

local FontReg = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Regular)
local FontMed = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local FontBold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)

local T = {
	Bg = Color3.fromRGB(10, 10, 12),
	Side = Color3.fromRGB(14, 14, 16),
	Card = Color3.fromRGB(19, 19, 22),
	CardAct = Color3.fromRGB(32, 32, 37),
	Stroke = Color3.fromRGB(34, 34, 39),
	Hover = Color3.fromRGB(78, 78, 88),
	Accent = Color3.fromRGB(235, 235, 242),
	AccDark = Color3.fromRGB(12, 12, 14),
	Text = Color3.fromRGB(240, 240, 245),
	White = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(135, 135, 144),
}

local CHEVRON_ASSET = "rbxassetid://10709790948"
local ARROW_UP_ICON = "rbxassetid://10709790948"
local ARROW_DOWN_ICON = "rbxassetid://10709790948"
local CLICK_ICON = "rbxassetid://10734898355"
local LAYERS_ICON = "rbxassetid://10723424505"
local GRID_4_ICON = "rbxassetid://10723407389"
local BLATANT_ICON = "rbxassetid://10734949856"
local MAP_ICON = "rbxassetid://10734886202"
local VEHICLE_CAR_ICON = "rbxassetid://10709789810"

local USER_ONE_ICON = "rbxassetid://10747373176"
local REJOIN_ICON = "rbxassetid://7734051052"
local SERVERHOP_ICON = CHEVRON_ASSET
local SERVERHOP_ROTATION = -90
local BIGSERVER_USERS_ICON = "rbxassetid://10747373426"

local function newObj(cls, props)
	local ok, o = pcall(function()
		return Instance.new(cls)
	end)
	if not ok or not o then
		return nil
	end
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			pcall(function()
				o[k] = v
			end)
		end
	end
	if props and props.Parent then
		pcall(function()
			o.Parent = props.Parent
		end)
	end
	return o
end

local function corner(p, r)
	if not p then return end
	newObj("UICorner", { CornerRadius = UDim.new(0, r or 7), Parent = p })
end

local function stroke(p, c, t)
	if not p then return nil end
	return newObj("UIStroke", {
		Color = c or T.Stroke,
		Thickness = t or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = p,
	})
end

local function pad(p, l, r, tPad, bPad)
	if not p then return end
	newObj("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0),
		PaddingRight = UDim.new(0, r or 0),
		PaddingTop = UDim.new(0, tPad or 0),
		PaddingBottom = UDim.new(0, bPad or 0),
		Parent = p,
	})
end

local function tw(o, p, d, style, dir)
	if not o or not o.Parent then return end
	pcall(function()
		TS:Create(
			o,
			TweenInfo.new(d or 0.18, style or Enum.EasingStyle.Quart, dir or Enum.EasingDirection.Out),
			p
		):Play()
	end)
end

local function getRoot()
	local h = nil
	pcall(function()
		if typeof(gethui) == "function" then
			h = gethui()
		end
	end)
	if typeof(h) == "Instance" then
		return h
	end
	local ok, cg = pcall(function()
		local g = game:GetService("CoreGui")
		local f = Instance.new("Folder")
		f.Parent = g
		f:Destroy()
		return g
	end)
	if ok and cg then
		return cg
	end
	return LP:WaitForChild("PlayerGui")
end

local function drag(frame, handle, onTap)
	if not frame or not handle then return end
	local hold, moved, inpActive, p0, f0 = false, false, nil, nil, nil
	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			hold, moved, inpActive, p0, f0 = true, false, i, i.Position, frame.Position
		end
	end)
	handle.InputEnded:Connect(function(i)
		if i == inpActive then
			local wasMoved = moved
			hold, inpActive = false, nil
			if not wasMoved and type(onTap) == "function" then
				onTap()
			end
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if hold and i == inpActive then
			local d = i.Position - p0
			if d.Magnitude > 4 then
				moved = true
			end
			frame.Position = UDim2.new(f0.X.Scale, f0.X.Offset + d.X, f0.Y.Scale, f0.Y.Offset + d.Y)
		end
	end)
end

-- =====================================================================
-- ระบบย้ายเซิร์ฟเวอร์ (Smallserver / Rejoin / Serverhop / Bigserver)
-- =====================================================================
local hoppingBusy = false

local function fetchPublicServers(sortOrder)
	local placeId = game.PlaceId
	local cursor = ""
	local collected = {}

	for _ = 1, 5 do
		local url = string.format(
			"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100%s",
			placeId,
			sortOrder or "Asc",
			cursor ~= "" and ("&cursor=" .. cursor) or ""
		)

		local rawBody = nil
		pcall(function()
			if typeof(game.HttpGet) == "function" then
				rawBody = game:HttpGet(url)
			end
		end)

		if not rawBody then
			break
		end

		local okDecode, decoded = pcall(function()
			return HttpService:JSONDecode(rawBody)
		end)

		if not okDecode or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
			break
		end

		for _, srv in ipairs(decoded.data) do
			if type(srv) == "table" and srv.id and srv.id ~= game.JobId then
				local playing = tonumber(srv.playing) or 0
				local maxPlayers = tonumber(srv.maxPlayers) or 0
				if maxPlayers > 0 and playing < maxPlayers then
					table.insert(collected, {
						id = tostring(srv.id),
						playing = playing,
						maxPlayers = maxPlayers,
					})
				end
			end
		end

		if decoded.nextPageCursor and decoded.nextPageCursor ~= "" then
			cursor = tostring(decoded.nextPageCursor)
		else
			break
		end
	end

	return collected
end

local function teleportToServerId(targetJobId)
	if not targetJobId or targetJobId == "" then return false end
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, targetJobId, LP)
	end)
	return ok
end

local function doRejoin()
	if hoppingBusy then return end
	hoppingBusy = true
	task.spawn(function()
		pcall(function()
			if #Players:GetPlayers() <= 1 then
				TeleportService:Teleport(game.PlaceId, LP)
			else
				TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
			end
		end)
		task.wait(2.5)
		hoppingBusy = false
	end)
end

local function doSmallServer()
	if hoppingBusy then return end
	hoppingBusy = true
	task.spawn(function()
		local servers = fetchPublicServers("Asc")
		table.sort(servers, function(a, b)
			return a.playing < b.playing
		end)
		if #servers > 0 then
			teleportToServerId(servers[1].id)
		else
			pcall(function()
				TeleportService:Teleport(game.PlaceId, LP)
			end)
		end
		task.wait(2.5)
		hoppingBusy = false
	end)
end

local function doServerHop()
	if hoppingBusy then return end
	hoppingBusy = true
	task.spawn(function()
		local servers = fetchPublicServers("Asc")
		if #servers > 0 then
			local picked = servers[math.random(1, #servers)]
			teleportToServerId(picked.id)
		else
			pcall(function()
				TeleportService:Teleport(game.PlaceId, LP)
			end)
		end
		task.wait(2.5)
		hoppingBusy = false
	end)
end

local function doBigServer()
	if hoppingBusy then return end
	hoppingBusy = true
	task.spawn(function()
		local servers = fetchPublicServers("Desc")
		table.sort(servers, function(a, b)
			return a.playing > b.playing
		end)
		if #servers > 0 then
			teleportToServerId(servers[1].id)
		else
			pcall(function()
				TeleportService:Teleport(game.PlaceId, LP)
			end)
		end
		task.wait(2.5)
		hoppingBusy = false
	end)
end

-- =====================================================================
-- ระบบเก็บปืน (ตัวละครนอนราบกันหัวแตะพื้น + วาปปลอดภัย + ยิง Remote 0.01s)
-- =====================================================================
local function hasGunInInventory(gunChoice)
	local bp = LP:FindFirstChildOfClass("Backpack")
	local ch = LP.Character
	local targets = (gunChoice == "Remington 780")
		and { "rem 780", "remington 780", "remington 870", "r870" }
		or { "mp5" }

	local function checkContainer(container)
		if not container then return false end
		for _, item in ipairs(container:GetChildren()) do
			local nm = string.lower(item.Name)
			for _, tName in ipairs(targets) do
				if nm == tName or string.find(nm, tName, 1, true) then
					return true
				end
			end
		end
		return false
	end

	return checkContainer(bp) or checkContainer(ch)
end

local function createFootPlatform(pos)
	local ok, part = pcall(function()
		local p = Instance.new("Part")
		p.Name = "SafeGunPlatform"
		p.Size = Vector3.new(8, 1, 8)
		p.Position = pos - Vector3.new(0, 3.5, 0)
		p.Anchored = true
		p.CanCollide = true
		p.Transparency = 1
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = workspace
		return p
	end)
	return ok and part or nil
end

local function setPronePose(hrp, hum, isProne, basePos)
	pcall(function()
		if hum and hum.Parent then
			hum.PlatformStand = isProne
		end
		if hrp and hrp.Parent then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			if isProne and basePos then
				local layPos = basePos + Vector3.new(0, 1.35, 0)
				hrp.CFrame = CFrame.new(layPos) * CFrame.Angles(math.rad(90), 0, 0)
			end
		end
	end)
end

local function invokeShotgunOnce()
	pcall(function()
		local args = {
			workspace:WaitForChild("Prison_ITEMS"):WaitForChild("giver"):WaitForChild("Remington 870"):WaitForChild("Meshes/r870_2"),
		}
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("InteractWithItem"):InvokeServer(unpack(args))
	end)
end

local function invokeMp5Once()
	pcall(function()
		local args = {
			workspace:WaitForChild("Prison_ITEMS"):WaitForChild("giver"):WaitForChild("MP5"):WaitForChild("Meshes/MP5 (2)"),
		}
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("InteractWithItem"):InvokeServer(unpack(args))
	end)
end

local grabRunning = false

local function grabSelectedGuns(selectedGuns)
	if grabRunning or type(selectedGuns) ~= "table" or #selectedGuns == 0 then
		return
	end
	local ch = LP.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (ch and hrp and hum) or hum.Health <= 0 then
		return
	end

	grabRunning = true
	local returnCF = hrp.CFrame
	local platform = createFootPlatform(SAFE_GUN_POS)

	setPronePose(hrp, hum, true, SAFE_GUN_POS)

	for _, gunChoice in ipairs(selectedGuns) do
		if gunChoice == "Remington 780" then
			local deadline = os.clock() + 3.0
			while os.clock() < deadline do
				if hasGunInInventory("Remington 780") then
					break
				end
				setPronePose(hrp, hum, true, SAFE_GUN_POS)
				invokeShotgunOnce()
				task.wait(0.01)
			end
		elseif gunChoice == "MP5" then
			local deadline = os.clock() + 3.0
			while os.clock() < deadline do
				if hasGunInInventory("MP5") then
					break
				end
				setPronePose(hrp, hum, true, SAFE_GUN_POS)
				invokeMp5Once()
				task.wait(0.01)
			end
		end
	end

	task.wait(0.01)
	setPronePose(hrp, hum, false, nil)
	pcall(function()
		if ch.Parent and hrp.Parent then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			hrp.CFrame = returnCF
		end
	end)

	if platform and platform.Parent then
		pcall(function()
			platform:Destroy()
		end)
	end

	grabRunning = false
end

-- =====================================================================
-- ระบบวาป Places
-- =====================================================================
local TELEPORT_LOCATIONS = {
	{ Name = "Yard", Group = "Prison", Position = Vector3.new(780, 98, 2470), Icon = MAP_ICON },
	{ Name = "Prison Interior", Group = "Prison", Position = Vector3.new(913, 100, 2388), Icon = MAP_ICON },
	{ Name = "Armory", Group = "Prison", Position = Vector3.new(831, 100, 2233), Icon = MAP_ICON },
	{ Name = "Cafeteria", Group = "Prison", Position = Vector3.new(905, 100, 2316), Icon = MAP_ICON },
	{ Name = "Criminal Base", Group = "Criminal", Position = Vector3.new(-931, 94, 2063), Icon = MAP_ICON },
	{ Name = "Mansion", Group = "Outside", Position = Vector3.new(-317.908, 64.572, 1841.095), Icon = MAP_ICON },
	{ Name = "Hideout", Group = "Outside", Position = Vector3.new(-304.232, 10.840, 884.459), Icon = MAP_ICON },
	{ Name = "Neutral Spawn", Group = "Prison", Position = Vector3.new(886.599, 39.590, 2353.903), Icon = MAP_ICON },
}

local function teleportToPosition(pos)
	if typeof(pos) ~= "Vector3" then return false end
	local char = LP.Character
	local rootPart = char and char:FindFirstChild("HumanoidRootPart")
	if not rootPart then return false end
	return pcall(function()
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.AssemblyAngularVelocity = Vector3.zero
		rootPart.CFrame = CFrame.new(pos)
	end)
end

local placeDistLabels = {}

-- =====================================================================
-- ระบบ FOV Changer + Fullbright + C4 Esp + Anti Void
-- =====================================================================
local fovCfg = {
	Enabled = false,
	Value = 70,
}

local function enforceSavedFov()
	if not fovCfg.Enabled then return end
	local curCam = workspace.CurrentCamera
	if curCam and math.abs(curCam.FieldOfView - fovCfg.Value) > 0.05 then
		pcall(function()
			curCam.FieldOfView = fovCfg.Value
		end)
	end
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	task.defer(enforceSavedFov)
end)

local Fullbright = {
	Enabled = false,
}
local fbSavedState = nil
local fbConnection = nil

local function applyFullbright()
	pcall(function()
		Lighting.Ambient = Color3.fromRGB(255, 255, 255)
		Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
		Lighting.Brightness = 2
		Lighting.FogEnd = 1e6
	end)
end

function Fullbright.SetEnabled(enabled)
	if enabled then
		if not fbSavedState then
			fbSavedState = {
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
				Brightness = Lighting.Brightness,
				FogEnd = Lighting.FogEnd,
			}
		end
		Fullbright.Enabled = true
		applyFullbright()
		if not fbConnection then
			fbConnection = Lighting.LightingChanged:Connect(function()
				if Fullbright.Enabled then
					applyFullbright()
				end
			end)
		end
	else
		Fullbright.Enabled = false
		if fbConnection then
			fbConnection:Disconnect()
			fbConnection = nil
		end
		if fbSavedState then
			pcall(function()
				Lighting.Ambient = fbSavedState.Ambient
				Lighting.OutdoorAmbient = fbSavedState.OutdoorAmbient
				Lighting.Brightness = fbSavedState.Brightness
				Lighting.FogEnd = fbSavedState.FogEnd
			end)
			fbSavedState = nil
		end
	end
end

local C4Esp = {
	Enabled = false,
}
local c4Highlights = {}
local c4Conns = {}
local C4_WHITE = Color3.fromRGB(255, 255, 255)

local function isC4Instance(inst)
	if not inst or not inst:IsA("Instance") then
		return false
	end
	if not (inst:IsA("BasePart") or inst:IsA("Model")) then
		return false
	end
	if inst:IsDescendantOf(Players) then
		return false
	end
	if CollectionService:HasTag(inst, "C4") then
		return true
	end
	local lowerName = string.lower(inst.Name)
	if lowerName == "c4" or lowerName == "c4explosive" or lowerName == "c4_bomb" or lowerName == "plantedc4" then
		return true
	end
	return false
end

local function removeC4Highlight(target)
	local pack = c4Highlights[target]
	if not pack then return end
	if pack.hl and pack.hl.Parent then
		pcall(function() pack.hl:Destroy() end)
	end
	if pack.bb and pack.bb.Parent then
		pcall(function() pack.bb:Destroy() end)
	end
	if pack.ancConn then
		pcall(function() pack.ancConn:Disconnect() end)
	end
	c4Highlights[target] = nil
end

local function addC4Highlight(c4)
	if not C4Esp.Enabled or not c4 or not c4.Parent or c4Highlights[c4] then
		return
	end
	if not isC4Instance(c4) then
		return
	end

	local adorneePart = c4:IsA("BasePart") and c4 or (c4:IsA("Model") and (c4.PrimaryPart or c4:FindFirstChildWhichIsA("BasePart")))
	if not adorneePart then
		return
	end

	local hl = Instance.new("Highlight")
	hl.Name = "ParallaxC4ESP"
	hl.Adornee = c4
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = C4_WHITE
	hl.OutlineColor = C4_WHITE
	hl.FillTransparency = 0.45
	hl.OutlineTransparency = 0
	hl.Parent = c4

	local bb = Instance.new("BillboardGui")
	bb.Name = "ParallaxC4Label"
	bb.Adornee = adorneePart
	bb.Size = UDim2.fromOffset(70, 20)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 1.4, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 100000
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Parent = adorneePart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "C4"
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextColor3 = C4_WHITE
	lbl.TextStrokeTransparency = 0.05
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.Parent = bb

	local ancConn = c4.AncestryChanged:Connect(function(_, parent)
		if not parent then
			removeC4Highlight(c4)
		end
	end)

	c4Highlights[c4] = {
		hl = hl,
		bb = bb,
		ancConn = ancConn,
	}
end

function C4Esp.SetEnabled(enabled)
	C4Esp.Enabled = (enabled == true)
	for _, c in ipairs(c4Conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(c4Conns)

	if C4Esp.Enabled then
		table.insert(c4Conns, CollectionService:GetInstanceAddedSignal("C4"):Connect(function(inst)
			task.defer(addC4Highlight, inst)
		end))
		table.insert(c4Conns, CollectionService:GetInstanceRemovedSignal("C4"):Connect(function(inst)
			removeC4Highlight(inst)
		end))
		table.insert(c4Conns, workspace.DescendantAdded:Connect(function(inst)
			if C4Esp.Enabled and isC4Instance(inst) then
				task.defer(addC4Highlight, inst)
			end
		end))

		for _, tagged in ipairs(CollectionService:GetTagged("C4")) do
			task.spawn(addC4Highlight, tagged)
		end
		for _, desc in ipairs(workspace:GetDescendants()) do
			if isC4Instance(desc) then
				task.spawn(addC4Highlight, desc)
			end
		end
	else
		local keys = {}
		for k in pairs(c4Highlights) do
			table.insert(keys, k)
		end
		for _, k in ipairs(keys) do
			removeC4Highlight(k)
		end
	end
end

-- =====================================================================
-- Camera noclip (Method cameraphase.lua + Fallback X-ray ไม่โปร่งใส)
-- =====================================================================
local CameraNoclip = (function()
	local Enabled = false
	local oldPopperUpval = nil
	local popperHookActive = false
	local hiddenParts = {}
	local descAddedConn = nil

	local function tryEnablePopperHook()
		if type(debug) ~= "table" or type(debug.getupvalue) ~= "function" or type(debug.setconstant) ~= "function" then
			return false
		end
		local ok = pcall(function()
			local playerScripts = LP:WaitForChild("PlayerScripts", 3)
			local popperMod = playerScripts
				and playerScripts:FindFirstChild("PlayerModule")
				and playerScripts.PlayerModule:FindFirstChild("CameraModule")
				and playerScripts.PlayerModule.CameraModule:FindFirstChild("ZoomController")
				and playerScripts.PlayerModule.CameraModule.ZoomController:FindFirstChild("Popper")
			if popperMod then
				local popper = require(popperMod)
				local up1 = debug.getupvalue(popper, 3)
				local up2 = up1 and debug.getupvalue(up1, 7)
				if up2 then
					oldPopperUpval = up2
					debug.setconstant(oldPopperUpval, 16, 0)
					popperHookActive = true
				end
			end
		end)
		return ok and popperHookActive
	end

	local function tryDisablePopperHook()
		if popperHookActive and oldPopperUpval and type(debug) == "table" and type(debug.setconstant) == "function" then
			pcall(function()
				debug.setconstant(oldPopperUpval, 16, 0.25)
			end)
		end
		oldPopperUpval = nil
		popperHookActive = false
	end

	local function isOccludingWallCandidate(part)
		if not part or not part:IsA("BasePart") then return false end
		if part:IsA("Terrain") then return false end
		if not part.Anchored or not part.Can
