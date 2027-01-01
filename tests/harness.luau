local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Enum = roblox.Enum
local Vector2, Vector3 = roblox.Vector2, roblox.Vector3

local harness = { Errors = {} }

local function newSignal()
	local signal = { Handlers = {} }
	function signal:Connect(callback)
		assert(type(callback) == "function", "Connect needs a function")
		local connection = { Connected = true }
		function connection:Disconnect()
			self.Connected = false
			signal.Handlers[self] = nil
		end
		signal.Handlers[connection] = callback
		return connection
	end
	function signal:Fire(...)
		for connection, callback in table.clone(signal.Handlers) do
			if connection.Connected then
				callback(...)
			end
		end
	end
	return signal
end
harness.newSignal = newSignal

local store = {}

local ids = 0
local function signalOf(instance, name)
	local id = instance:GetAttribute("_id")
	if not id then
		ids += 1
		id = ids
		instance:SetAttribute("_id", id)
	end
	store[id] = store[id] or {}
	store[id][name] = store[id][name] or newSignal()
	return store[id][name]
end
harness.signalOf = signalOf

for class, names in {
	GuiObject = { "InputBegan", "InputEnded", "InputChanged", "MouseEnter", "MouseLeave", "MouseMoved" },
	GuiButton = { "Activated" },
	TextBox = { "Focused", "FocusLost" },
	Instance = { "Destroying" },
} do
	for _, name in names do
		roblox.implementProperty(class, name, function(instance)
			return signalOf(instance, name)
		end)
	end
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, name)
	return signalOf(instance, "Changed_" .. name)
end)

harness.Viewport = Vector2.new(1920, 1080)

local function scaleOf(instance)
	local child = instance:FindFirstChildOfClass("UIScale")
	return child and child.Scale or 1
end

local known = nil

local function absolute(instance)
	local parent = instance.Parent
	if parent == nil or not parent:IsA("GuiObject") then
		if instance:IsA("GuiObject") then
			local s = scaleOf(instance)
			local size = Vector2.new(harness.Viewport.X * instance.Size.X.Scale + instance.Size.X.Offset * s, harness.Viewport.Y * instance.Size.Y.Scale + instance.Size.Y.Offset * s)
			local position = Vector2.new(harness.Viewport.X * instance.Position.X.Scale + instance.Position.X.Offset, harness.Viewport.Y * instance.Position.Y.Scale + instance.Position.Y.Offset)
			return position - Vector2.new(size.X * instance.AnchorPoint.X, size.Y * instance.AnchorPoint.Y), size, s
		end
		return Vector2.new(), harness.Viewport, 1
	end
	local parentPosition, parentSize, parentScale
	if known then
		parentPosition, parentSize, parentScale = known[1], known[2], known[3]
	else
		parentPosition, parentSize, parentScale = absolute(parent)
	end
	local own = scaleOf(instance)
	local s = parentScale * own
	local size = Vector2.new(parentSize.X * instance.Size.X.Scale * own + instance.Size.X.Offset * s, parentSize.Y * instance.Size.Y.Scale * own + instance.Size.Y.Offset * s)
	local position = parentPosition
		+ Vector2.new(parentSize.X * instance.Position.X.Scale + instance.Position.X.Offset * parentScale, parentSize.Y * instance.Position.Y.Scale + instance.Position.Y.Offset * parentScale)
		- Vector2.new(size.X * instance.AnchorPoint.X, size.Y * instance.AnchorPoint.Y)
	return position, size, s
end
harness.absolute = absolute

roblox.implementProperty("GuiObject", "TestPosition", function(instance)
	return (absolute(instance))
end)
roblox.implementProperty("GuiObject", "TestSize", function(instance)
	local _, size = absolute(instance)
	return size
end)

function harness.load(viewport, preferred, files)
	harness.Viewport = viewport
	store = {}
	local playerGui = roblox.Instance.new("Folder")
	playerGui.Name = "PlayerGui"
	local camera = { ViewportSize = viewport, Signals = {} }
	function camera:GetPropertyChangedSignal(name)
		self.Signals[name] = self.Signals[name] or newSignal()
		return self.Signals[name]
	end
	local input = { PreferredInput = Enum.PreferredInput and Enum.PreferredInput[preferred] or preferred, InputBegan = newSignal(), InputEnded = newSignal(), InputChanged = newSignal(), Signals = {} }
	function input:GetFocusedTextBox()
		return nil
	end
	input.GetPropertyChangedSignal = camera.GetPropertyChangedSignal
	local localPlayer = { Name = "PlayerOne" }
	function localPlayer:WaitForChild()
		return playerGui
	end
	local players = { LocalPlayer = localPlayer, PlayerAdded = newSignal(), PlayerRemoving = newSignal() }
	function players:GetPlayers()
		return { localPlayer, { Name = "Builderman" } }
	end
	local workspace = { CurrentCamera = camera, Signals = {}, GetPropertyChangedSignal = camera.GetPropertyChangedSignal }
	local tween = {}
	harness.Playing = {}
	harness.Hold = false
	local function ease(style, t)
		if style == Enum.EasingStyle.Back then
			local u = t - 1
			return 1 + 2.70158 * u ^ 3 + 1.70158 * u ^ 2
		elseif style == Enum.EasingStyle.Quad then
			return 1 - (1 - t) ^ 2
		end
		return 1 - (1 - t) ^ 5
	end
	function tween:Create(instance, info, goal)
		local item = { Completed = newSignal(), Time = 0, Length = info[1] }
		local from = {}
		local function set(alpha)
			for key, value in goal do
				if alpha >= 1 then
					instance[key] = value
				elseif type(value) == "number" then
					instance[key] = from[key] + (value - from[key]) * alpha
				else
					instance[key] = from[key]:Lerp(value, alpha)
				end
			end
		end
		function item:Step(delta)
			self.Time = math.min(self.Time + delta, self.Length)
			local finished = self.Time >= self.Length
			set(finished and 1 or ease(info[2], self.Time / self.Length))
			if finished then
				harness.Playing[self] = nil
				self.Completed:Fire()
			end
		end
		function item:Play()
			for key in goal do
				from[key] = instance[key]
			end
			harness.Playing[self] = true
			if not harness.Hold then
				self:Step(self.Length)
			end
		end
		function item:Cancel()
			if harness.Playing[self] then
				harness.Playing[self] = nil
				self.Completed:Fire()
			end
		end
		return item
	end
	function harness.step(delta)
		for item in table.clone(harness.Playing) do
			if harness.Playing[item] then
				item:Step(delta)
			end
		end
	end
	local http = {}
	function http:JSONEncode(value)
		return serde.encode("json", value)
	end
	function http:JSONDecode(value)
		return serde.decode("json", value)
	end
	local services = { Players = players, UserInputService = input, GuiService = { TopbarInset = { Height = 58 } }, HttpService = http, TweenService = tween, Workspace = workspace }
	local game = {}
	function game:GetService(name)
		return assert(services[name], "missing service " .. name)
	end
	local source = fs.readFile("SutzUI.lua"):gsub("%.AbsolutePosition", ".TestPosition"):gsub("%.AbsoluteSize", ".TestSize")
	function game:HttpGet(url)
		local path = string.match(url, "/main/(.+)$")
		return path == "SutzUI.lua" and source or fs.readFile(path)
	end

	local environment = {
		game = game, Enum = Enum, Instance = roblox.Instance, typeof = typeof, task = task,
		TweenInfo = { new = function(...) return { ... } end },
		warn = function(...) table.insert(harness.Errors, "warn: " .. tostring((...))) end,
		print = function() end,
		shared = {},
	}
	for _, name in { "Color3", "ColorSequence", "ColorSequenceKeypoint", "Font", "NumberSequence", "UDim", "UDim2", "Vector2", "Vector3" } do
		environment[name] = roblox[name]
	end
	environment.loadstring = function(text)
		return luau.load(text, { debugName = "SutzUI", environment = environment, injectGlobals = true })
	end
	local library
	local original = environment.loadstring
	environment.loadstring = function(text)
		local chunk = original(text)
		return function()
			local result = chunk()
			library = library or result
			return result
		end
	end
	if files then
		local folders = {}
		environment.writefile = function(path, text)
			assert(folders[string.match(path, "^(.+)/[^/]+$")], "folder missing: " .. path)
			files[path] = text
		end
		environment.readfile = function(path)
			return assert(files[path], "no such file")
		end
		environment.isfile = function(path)
			return files[path] ~= nil
		end
		environment.delfile = function(path)
			files[path] = nil
		end
		environment.isfolder = function(path)
			if folders[path] then
				return true
			end
			for file in files do
				if string.sub(file, 1, #path + 1) == path .. "/" then
					folders[path] = true
					return true
				end
			end
			return false
		end
		environment.makefolder = function(path)
			folders[path] = true
		end
		environment.listfiles = function(path)
			local found = {}
			for file in files do
				if string.sub(file, 1, #path + 1) == path .. "/" then
					table.insert(found, (string.gsub(file, "/", "\\")))
				end
			end
			return found
		end
	end
	original(fs.readFile("Example.lua"))()
	task.wait(0.05)
	local function rerun()
		library = nil
		original(fs.readFile("Example.lua"))()
		task.wait(0.05)
		return library
	end
	return { Rerun = rerun, LoadLibrary = function() return original(source)() end, Library = library, Camera = camera, Input = input, Gui = playerGui, Players = players, Environment = environment }
end

function harness.dump(session, file)
	local out = {}
	local function color(value)
		return { math.floor(value.R * 255 + 0.5), math.floor(value.G * 255 + 0.5), math.floor(value.B * 255 + 0.5) }
	end
	local function visit(instance, clip, above)
		local here = above
		if instance:IsA("GuiObject") then
			if not instance.Visible then
				return
			end
			known = above
			local position, size, s = absolute(instance)
			known = nil
			here = { position, size, s }
			local node = { class = instance.ClassName, x = position.X, y = position.Y, w = size.X, h = size.Y, clip = clip, scale = s, rot = instance.Rotation, alpha = 1 - instance.BackgroundTransparency, color = color(instance.BackgroundColor3) }
			local corner = instance:FindFirstChildOfClass("UICorner")
			node.radius = corner and corner.CornerRadius.Offset * s or 0
			local shade = instance:FindFirstChildOfClass("UIGradient")
			if shade then
				node.grad = {}
				for _, point in shade.Color.Keypoints do
					table.insert(node.grad, { point.Time, color(point.Value) })
				end
				node.fade = { shade.Transparency.Keypoints[1].Value, shade.Transparency.Keypoints[#shade.Transparency.Keypoints].Value }
				node.gradRot = shade.Rotation
			end
			if instance:IsA("TextLabel") or instance:IsA("TextBox") then
				node.text = instance.Text
				node.textColor = color(instance.TextColor3)
				if node.text == "" and instance:IsA("TextBox") then
					node.text = instance.PlaceholderText
					node.textColor = color(instance.PlaceholderColor3)
				end
				node.textSize = instance.TextSize * s
				node.alignX = instance.TextXAlignment.Name
				node.alignY = instance.TextYAlignment.Name
				node.line = instance.LineHeight
				node.trunc = instance.TextTruncate.Name ~= "None"
			end
			table.insert(out, node)
			if instance.ClassName == "ScrollingFrame" or instance.ClipsDescendants then
				local own = { position.X, position.Y, position.X + size.X, position.Y + size.Y }
				clip = clip and { math.max(clip[1], own[1]), math.max(clip[2], own[2]), math.min(clip[3], own[3]), math.min(clip[4], own[4]) } or own
			end
		end
		local children = instance:GetChildren()
		local order = {}
		for index, child in children do
			if child:IsA("GuiObject") then
				table.insert(order, { child, child.ZIndex, index })
			elseif child:IsA("ScreenGui") then
				table.insert(order, { child, 0, index })
			end
		end
		table.sort(order, function(a, b)
			if a[2] ~= b[2] then
				return a[2] < b[2]
			end
			return a[3] < b[3]
		end)
		for _, entry in order do
			visit(entry[1], clip, here)
		end
	end
	visit(session.Gui, nil)
	fs.writeFile(file, serde.encode("json", { width = harness.Viewport.X, height = harness.Viewport.Y, nodes = out }))
	return #out
end

return harness
