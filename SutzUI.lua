local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local CHAR_WIDTH = 0.5
local ELEMENT_GAP = 5
local GROUP_GAP = 6
local GROUP_HEADER = 24
local GROUP_FOOTER = 7
local ACCENT_SPAN = 440
local WINDOW_WIDTH = 550
local WINDOW_HEIGHT = 600
local SINGLE_COLUMN_WIDTH = 430
local STATUS_WIDTH = 279
local SIDE_BY_SIDE_WIDTH = 800
local KEYBIND_ROW = 18
local KEYBIND_CHROME = 46
local KEYBIND_NAME_WIDTH = 140

local hasMotionSetting, motionSetting = pcall(function()
	return GuiService.ReducedMotionEnabled
end)
local reducedMotion = hasMotionSetting and motionSetting == true

local Library = {
	Version = "0.4.1",
	Toggles = {},
	Options = {},
	Windows = {},
	StatusPanels = {},
	Scale = 1,
	UserScale = 1,
	ToggleKey = Enum.KeyCode.RightShift,
	Visible = true,
	Animations = not reducedMotion,
	Unloaded = false,
	Theme = {
		Text = Color3.fromHex("ffffff"),
		SoftText = Color3.fromHex("c9c6d2"),
		DimText = Color3.fromHex("9b97a6"),
		Main = Color3.fromHex("1c1b21"),
		Background = Color3.fromHex("131217"),
		Outline = Color3.fromHex("35323e"),
		FieldTop = Color3.fromHex("22212a"),
		FieldBottom = Color3.fromHex("18171d"),
		Risk = Color3.fromHex("ff5a5a"),
		Accents = { Color3.fromHex("ff8a5c"), Color3.fromHex("ff5a8a"), Color3.fromHex("b765ff") },
	},
}

local FONT = Font.new("rbxasset://fonts/families/Inconsolata.json")

local connections = {}
local unloadCallbacks = {}
local themed = {}
local scales = {}
local tweens = {}
local conditional = {}
local openPopup
local screen, root, popupLayer, tooltip, menuButton
local pickingKey
local keyPickers = {}
local keybindsQueued = false

local function keybindsChanged()
	if keybindsQueued then
		return
	end
	keybindsQueued = true
	task.defer(function()
		keybindsQueued = false
		if Library.KeybindList and not Library.Unloaded then
			Library.KeybindList:Refresh()
		end
	end)
end

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

local function forget(instance, property)
	local running = tweens[instance]
	if running then
		running[property] = nil
		if next(running) == nil then
			tweens[instance] = nil
		end
	end
end

local function animate(instance, goal, duration, done, style)
	for property, value in goal do
		local running = tweens[instance]
		local previous = running and running[property]
		if previous and previous.Goal == value and not done then
			continue
		end
		if previous then
			forget(instance, property)
			previous.Tween:Cancel()
		end
		if duration <= 0 or not Library.Animations or Library.Unloaded or instance[property] == value then
			instance[property] = value
			if done then
				done()
			end
			continue
		end
		local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		local entry = { Goal = value, Done = done, Tween = TweenService:Create(instance, info, { [property] = value }) }
		tweens[instance] = tweens[instance] or {}
		tweens[instance][property] = entry
		entry.Tween.Completed:Connect(function()
			local current = tweens[instance]
			if current and current[property] == entry then
				forget(instance, property)
				if done then
					done()
				end
			end
		end)
		entry.Tween:Play()
	end
end

local function stopTweens(instance)
	local running = tweens[instance]
	tweens[instance] = nil
	for _, entry in running or {} do
		entry.Tween:Cancel()
	end
end

local function settle()
	local current = tweens
	tweens = {}
	for instance, running in current do
		for property, entry in running do
			entry.Tween:Cancel()
			instance[property] = entry.Goal
		end
	end
	for _, running in current do
		for _, entry in running do
			if entry.Done then
				entry.Done()
			end
		end
	end
end

local function mix(a, b, alpha)
	return a:Lerp(b, alpha)
end

local function darker(color)
	return mix(color, BLACK, 0.36)
end

local function accentAt(y)
	local accents = Library.Theme.Accents
	local position = math.clamp(y / ACCENT_SPAN, 0, 1) * (#accents - 1)
	local index = math.min(math.floor(position), math.max(#accents - 2, 0))
	local from = accents[index + 1]
	local to = accents[index + 2] or from
	return mix(from, to, position - index)
end

local function applyTheme(instance, map)
	for property, token in map do
		instance[property] = Library.Theme[token]
	end
end

local function make(class, properties, parent)
	local instance = Instance.new(class)
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
		instance.BackgroundColor3 = WHITE
	end
	for property, value in properties do
		if property ~= "Theme" and property ~= "Corner" then
			instance[property] = value
		end
	end
	if properties.Theme then
		themed[instance] = properties.Theme
		applyTheme(instance, properties.Theme)
	end
	if properties.Corner then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, properties.Corner)
		corner.Parent = instance
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function gradient(parent, from, to, rotation)
	return make("UIGradient", { Color = ColorSequence.new(from, to), Rotation = rotation or 0 }, parent)
end

local function charCount(text)
	return utf8.len(text) or #text
end

local function textWidth(text, size)
	return math.ceil(charCount(text) * size * CHAR_WIDTH)
end

local function label(parent, text, size, position, frameSize, alignment, token)
	local instance = make("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		FontFace = FONT,
		Text = text,
		TextSize = size,
		Position = position,
		Size = frameSize,
		TextXAlignment = alignment or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Theme = { TextColor3 = token or "Text" },
	}, parent)
	make("UIStroke", { Color = BLACK, Thickness = 1, Transparency = 0.15 }, instance)
	return instance
end

local function box(parent, position, size, class)
	local border = make(class or "Frame", { Name = "Box", BackgroundColor3 = BLACK, Position = position, Size = size, Corner = 3 }, parent)
	if class == "TextButton" then
		border.Text = ""
		border.AutoButtonColor = false
	end
	local outline = make("Frame", {
		Name = "Outline",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		Corner = 2,
		Theme = { BackgroundColor3 = "Outline" },
	}, border)
	local fill = make("Frame", {
		Name = "Fill",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		Corner = 2,
		Theme = { BackgroundColor3 = "Main" },
	}, outline)
	return { Border = border, Outline = outline, Fill = fill }
end

local function fieldGradient(fill)
	themed[fill] = nil
	fill.BackgroundColor3 = WHITE
	local instance = gradient(fill, Library.Theme.FieldTop, Library.Theme.FieldBottom, 90)
	themed[instance] = function()
		instance.Color = ColorSequence.new(Library.Theme.FieldTop, Library.Theme.FieldBottom)
	end
	return instance
end

local function button(parent, position, size)
	return make("TextButton", {
		Name = "Button",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Position = position or UDim2.new(),
		Size = size or UDim2.fromScale(1, 1),
	}, parent)
end

local function chevron(parent, position)
	local holder = make("Frame", { Name = "Chevron", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(10, 6) }, parent)
	local arms = {}
	for index, x in { 3, 7 } do
		arms[index] = make("Frame", {
			Name = "Arm",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, 3),
			Size = UDim2.fromOffset(7, 2),
			Rotation = index == 1 and 45 or -45,
		}, holder)
	end
	local result = { Holder = holder }
	function result.SetColor(color)
		arms[1].BackgroundColor3 = color
		arms[2].BackgroundColor3 = color
	end
	function result.SetUp(up)
		animate(arms[1], { Rotation = up and -45 or 45 }, 0.2)
		animate(arms[2], { Rotation = up and 45 or -45 }, 0.2)
	end
	return result
end

local function wrapText(text, limit)
	limit = math.max(limit, 1)
	local lines = {}
	for _, paragraph in string.split(text, "\n") do
		local line = ""
		for word in string.gmatch(paragraph, "%S+") do
			while charCount(word) > limit do
				if line ~= "" then
					table.insert(lines, line)
					line = ""
				end
				local cut = utf8.len(word) and utf8.offset(word, limit + 1) or limit + 1
				table.insert(lines, string.sub(word, 1, cut - 1))
				word = string.sub(word, cut)
			end
			if line == "" then
				line = word
			elseif charCount(line) + 1 + charCount(word) <= limit then
				line = line .. " " .. word
			else
				table.insert(lines, line)
				line = word
			end
		end
		table.insert(lines, line)
	end
	return lines
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function trackDrag(target, handlers)
	target.InputBegan:Connect(function(input)
		if not isPress(input) then
			return
		end
		local isTouch = input.UserInputType == Enum.UserInputType.Touch
		local origin = input.Position
		local started = false
		local cancelled = false
		local moved, ended

		local function start(position)
			started = true
			if handlers.Start then
				handlers.Start(origin)
			end
			handlers.Move(position)
		end

		if not (isTouch and handlers.Horizontal) then
			start(origin)
		end

		moved = UserInputService.InputChanged:Connect(function(change)
			if cancelled or (isTouch and change ~= input) or (not isTouch and change.UserInputType ~= Enum.UserInputType.MouseMovement) then
				return
			end
			if started then
				handlers.Move(change.Position)
				return
			end
			local delta = change.Position - origin
			if math.abs(delta.X) >= 6 then
				start(change.Position)
			elseif math.abs(delta.Y) >= 10 then
				cancelled = true
			end
		end)
		ended = input.Changed:Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End and input.UserInputState ~= Enum.UserInputState.Cancel then
				return
			end
			moved:Disconnect()
			ended:Disconnect()
			if not started and not cancelled then
				start(input.Position)
			end
			if started and handlers.Stop then
				handlers.Stop()
			end
		end)
	end)
end

local function viewportSize()
	local camera = Workspace.CurrentCamera
	return camera and camera.ViewportSize or Vector2.new(1920, 1080)
end

local function topInset()
	return GuiService.TopbarInset.Height
end

local function newScale(parent)
	local instance = make("UIScale", { Scale = Library.Scale }, parent)
	scales[instance] = true
	return instance
end

local function discard(instance)
	for _, descendant in instance:GetDescendants() do
		themed[descendant] = nil
		scales[descendant] = nil
		stopTweens(descendant)
	end
	themed[instance] = nil
	stopTweens(instance)
	instance:Destroy()
end

local function closePopup()
	local popup = openPopup
	openPopup = nil
	if popup then
		popup.Catcher.Interactable = false
		animate(popup.Border, { Size = UDim2.fromOffset(popup.Width, 6) }, 0.12, function()
			discard(popup.Catcher)
		end)
		if popup.OnClose then
			popup.OnClose()
		end
	end
end

local function showPopup(anchor, width, height, onClose)
	closePopup()
	local catcher = button(popupLayer)
	catcher.Selectable = false
	local scale = Library.Scale
	local anchorPosition = anchor.AbsolutePosition - root.AbsolutePosition
	local below = anchorPosition.Y + anchor.AbsoluteSize.Y + 2 * scale
	local bounds = root.AbsoluteSize
	local y = below
	local upward = below + height * scale > bounds.Y - 4
	if upward then
		y = math.max(4, anchorPosition.Y - (height + 2) * scale) + height * scale
	end
	local x = math.clamp(anchorPosition.X, 4, math.max(4, bounds.X - width * scale - 4))
	local parts = box(catcher, UDim2.fromOffset(x, y), UDim2.fromOffset(width, 6))
	parts.Border.AnchorPoint = Vector2.new(0, upward and 1 or 0)
	parts.Border.ClipsDescendants = true
	parts.Border.Active = true
	newScale(parts.Border)
	animate(parts.Border, { Size = UDim2.fromOffset(width, height) }, 0.2)
	openPopup = { Catcher = catcher, Border = parts.Border, Width = width, OnClose = onClose }
	catcher.Activated:Connect(closePopup)
	return parts
end

local function hideTooltip()
	if tooltip then
		tooltip.Border.Visible = false
	end
end

local function attachTooltip(target, text)
	if not text then
		return
	end
	target.MouseEnter:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			return
		end
		tooltip.Label.Text = text
		tooltip.Border.Size = UDim2.fromOffset(textWidth(text, 14) + 12, 22)
		tooltip.Border.Visible = true
	end)
	target.MouseMoved:Connect(function(x, y)
		local offset = root.AbsolutePosition
		local limit = root.AbsoluteSize.X - tooltip.Border.AbsoluteSize.X - 4
		tooltip.Border.Position = UDim2.fromOffset(math.clamp(x - offset.X + 14, 4, math.max(4, limit)), y - offset.Y + 14)
	end)
	target.MouseLeave:Connect(hideTooltip)
end

local function hoverOutline(target, outline, color)
	target.MouseEnter:Connect(function()
		animate(outline, { BackgroundColor3 = color() }, 0.15)
	end)
	target.MouseLeave:Connect(function()
		animate(outline, { BackgroundColor3 = Library.Theme.Outline }, 0.25)
	end)
end

local function refreshConditions(smooth)
	local dirty = {}
	for _, element in conditional do
		local rule = element.ShowIf
		local visible
		if type(rule) == "function" then
			visible = rule() and true or false
		else
			local source = Library.Toggles[rule] or Library.Options[rule]
			visible = source ~= nil and source.Value and true or false
		end
		if visible ~= element.Visible then
			element.Visible = visible
			element.Placed = false
			element.Frame.Visible = visible
			dirty[element.Section.Tab] = true
		end
	end
	for tab in dirty do
		tab:Layout(smooth)
	end
end

local function newOption(kind, info, value)
	local option = { Type = kind, Value = value, Listeners = {} }
	if info.Callback then
		table.insert(option.Listeners, info.Callback)
	end
	function option:OnChanged(callback)
		table.insert(self.Listeners, callback)
		task.spawn(callback, self.Value)
		return self
	end
	function option:Fire()
		for _, callback in self.Listeners do
			task.spawn(callback, self.Value)
		end
		refreshConditions(true)
	end
	return option
end

local function register(store, id, option)
	if id == nil then
		return
	end
	if store[id] then
		warn(("[SutzUI] The id %q is used twice. The newer one replaces it."):format(tostring(id)))
	end
	option.Id = id
	store[id] = option
end

local function keyName(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		return "MB2"
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		return "MB3"
	elseif input.KeyCode.Name ~= "Unknown" then
		return input.KeyCode.Name
	end
	return nil
end

local Section = {}
Section.__index = Section

local function newSection(tab, body)
	return setmetatable({ Tab = tab, Body = body, Elements = {} }, Section)
end

function Section:_add(info, height)
	local element = {
		Section = self,
		Height = height,
		Visible = true,
		ShowIf = info.ShowIf,
		Frame = make("Frame", { Name = info.Text or "Element", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height) }, self.Body),
	}
	table.insert(self.Elements, element)
	if element.ShowIf ~= nil then
		element.Visible = false
		element.Frame.Visible = false
		table.insert(conditional, element)
	end
	return element
end

function Section:_ready(option)
	refreshConditions()
	self.Tab:Layout()
	return option
end

function Section:_layout(width, y, smooth)
	local height = 0
	for _, element in self.Elements do
		if element.Visible then
			if height == 0 and element.LabelAbove then
				height = 4
			end
			if element.Measure then
				element:Measure(width)
			end
			animate(element.Frame, { Position = UDim2.fromOffset(0, height) }, smooth and element.Placed and 0.22 or 0)
			element.Placed = true
			element.Frame.Size = UDim2.new(1, 0, 0, element.Height)
			if element.Paint then
				element:Paint(accentAt(y + height))
			end
			height += element.Height + ELEMENT_GAP
		end
	end
	return math.max(height - ELEMENT_GAP, 0)
end

local function addonHost(element, host)
	local offset = 0
	local function reserve(width)
		local x = offset + width
		offset += width + 4
		if host.TextLabel then
			host.TextLabel.Size = UDim2.new(1, -(host.TextInset + offset), 0, 18)
		end
		return UDim2.new(1, -x, 0, 1)
	end

	function host:AddColorPicker(id, info)
		info = info or {}
		local option = newOption("ColorPicker", info, info.Default or WHITE)
		local swatch = make("TextButton", { Name = "Color", Text = "", AutoButtonColor = false, Position = reserve(28), Size = UDim2.fromOffset(28, 14), Corner = 2 }, element.Frame)
		local color = make("Frame", { Name = "Fill", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 1 }, swatch)

		local function display()
			swatch.BackgroundColor3 = darker(option.Value)
			color.BackgroundColor3 = option.Value
		end

		function option:SetValue(value)
			if typeof(value) == "string" then
				local ok, parsed = pcall(Color3.fromHex, value)
				if not ok then
					return
				end
				value = parsed
			end
			if value == self.Value then
				return
			end
			self.Value = value
			display()
			self:Fire()
		end

		swatch.Activated:Connect(function()
			local hue, saturation, brightness = option.Value:ToHSV()
			local parts = showPopup(swatch, 200, 214)
			local fill = parts.Fill
			label(fill, info.Title or info.Text or "Color", 14, UDim2.fromOffset(6, 2), UDim2.new(1, -12, 0, 18))

			local map = box(fill, UDim2.fromOffset(5, 22), UDim2.fromOffset(162, 156), "TextButton")
			themed[map.Fill] = nil
			local white = make("Frame", { Size = UDim2.fromScale(1, 1), Corner = 2 }, map.Fill)
			make("UIGradient", { Transparency = NumberSequence.new(0, 1) }, white)
			local black = make("Frame", { BackgroundColor3 = BLACK, Size = UDim2.fromScale(1, 1), Corner = 2 }, map.Fill)
			make("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90 }, black)
			local cursor = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), Corner = 3 }, map.Fill)
			make("UIStroke", { Color = WHITE, Thickness = 1 }, cursor)

			local hueBar = box(fill, UDim2.fromOffset(172, 22), UDim2.fromOffset(19, 156), "TextButton")
			themed[hueBar.Fill] = nil
			hueBar.Fill.BackgroundColor3 = WHITE
			local stops = {}
			for index = 0, 6 do
				stops[index + 1] = ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 6 % 1, 1, 1))
			end
			make("UIGradient", { Color = ColorSequence.new(stops), Rotation = 90 }, hueBar.Fill)
			local hueCursor = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(1, 0, 0, 2) }, hueBar.Fill)
			make("UIStroke", { Color = BLACK, Thickness = 1 }, hueCursor)

			local hex = box(fill, UDim2.fromOffset(5, 183), UDim2.new(1, -10, 0, 22))
			fieldGradient(hex.Fill)
			local input = make("TextBox", {
				BackgroundTransparency = 1,
				FontFace = FONT,
				TextSize = 14,
				ClearTextOnFocus = false,
				Position = UDim2.fromOffset(5, 0),
				Size = UDim2.new(1, -10, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				Theme = { TextColor3 = "Text" },
			}, hex.Fill)

			local function draw()
				map.Fill.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
				cursor.Position = UDim2.fromScale(saturation, 1 - brightness)
				hueCursor.Position = UDim2.fromScale(0, hue)
				input.Text = "#" .. option.Value:ToHex()
			end
			local function commit()
				option:SetValue(Color3.fromHSV(hue, saturation, brightness))
				draw()
			end
			local function fraction(target, position)
				local relative = (Vector2.new(position.X, position.Y) - target.AbsolutePosition) / target.AbsoluteSize
				return math.clamp(relative.X, 0, 1), math.clamp(relative.Y, 0, 1)
			end
			trackDrag(map.Border, { Move = function(position)
				local x, y = fraction(map.Fill, position)
				saturation, brightness = x, 1 - y
				commit()
			end })
			trackDrag(hueBar.Border, { Move = function(position)
				local _, y = fraction(hueBar.Fill, position)
				hue = math.min(y, 0.999)
				commit()
			end })
			input.FocusLost:Connect(function()
				local text = string.gsub(input.Text, "[^%x]", "")
				if #text == 6 then
					option:SetValue(text)
					hue, saturation, brightness = option.Value:ToHSV()
				end
				draw()
			end)
			draw()
		end)

		display()
		register(Library.Options, id, option)
		return host
	end

	function host:AddKeyPicker(id, info)
		info = info or {}
		local option = newOption("KeyPicker", info, info.Default or "None")
		option.Mode = info.Mode or "Toggle"
		option.State = false
		option.ClickListeners = {}
		option.Hidden = info.NoUI == true
		local synced = info.SyncToggle and host.SetValue ~= nil
		if synced then
			table.insert(host.Listeners, keybindsChanged)
		end
		function option:GetName()
			return info.Text or (host.TextLabel and host.TextLabel.Text) or tostring(id)
		end
		local width = 28
		local parts = box(element.Frame, reserve(width), UDim2.fromOffset(width, 15), "TextButton")
		local text = label(parts.Fill, "", 13, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
		local right = -parts.Border.Position.X.Offset - width

		local function display(value)
			local wanted = math.max(28, textWidth(value, 13) + 10)
			text.Text = value
			parts.Border.Size = UDim2.fromOffset(wanted, 15)
			parts.Border.Position = UDim2.new(1, -(right + wanted), 0, 1)
			if host.TextLabel then
				host.TextLabel.Size = UDim2.new(1, -(host.TextInset + offset + wanted - width), 0, 18)
			end
		end

		function option:SetValue(value, mode)
			self.Value = typeof(value) == "EnumItem" and value.Name or value
			self.Mode = mode or self.Mode
			display(self.Value)
			keybindsChanged()
			for _, callback in self.Listeners do
				task.spawn(callback, self.Value)
			end
		end
		function option:OnClick(callback)
			table.insert(self.ClickListeners, callback)
			return self
		end
		function option:GetState()
			if self.Mode == "Always" then
				return true
			elseif synced then
				return host.Value
			end
			return self.State
		end
		function option:SetState(state)
			self.State = state
			keybindsChanged()
			if synced then
				host:SetValue(state)
			end
			for _, callback in self.ClickListeners do
				task.spawn(callback, state)
			end
		end
		function option:Input(input, began)
			if self.Value == "None" or keyName(input) ~= self.Value then
				return
			end
			if self.Mode == "Hold" then
				self:SetState(began)
			elseif began and self.Mode == "Toggle" then
				self:SetState(not self:GetState())
			elseif began and self.Mode == "Press" then
				self:SetState(true)
				self.State = false
			end
		end

		parts.Border.Activated:Connect(function()
			display("...")
			pickingKey = function(name)
				option:SetValue(name or option.Value)
			end
		end)
		hoverOutline(parts.Border, parts.Outline, function()
			return accentAt(0)
		end)

		display(option.Value)
		register(Library.Options, id, option)
		table.insert(keyPickers, option)
		keybindsChanged()
		return host
	end

	return host
end

function Section:AddToggle(id, info)
	local element = self:_add(info, 15)
	local toggle = newOption("Toggle", info, info.Default == true)
	toggle.Element = element
	toggle.TextInset = 21

	local click = button(element.Frame)
	local parts = box(element.Frame, UDim2.new(), UDim2.fromOffset(15, 15))
	themed[parts.Outline] = nil
	local light = make("Frame", { Name = "On", Size = UDim2.fromScale(1, 1), Corner = 2 }, parts.Fill)
	local shade = gradient(light, WHITE, WHITE, 90)
	local tick = make("Frame", { Name = "Tick", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, parts.Fill)
	local pop = make("UIScale", {}, tick)
	for _, arm in { { 3.9, 6.5, 4.4, 45 }, { 6.7, 5.4, 6.6, -45 } } do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromHex("1a0f16"),
			Position = UDim2.fromOffset(arm[1], arm[2]),
			Size = UDim2.fromOffset(arm[3], 1.8),
			Rotation = arm[4],
		}, tick)
	end
	toggle.TextLabel = label(element.Frame, info.Text or tostring(id), 14, UDim2.fromOffset(19, -2), UDim2.new(1, -19, 0, 18), nil, info.Risky and "Risk" or "Text")

	local accent = accentAt(0)
	local hovering = false
	function element:Paint(color, duration)
		accent = color or accent
		duration = duration or 0
		local on = toggle.Value
		local idle = on and darker(accent) or Library.Theme.Outline
		animate(parts.Outline, { BackgroundColor3 = hovering and accent or idle }, duration)
		shade.Color = ColorSequence.new(mix(accent, WHITE, 0.18), accent)
		animate(light, { BackgroundTransparency = on and 0 or 1 }, duration)
		animate(pop, { Scale = on and 1 or 0 }, duration, nil, on and Enum.EasingStyle.Back or nil)
		local token = info.Risky and "Risk" or (on and "Text" or "SoftText")
		themed[toggle.TextLabel] = { TextColor3 = token }
		animate(toggle.TextLabel, { TextColor3 = Library.Theme[token] }, duration)
	end

	function toggle:SetValue(value)
		value = value and true or false
		if value == self.Value then
			return
		end
		self.Value = value
		element:Paint(nil, 0.22)
		self:Fire()
	end
	function toggle:SetText(text)
		self.TextLabel.Text = text
	end

	click.Activated:Connect(function()
		toggle:SetValue(not toggle.Value)
	end)
	click.MouseEnter:Connect(function()
		hovering = true
		element:Paint(nil, 0.15)
	end)
	click.MouseLeave:Connect(function()
		hovering = false
		element:Paint(nil, 0.25)
	end)
	attachTooltip(click, info.Tooltip)
	addonHost(element, toggle)
	register(Library.Toggles, id, toggle)
	return self:_ready(toggle)
end

function Section:AddSlider(id, info)
	local compact = info.Compact == true
	local top = compact and 0 or 12
	local element = self:_add(info, top + 15)
	element.LabelAbove = not compact
	local minimum, maximum = info.Min or 0, info.Max or 100
	local rounding = info.Rounding or 0
	local suffix = info.Suffix or ""

	local function clean(value)
		local power = 10 ^ rounding
		return math.clamp(math.floor(value * power + 0.5) / power, minimum, maximum)
	end

	local slider = newOption("Slider", info, clean(info.Default or minimum))
	slider.Element = element
	if not compact then
		slider.TextLabel = label(element.Frame, info.Text or tostring(id), 14, UDim2.fromOffset(1, -5), UDim2.new(1, -1, 0, 18))
	end
	local parts = box(element.Frame, UDim2.fromOffset(0, top), UDim2.new(1, 0, 0, 15), "TextButton")
	local fill = make("Frame", { Name = "Value", Corner = 2 }, parts.Fill)
	local shade = gradient(fill, WHITE, WHITE)
	local cap = make("Frame", { Name = "Cap", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 2, 1, 0) }, fill)
	local display = label(parts.Fill, "", 14, UDim2.fromOffset(0, -3), UDim2.new(1, 0, 1, 6), Enum.TextXAlignment.Center)

	local function draw(duration)
		local range = maximum - minimum
		local fraction = range > 0 and (slider.Value - minimum) / range or 0
		animate(fill, { Size = fraction > 0.01 and UDim2.fromScale(fraction, 1) or UDim2.new(0, 2, 1, 0) }, duration or 0)
		cap.Visible = fraction > 0.01
		local text = tostring(slider.Value) .. suffix
		if info.Format then
			text = info.Format(slider.Value, minimum, maximum)
		elseif not info.HideMax then
			text ..= "/" .. tostring(maximum) .. suffix
		end
		display.Text = compact and (info.Text or tostring(id)) .. ": " .. text or text
	end

	local accent = accentAt(0)
	function element:Paint(color)
		accent = color or accent
		shade.Color = ColorSequence.new(darker(accent), accent)
		cap.BackgroundColor3 = mix(accent, WHITE, 0.55)
	end

	function slider:SetValue(value)
		value = tonumber(value)
		if not value then
			return
		end
		value = clean(value)
		if value == self.Value then
			return
		end
		self.Value = value
		draw(0.18)
		self:Fire()
	end
	function slider:SetRange(newMinimum, newMaximum)
		minimum, maximum = newMinimum, newMaximum
		self.Value = clean(self.Value)
		draw()
	end

	local scroller = self.Tab
	trackDrag(parts.Border, {
		Horizontal = true,
		Start = function()
			scroller:SetScrolling(false)
		end,
		Move = function(position)
			local fraction = (position.X - parts.Fill.AbsolutePosition.X) / math.max(parts.Fill.AbsoluteSize.X, 1)
			slider:SetValue(minimum + (maximum - minimum) * math.clamp(fraction, 0, 1))
		end,
		Stop = function()
			scroller:SetScrolling(true)
		end,
	})
	parts.Border.NextSelectionLeft = parts.Border
	parts.Border.NextSelectionRight = parts.Border
	connect(UserInputService.InputBegan, function(input)
		if GuiService.SelectedObject ~= parts.Border then
			return
		end
		local step = math.max((maximum - minimum) / 20, 10 ^ -rounding)
		if input.KeyCode == Enum.KeyCode.DPadLeft or input.KeyCode == Enum.KeyCode.Left then
			slider:SetValue(slider.Value - step)
		elseif input.KeyCode == Enum.KeyCode.DPadRight or input.KeyCode == Enum.KeyCode.Right then
			slider:SetValue(slider.Value + step)
		end
	end)
	hoverOutline(parts.Border, parts.Outline, function()
		return accent
	end)
	attachTooltip(parts.Border, info.Tooltip)
	draw()
	register(Library.Options, id, slider)
	return self:_ready(slider)
end

function Section:AddDropdown(id, info)
	local element = self:_add(info, 34)
	element.LabelAbove = true
	local multi = info.Multi == true
	local dropdown = newOption("Dropdown", info, nil)
	dropdown.Element = element
	dropdown.Multi = multi
	dropdown.Values = {}

	label(element.Frame, info.Text or tostring(id), 14, UDim2.fromOffset(1, -5), UDim2.new(1, -1, 0, 18))
	local parts = box(element.Frame, UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, 22), "TextButton")
	fieldGradient(parts.Fill)
	local display = label(parts.Fill, "", 14, UDim2.fromOffset(5, 0), UDim2.new(1, -26, 1, 0))
	local arrow = chevron(parts.Fill, UDim2.new(1, -11, 0.5, 0))
	local accent = accentAt(0)

	function element:Paint(color)
		accent = color or accent
		arrow.SetColor(accent)
	end

	local function draw()
		local text
		if multi then
			local chosen = {}
			for _, value in dropdown.Values do
				if dropdown.Value[value] then
					table.insert(chosen, tostring(value))
				end
			end
			text = table.concat(chosen, ", ")
		else
			text = dropdown.Value ~= nil and tostring(dropdown.Value) or ""
		end
		display.Text = text ~= "" and text or "--"
	end

	function dropdown:SetValue(value)
		if multi then
			local chosen = {}
			for key, entry in value or {} do
				if type(key) == "number" then
					chosen[entry] = true
				elseif entry then
					chosen[key] = true
				end
			end
			self.Value = chosen
		else
			if value ~= nil and not table.find(self.Values, value) then
				return
			end
			if value == self.Value then
				return
			end
			self.Value = value
		end
		draw()
		self:Fire()
	end

	function dropdown:SetValues(values)
		self.Values = table.clone(values)
		if multi then
			for value in self.Value do
				if not table.find(self.Values, value) then
					self.Value[value] = nil
				end
			end
		elseif self.Value ~= nil and not table.find(self.Values, self.Value) then
			self.Value = nil
			self:Fire()
		end
		draw()
	end

	parts.Border.Activated:Connect(function()
		if #dropdown.Values == 0 then
			return
		end
		local rows = math.min(#dropdown.Values, 8)
		local width = parts.Border.AbsoluteSize.X / Library.Scale
		arrow.SetUp(true)
		local menu = showPopup(parts.Border, width, rows * 20 + 4, function()
			arrow.SetUp(false)
		end)
		local list = make("ScrollingFrame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.fromOffset(0, #dropdown.Values * 20),
			ScrollBarThickness = 3,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Selectable = false,
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, menu.Fill)
		for index, value in dropdown.Values do
			local row = button(list, UDim2.fromOffset(0, (index - 1) * 20), UDim2.new(1, 0, 0, 20))
			row.BackgroundColor3 = WHITE
			row.BackgroundTransparency = 1
			local text = label(row, tostring(value), 14, UDim2.fromOffset(5, 0), UDim2.new(1, -10, 1, 0))
			local function paint()
				local selected = dropdown.Value == value
				if multi then
					selected = dropdown.Value[value] == true
				end
				text.TextColor3 = selected and mix(accent, WHITE, 0.25) or Library.Theme.SoftText
			end
			row.MouseEnter:Connect(function()
				animate(row, { BackgroundTransparency = 0.94 }, 0.1)
			end)
			row.MouseLeave:Connect(function()
				animate(row, { BackgroundTransparency = 1 }, 0.2)
			end)
			row.Activated:Connect(function()
				if multi then
					local chosen = table.clone(dropdown.Value)
					chosen[value] = not chosen[value] or nil
					dropdown:SetValue(chosen)
					paint()
				else
					if info.AllowNull and dropdown.Value == value then
						dropdown:SetValue(nil)
					else
						dropdown:SetValue(value)
					end
					closePopup()
				end
			end)
			paint()
		end
	end)

	if info.Values == "Players" then
		local function refresh(leaving)
			local names = {}
			for _, player in Players:GetPlayers() do
				if player ~= leaving then
					table.insert(names, player.Name)
				end
			end
			table.sort(names)
			dropdown:SetValues(names)
		end
		dropdown.Value = multi and {} or nil
		refresh()
		connect(Players.PlayerAdded, function()
			refresh()
		end)
		connect(Players.PlayerRemoving, refresh)
	else
		dropdown.Values = table.clone(info.Values or {})
	end

	local default = info.Default
	if multi then
		dropdown.Value = {}
		for _, value in type(default) == "table" and default or { default } do
			dropdown.Value[value] = true
		end
	elseif type(default) == "number" and not table.find(dropdown.Values, default) then
		dropdown.Value = dropdown.Values[default]
	elseif table.find(dropdown.Values, default) then
		dropdown.Value = default
	end

	hoverOutline(parts.Border, parts.Outline, function()
		return accent
	end)
	attachTooltip(parts.Border, info.Tooltip)
	draw()
	register(Library.Options, id, dropdown)
	return self:_ready(dropdown)
end

function Section:AddInput(id, info)
	local element = self:_add(info, 34)
	element.LabelAbove = true
	local input = newOption("Input", info, tostring(info.Default or ""))
	input.Element = element
	label(element.Frame, info.Text or tostring(id), 14, UDim2.fromOffset(1, -5), UDim2.new(1, -1, 0, 18))
	local parts = box(element.Frame, UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, 22))
	fieldGradient(parts.Fill)
	local field = make("TextBox", {
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		FontFace = FONT,
		Text = input.Value,
		TextSize = 14,
		PlaceholderText = info.Placeholder or "",
		ClearTextOnFocus = info.ClearOnFocus == true,
		Position = UDim2.fromOffset(5, 0),
		Size = UDim2.new(1, -10, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		Theme = { TextColor3 = "Text", PlaceholderColor3 = "DimText" },
	}, parts.Fill)

	local accent = accentAt(0)
	function element:Paint(color)
		accent = color or accent
	end

	local function accept(text)
		if info.MaxLength then
			text = string.sub(text, 1, info.MaxLength)
		end
		if info.Numeric and text ~= "" and not tonumber(text) then
			text = input.Value
		end
		return text
	end

	function input:SetValue(value)
		value = accept(tostring(value))
		field.Text = value
		if value == self.Value then
			return
		end
		self.Value = value
		self:Fire()
	end

	if not info.Finished then
		field:GetPropertyChangedSignal("Text"):Connect(function()
			if field.Text ~= input.Value and not (info.Numeric and (field.Text == "-" or field.Text == ".")) then
				input:SetValue(field.Text)
			end
		end)
	end
	field.Focused:Connect(function()
		parts.Outline.BackgroundColor3 = accent
	end)
	field.FocusLost:Connect(function(enterPressed)
		parts.Outline.BackgroundColor3 = Library.Theme.Outline
		input:SetValue(field.Text)
		if info.OnEnter and enterPressed then
			task.spawn(info.OnEnter, input.Value)
		end
	end)
	attachTooltip(field, info.Tooltip)
	register(Library.Options, id, input)
	return self:_ready(input)
end

function Section:AddButton(info, callback)
	if type(info) == "string" then
		info = { Text = info, Callback = callback }
	end
	local element = self:_add(info, 22)
	local buttons = {}
	local accent = accentAt(0)

	local function create(details)
		local entry = { Text = details.Text or "Button" }
		local parts = box(element.Frame, UDim2.new(), UDim2.fromScale(1, 1), "TextButton")
		themed[parts.Fill] = nil
		parts.Fill.BackgroundColor3 = WHITE
		local shade = gradient(parts.Fill, WHITE, WHITE, 90)
		local text = label(parts.Fill, entry.Text, 14, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, details.Risky and "Risk" or "Text")
		local flash = make("Frame", { Name = "Flash", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Corner = 2 }, parts.Fill)
		local hovering, confirming = false, false
		entry.Parts = parts

		function entry.Paint(duration)
			local theme = Library.Theme
			if details.Primary then
				shade.Color = ColorSequence.new(mix(accent, BLACK, 0.12), mix(accent, BLACK, 0.42))
			else
				shade.Color = ColorSequence.new(theme.FieldTop, theme.FieldBottom)
			end
			animate(parts.Outline, { BackgroundColor3 = (hovering or details.Primary) and accent or theme.Outline }, duration or 0)
		end
		function entry:SetText(value)
			self.Text = value
			text.Text = value
		end

		parts.Border.Activated:Connect(function()
			animate(flash, { BackgroundTransparency = 0.8 }, 0)
			animate(flash, { BackgroundTransparency = 1 }, 0.35)
			if details.DoubleClick and not confirming then
				confirming = true
				text.Text = "Are you sure?"
				task.delay(1.5, function()
					if Library.Unloaded then
						return
					end
					confirming = false
					text.Text = entry.Text
				end)
				return
			end
			confirming = false
			text.Text = entry.Text
			if details.Callback then
				task.spawn(details.Callback)
			end
		end)
		parts.Border.MouseEnter:Connect(function()
			hovering = true
			entry.Paint(0.15)
		end)
		parts.Border.MouseLeave:Connect(function()
			hovering = false
			entry.Paint(0.25)
		end)
		attachTooltip(parts.Border, details.Tooltip)

		table.insert(buttons, entry)
		for index, other in buttons do
			local share = 1 / #buttons
			other.Parts.Border.Position = UDim2.new(share * (index - 1), index > 1 and 2 or 0, 0, 0)
			other.Parts.Border.Size = UDim2.new(share, #buttons > 1 and -2 or 0, 1, 0)
		end
		entry.Paint()
		return entry
	end

	function element:Paint(color)
		accent = color or accent
		for _, entry in buttons do
			entry.Paint()
		end
	end

	local main = create(info)
	main.Element = element
	function main:AddButton(details, detailsCallback)
		if type(details) == "string" then
			details = { Text = details, Callback = detailsCallback }
		end
		create(details)
		return self
	end
	return self:_ready(main)
end

function Section:AddLabel(text, wrap)
	local info = type(text) == "table" and text or { Text = text, Wrap = wrap }
	local element = self:_add(info, 15)
	local host = { TextInset = 1, Text = info.Text or "", Element = element }
	host.TextLabel = label(element.Frame, host.Text, 14, UDim2.fromOffset(1, -2), UDim2.new(1, -1, 0, 18), nil, info.Dim and "DimText" or (info.Wrap and "SoftText" or "Text"))

	if info.Wrap then
		host.TextLabel.TextTruncate = Enum.TextTruncate.None
		host.TextLabel.TextYAlignment = Enum.TextYAlignment.Top
		host.TextLabel.LineHeight = 1.1
		function element:Measure(width)
			local lines = wrapText(host.Text, math.floor((width - 2) / 7.3))
			host.TextLabel.Text = table.concat(lines, "\n")
			self.Height = #lines * 15.4
			host.TextLabel.Size = UDim2.new(1, -1, 0, self.Height + 3)
		end
	end
	function host:SetText(value)
		self.Text = value
		self.TextLabel.Text = value
		if info.Wrap then
			element.Section.Tab:Layout()
		end
	end
	addonHost(element, host)
	return self:_ready(host)
end

function Section:AddDivider()
	local element = self:_add({}, 5)
	local line = make("Frame", { Name = "Line", BackgroundColor3 = BLACK, Position = UDim2.fromOffset(0, 1), Size = UDim2.new(1, 0, 0, 3), Corner = 1 }, element.Frame)
	make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, 1), Theme = { BackgroundColor3 = "Outline" } }, line)
	return self:_ready(element)
end

local function groupFrame(parent, y)
	local parts = {}
	parts.Outline = make("Frame", { Name = "Group", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 60), Corner = 3, Theme = { BackgroundColor3 = "Outline" } }, parent)
	parts.Border = make("Frame", { BackgroundColor3 = BLACK, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 3 }, parts.Outline)
	parts.Fill = make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 2, ClipsDescendants = true, Theme = { BackgroundColor3 = "Background" } }, parts.Border)
	parts.Line = make("Frame", { Name = "Accent", Size = UDim2.new(1, 0, 0, 2), Corner = 1, ZIndex = 3 }, parts.Fill)
	parts.Shade = gradient(parts.Line, WHITE, WHITE)
	function parts.Paint(color)
		parts.Shade.Color = ColorSequence.new(color, mix(color, WHITE, 0.28))
	end
	return parts
end

local function sectionBody(parent, top)
	return make("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, top), Size = UDim2.new(1, -6, 1, -top) }, parent)
end

local Tab = {}
Tab.__index = Tab

function Tab:SetScrolling(enabled)
	self.LeftScroll.ScrollingEnabled = enabled
	self.RightScroll.ScrollingEnabled = enabled
end

function Tab:_addGroup(side, title)
	local column = side == "Right" and self.Right or self.Left
	local parts = groupFrame(column.Holder, 0)
	local group = { Parts = parts, Sections = {}, Active = 1, Title = title }
	table.insert(column.Groups, group)
	return group
end

function Tab:_addGroupbox(side, title)
	local group = self:_addGroup(side, title)
	label(group.Parts.Fill, title, 14, UDim2.fromOffset(4, 3), UDim2.new(1, -8, 0, 18))
	local section = newSection(self, sectionBody(group.Parts.Fill, GROUP_HEADER - 2))
	group.Sections[1] = section
	self:Layout()
	return section
end

function Tab:AddLeftGroupbox(title)
	return self:_addGroupbox("Left", title)
end

function Tab:AddRightGroupbox(title)
	return self:_addGroupbox("Right", title)
end

function Tab:_addTabbox(side)
	local group = self:_addGroup(side)
	local tab = self
	local headers = {}
	local tabbox = {}

	local function paint()
		for index, header in headers do
			local active = index == group.Active
			header.Border.BackgroundTransparency = active and 1 or 0
			header.Fill.BackgroundTransparency = active and 1 or 0
			header.Label.TextColor3 = Library.Theme[active and "Text" or "DimText"]
			themed[header.Label] = { TextColor3 = active and "Text" or "DimText" }
			group.Sections[index].Body.Visible = active
		end
	end

	function tabbox:AddTab(title)
		local section = newSection(tab, sectionBody(group.Parts.Fill, GROUP_HEADER - 2))
		table.insert(group.Sections, section)
		local index = #group.Sections
		local border = make("TextButton", { Name = "Header", Text = "", AutoButtonColor = false, BackgroundColor3 = BLACK }, group.Parts.Fill)
		local fill = make("Frame", { Theme = { BackgroundColor3 = "Main" } }, border)
		local text = label(border, title, 14, UDim2.fromOffset(0, -1), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
		headers[index] = { Border = border, Fill = fill, Label = text }
		for position, header in headers do
			local first, last = position == 1, position == #headers
			header.Border.Position = UDim2.new((position - 1) / #headers, 0, 0, 2)
			header.Border.Size = UDim2.new(1 / #headers, 0, 0, 18)
			header.Fill.Position = UDim2.fromOffset(first and 0 or 1, 0)
			header.Fill.Size = UDim2.new(1, (first and 0 or -1) - (last and 0 or 1), 1, -1)
		end
		border.Activated:Connect(function()
			if group.Active == index then
				return
			end
			group.Active = index
			paint()
			section.Body.Position = UDim2.fromOffset(3, GROUP_HEADER + 8)
			animate(section.Body, { Position = UDim2.fromOffset(3, GROUP_HEADER - 2) }, 0.25)
			tab:Layout(true)
		end)
		paint()
		tab:Layout()
		return section
	end
	return tabbox
end

function Tab:AddLeftTabbox()
	return self:_addTabbox("Left")
end

function Tab:AddRightTabbox()
	return self:_addTabbox("Right")
end

function Tab:Layout(smooth)
	self.Smooth = self.Smooth or smooth
	if self.Queued then
		return
	end
	self.Queued = true
	task.defer(function()
		self.Queued = false
		local glide = self.Smooth
		self.Smooth = false
		if not Library.Unloaded then
			self:_layout(glide)
		end
	end)
end

function Tab:_layout(smooth)
	local window = self.Window
	local pageWidth = window.Width - 36
	local narrow = window.Width < SINGLE_COLUMN_WIDTH
	local columnWidth = narrow and pageWidth - 16 or (pageWidth - 22) / 2

	local function place(column, start)
		local y = start
		for _, group in column.Groups do
			local section = group.Sections[group.Active]
			local duration = smooth and group.Placed and 0.22 or 0
			group.Placed = true
			animate(group.Parts.Outline, { Position = UDim2.fromOffset(0, y - start) }, duration)
			group.Parts.Paint(accentAt(y + 8))
			local height = section and section:_layout(columnWidth - 10, y + 8 + GROUP_HEADER, smooth) or 0
			local total = GROUP_HEADER + height + GROUP_FOOTER
			animate(group.Parts.Outline, { Size = UDim2.new(1, 0, 0, total) }, duration)
			y += total + GROUP_GAP
		end
		local used = math.max(y - start - GROUP_GAP, 0)
		column.Holder.Size = UDim2.new(1, -5, 0, used)
		return used
	end

	local left = place(self.Left, 0)
	local right
	if narrow then
		local offset = left > 0 and left + GROUP_GAP or 0
		right = place(self.Right, offset)
		self.Right.Holder.Parent = self.LeftScroll
		self.Right.Holder.Position = UDim2.fromOffset(0, offset)
		self.LeftScroll.CanvasSize = UDim2.fromOffset(0, offset + right)
	else
		right = place(self.Right, 0)
		self.Right.Holder.Parent = self.RightScroll
		self.Right.Holder.Position = UDim2.new()
		self.LeftScroll.CanvasSize = UDim2.fromOffset(0, left)
		self.RightScroll.CanvasSize = UDim2.fromOffset(0, right)
	end
	self.RightScroll.Visible = not narrow
	self.LeftScroll.Size = narrow and UDim2.new(1, -11, 1, -16) or UDim2.new(0.5, -6, 1, -16)
end

local Window = {}
Window.__index = Window

function Window:AddTab(title)
	local tab = setmetatable({ Window = self, Title = title }, Tab)
	local width = textWidth(title, 16) + 13
	tab.Button = make("TextButton", { Name = title, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(self.TabOffset, 0), Size = UDim2.fromOffset(width, 26), Corner = 2, Theme = { BackgroundColor3 = "Outline" } }, self.TabBar)
	tab.Face = make("Frame", { Position = UDim2.fromOffset(1, 1), Corner = 2 }, tab.Button)
	tab.Label = label(tab.Button, title, 16, UDim2.new(), UDim2.new(1, 0, 0, 23), Enum.TextXAlignment.Center)
	tab.Accent = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 1), Size = UDim2.fromOffset(0, 2), Corner = 1 }, tab.Button)
	tab.AccentShade = gradient(tab.Accent, WHITE, WHITE)
	self.TabOffset += width - 1
	self.TabBar.CanvasSize = UDim2.fromOffset(self.TabOffset + 1, 0)

	tab.Page = make("Frame", { Name = title, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, self.Page)
	local function scroller(position)
		return make("ScrollingFrame", {
			BackgroundTransparency = 1,
			Position = position,
			Size = UDim2.new(0.5, -6, 1, -16),
			CanvasSize = UDim2.new(),
			ScrollBarThickness = 2,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Selectable = false,
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, tab.Page)
	end
	tab.LeftScroll = scroller(UDim2.fromOffset(7, 7))
	tab.RightScroll = scroller(UDim2.new(0.5, 3, 0, 7))
	tab.Left = { Groups = {}, Holder = make("Frame", { Name = "Left", BackgroundTransparency = 1 }, tab.LeftScroll) }
	tab.Right = { Groups = {}, Holder = make("Frame", { Name = "Right", BackgroundTransparency = 1 }, tab.RightScroll) }

	tab.Button.Activated:Connect(function()
		self:SelectTab(tab)
	end)
	self.Tabs[title] = tab
	table.insert(self.TabList, tab)
	if not self.Current then
		self:SelectTab(tab)
	else
		self:_paintTabs()
	end
	return tab
end

function Window:_paintTabs(duration)
	duration = duration or 0
	for _, tab in self.TabList do
		local active = tab == self.Current
		animate(tab.Face, {
			BackgroundColor3 = Library.Theme[active and "Main" or "Background"],
			Size = active and UDim2.new(1, -2, 0, 25) or UDim2.new(1, -2, 0, 21),
		}, duration)
		animate(tab.Label, { TextColor3 = Library.Theme[active and "Text" or "DimText"] }, duration)
		themed[tab.Label] = { TextColor3 = active and "Text" or "DimText" }
		animate(tab.Accent, { Size = active and UDim2.new(1, -2, 0, 2) or UDim2.fromOffset(0, 2) }, duration)
		tab.AccentShade.Color = ColorSequence.new(accentAt(0), accentAt(60))
		tab.Page.Visible = active
	end
end

function Window:SelectTab(tab)
	if type(tab) == "string" then
		tab = self.Tabs[tab]
	end
	if not tab then
		return
	end
	closePopup()
	local previous = self.Current
	self.Current = tab
	if previous and previous ~= tab then
		self:_paintTabs(0.25)
		local forward = table.find(self.TabList, tab) > table.find(self.TabList, previous)
		tab.Page.Position = UDim2.fromOffset(forward and 28 or -28, 0)
		animate(tab.Page, { Position = UDim2.new() }, 0.3)
	else
		self:_paintTabs()
	end
	tab:Layout()
end

function Window:SetTitle(title, subtitle)
	title, subtitle = title or "", subtitle or ""
	self.TitleLabel.Text = title
	local x = 7 + textWidth(title, 16)
	self.Separator.Visible = subtitle ~= ""
	self.Separator.Position = UDim2.fromOffset(x + 7, 2)
	self.SubtitleLabel.Text = subtitle
	self.SubtitleLabel.Position = UDim2.fromOffset(x + 24, 2)
end

function Window:_resize()
	local viewport = viewportSize() / Library.Scale
	local docked = false
	for _, panel in Library.StatusPanels do
		docked = docked or not panel.Moved
	end
	local beside = docked and viewport.X >= SIDE_BY_SIDE_WIDTH
	local reserved = beside and STATUS_WIDTH + 12 or 0
	local top = topInset() / Library.Scale + (docked and not beside and 38 or 0)
	self.Width = math.floor(math.min(self.WantedWidth, viewport.X - 16 - reserved))
	self.Height = math.floor(math.min(self.WantedHeight, viewport.Y - top - 8))
	self.Frame.Size = UDim2.fromOffset(self.Width, self.Height)
	if not self.Moved then
		local x = math.min((viewport.X - self.Width) / 2, viewport.X - reserved - self.Width - 8)
		local y = math.max((viewport.Y - self.Height) / 2, top)
		self.Frame.Position = UDim2.fromOffset(math.floor(x * Library.Scale), math.floor(y * Library.Scale))
	end
	keybindsChanged()
	for _, tab in self.TabList do
		tab:Layout()
	end
end

local function accentFrame(parent, name)
	local frame = make("Frame", { Name = name, BackgroundTransparency = 1, Active = true }, parent)
	newScale(frame)
	local body = make("Frame", { Name = "Pop", BackgroundColor3 = BLACK, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Corner = 4 }, frame)
	local pop = make("UIScale", {}, body)
	local edge = make("Frame", { Name = "Edge", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 4 }, body)
	local shade = make("UIGradient", { Rotation = 50 }, edge)
	local function paint()
		local stops = {}
		local accents = Library.Theme.Accents
		for index, color in accents do
			stops[index] = ColorSequenceKeypoint.new(#accents > 1 and (index - 1) / (#accents - 1) or 0, color)
		end
		shade.Color = #stops > 1 and ColorSequence.new(stops) or ColorSequence.new(accents[1])
	end
	themed[shade] = paint
	paint()
	local fill = make("Frame", { Name = "Fill", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 3, Theme = { BackgroundColor3 = "Main" } }, edge)
	return frame, fill, pop
end

local function makeDraggable(handle, frame, onMoved)
	local startPosition, startInput
	trackDrag(handle, {
		Start = function(position)
			closePopup()
			animate(frame, { Position = frame.Position }, 0)
			startInput = position
			startPosition = frame.Position
		end,
		Move = function(position)
			local delta = position - startInput
			local viewport = viewportSize()
			local size = frame.AbsoluteSize
			local x = math.clamp(startPosition.X.Offset + delta.X, 60 - size.X, viewport.X - 60)
			local y = math.clamp(startPosition.Y.Offset + delta.Y, 0, viewport.Y - 30)
			animate(frame, { Position = UDim2.fromOffset(x, y) }, 0.06)
			onMoved()
		end,
	})
end

local StatusGroup = {}
StatusGroup.__index = StatusGroup

function StatusGroup:_row(height)
	local row = make("Frame", { Name = "Row", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, self.Height), Size = UDim2.new(1, 0, 0, height) }, self.Body)
	self.Height += height
	self.Panel:_layout()
	return row
end

function StatusGroup:AddState(info)
	info = info or {}
	local row = self:_row(36)
	local title = label(row, "", 16, UDim2.fromOffset(1, -1), UDim2.new(1, -90, 0, 20))
	local detail = label(row, "", 14, UDim2.fromOffset(1, 18), UDim2.new(1, -1, 0, 18), nil, "DimText")
	local tag = make("Frame", { Name = "Tag", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 1), Corner = 3 }, row)
	local tagFill = make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 2 }, tag)
	local tagLabel = label(tag, "", 12, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
	themed[tagLabel] = nil
	local state = {}
	function state:Set(details)
		for key, value in details do
			self[key] = value
		end
		title.Text = self.Text or ""
		detail.Text = self.Detail or ""
		local text = self.Tag or ""
		local color = self.TagColor or Library.Theme.Risk
		tag.Visible = text ~= ""
		tag.Size = UDim2.fromOffset(textWidth(text, 12) + 10, 16)
		tag.BackgroundColor3 = mix(color, Library.Theme.Background, 0.35)
		tagFill.BackgroundColor3 = mix(color, Library.Theme.Background, 0.72)
		tagLabel.TextColor3 = mix(color, WHITE, 0.35)
		tagLabel.Text = text
	end
	state:Set(info)
	return state
end

local function withCommas(value)
	local text = tostring(math.floor(value + 0.5))
	local sign, digits = string.match(text, "^(-?)(%d+)$")
	if not digits then
		return text
	end
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return sign .. string.gsub(string.reverse(grouped), "^,", "")
end

function StatusGroup:AddBar(name, info)
	info = info or {}
	local row = self:_row(29)
	local color = info.Color or accentAt(self.Y + self.Height)
	label(row, info.Text or name, 14, UDim2.fromOffset(1, -2), UDim2.new(1, -1, 0, 18))
	local percent = label(row, "", 14, UDim2.new(1, -40, 0, -2), UDim2.fromOffset(40, 18), Enum.TextXAlignment.Right)
	themed[percent] = nil
	local amount = label(row, "", 14, UDim2.new(0, 60, 0, -2), UDim2.new(1, -94, 0, 18), Enum.TextXAlignment.Right, "DimText")
	local parts = box(row, UDim2.fromOffset(0, 14), UDim2.new(1, 0, 0, 11))
	local fill = make("Frame", { Name = "Value", Corner = 2 }, parts.Fill)
	local shade = gradient(fill, WHITE, WHITE)
	local cap = make("Frame", { Name = "Cap", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 2, 1, 0) }, fill)
	local mark = make("Frame", { Name = "Limit", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(2, 13), Visible = false }, parts.Fill)
	local bar = { Value = info.Value or 0, Max = info.Max or 100, Limit = info.Limit, Color = color }

	local function draw(duration)
		local fraction = bar.Max > 0 and math.clamp(bar.Value / bar.Max, 0, 1) or 0
		animate(fill, { Size = UDim2.fromScale(fraction, 1) }, duration or 0)
		cap.Visible = fraction > 0.01 and fraction < 1
		percent.Text = math.floor(fraction * 100 + 0.5) .. "%"
		amount.Text = info.ShowAmount and withCommas(bar.Value) .. " / " .. withCommas(bar.Max) or ""
		mark.Visible = bar.Limit ~= nil
		mark.Position = UDim2.fromScale(math.clamp((bar.Limit or 0) / math.max(bar.Max, 1e-6), 0, 1), 0.5)
		shade.Color = ColorSequence.new(darker(bar.Color), bar.Color)
		cap.BackgroundColor3 = mix(bar.Color, WHITE, 0.55)
		percent.TextColor3 = mix(bar.Color, WHITE, 0.2)
	end
	function bar:Set(value, maximum)
		self.Value = value
		self.Max = maximum or self.Max
		draw(0.35)
	end
	function bar:SetLimit(limit)
		self.Limit = limit
		draw()
	end
	function bar:SetColor(value)
		self.Color = value
		draw()
	end
	draw()
	return bar
end

function StatusGroup:AddRow(name, value)
	local row = self:_row(17)
	label(row, name, 14, UDim2.fromOffset(1, -1), UDim2.new(0.5, 0, 0, 18), nil, "SoftText")
	local text = label(row, tostring(value or ""), 14, UDim2.new(0.5, 0, 0, -1), UDim2.new(0.5, -1, 0, 18), Enum.TextXAlignment.Right)
	local entry = { Value = value }
	function entry:Set(newValue)
		self.Value = newValue
		text.Text = tostring(newValue)
	end
	return entry
end

local StatusPanel = {}
StatusPanel.__index = StatusPanel

function StatusPanel:AddGroup(title)
	local group = setmetatable({ Panel = self, Height = 0, Y = 0, Title = title }, StatusGroup)
	group.Parts = groupFrame(self.Holder, 0)
	group.TitleLabel = label(group.Parts.Fill, title or "", 14, UDim2.fromOffset(4, 3), UDim2.new(1, -8, 0, 18))
	group.Body = sectionBody(group.Parts.Fill, 21)
	function group:SetTitle(value)
		self.TitleLabel.Text = value
	end
	table.insert(self.Groups, group)
	self:_layout()
	return group
end

function StatusPanel:_default()
	return self.Groups[1] or self:AddGroup("Stats")
end

function StatusPanel:AddState(...)
	return self:_default():AddState(...)
end

function StatusPanel:AddBar(...)
	return self:_default():AddBar(...)
end

function StatusPanel:AddRow(...)
	return self:_default():AddRow(...)
end

function StatusPanel:SetStatus(text)
	self.StatusLabel.Text = text or ""
	self.Separator.Visible = (text or "") ~= ""
end

function StatusPanel:SetCollapsed(collapsed)
	self.Collapsed = collapsed
	self.Arrow.SetUp(not collapsed)
	self:_layout(self.Ready)
end

function StatusPanel:SetVisible(visible)
	self.Frame.Visible = visible
end

function StatusPanel:_layout(smooth)
	local y = 0
	for _, group in self.Groups do
		group.Y = y
		local total = 23 + group.Height + 5
		group.Parts.Outline.Position = UDim2.fromOffset(0, y)
		group.Parts.Outline.Size = UDim2.new(1, 0, 0, total)
		group.Parts.Paint(accentAt(y))
		y += total + GROUP_GAP
	end
	local content = math.max(y - GROUP_GAP, 0)
	local viewport = viewportSize()
	local available = (viewport.Y - topInset()) / Library.Scale - 16
	local height = self.Collapsed and 30 or math.min(content + 50, available)
	self.Scroll.CanvasSize = UDim2.fromOffset(0, content)
	self.Height = height
	if not self.Collapsed then
		self.Page.Visible = true
	end
	animate(self.Frame, { Size = UDim2.fromOffset(STATUS_WIDTH, height) }, smooth and 0.25 or 0, function()
		self.Page.Visible = not self.Collapsed
	end)
	if not self.Moved then
		self.Frame.Position = UDim2.fromOffset(math.floor(viewport.X - (STATUS_WIDTH + 8) * Library.Scale), topInset() + 4)
	end
	keybindsChanged()
end

local KeybindList = {}
KeybindList.__index = KeybindList

function KeybindList:_row(index)
	local row = self.Rows[index]
	if not row then
		local frame = make("Frame", { Name = "Row", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 5 + (index - 1) * KEYBIND_ROW), Size = UDim2.new(1, 0, 0, KEYBIND_ROW) }, self.Body.Fill)
		row = {
			Frame = frame,
			Light = make("Frame", { Name = "Light", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.fromOffset(2, 0), Corner = 1 }, frame),
			Name = label(frame, "", 14, UDim2.fromOffset(11, 0), UDim2.new()),
			Mode = label(frame, "", 13, UDim2.new(), UDim2.new(), nil, "DimText"),
			Key = label(frame, "", 14, UDim2.new(), UDim2.new(), Enum.TextXAlignment.Right),
		}
		self.Rows[index] = row
	end
	return row
end

function KeybindList:Refresh()
	local shown = {}
	for _, option in keyPickers do
		local current = option.Id == nil or Library.Options[option.Id] == option
		if current and not option.Hidden and option.Value ~= "None" then
			table.insert(shown, option)
		end
	end

	local viewport = viewportSize() / Library.Scale
	local top = topInset() / Library.Scale + 4
	local names, modes, keys = 0, 0, 0
	for _, option in shown do
		names = math.max(names, textWidth(option:GetName(), 14))
		modes = math.max(modes, textWidth(option.Mode, 13))
		keys = math.max(keys, textWidth(option.Value, 14))
	end
	local width = math.max(math.min(names, KEYBIND_NAME_WIDTH) + modes + keys + 66, 150)

	local margin = math.huge
	for _, window in Library.Windows do
		if not window.Moved then
			margin = math.min(margin, window.Frame.Position.X.Offset / Library.Scale)
		end
	end
	local below
	if margin < width + 16 then
		for _, panel in Library.StatusPanels do
			if not panel.Moved and viewport.X >= SIDE_BY_SIDE_WIDTH then
				below = top + panel.Height + 8
			end
		end
	end

	local space = viewport.Y - (below or top) - KEYBIND_CHROME - 8
	local fits = math.max(math.floor(space / KEYBIND_ROW), 0)
	local count = math.min(#shown, fits)
	local crowded = margin < width + 16 and (not below or count < #shown)
	local extra = #shown - count
	if extra > 0 and count > 0 then
		extra += 1
	end

	for index = 1, math.max(#self.Rows, count) do
		local row = self:_row(index)
		row.Frame.Visible = index <= count
		if index <= count then
			local option = shown[index]
			local more = extra > 0 and index == count
			local on = not more and option:GetState()
			local token = on and "Text" or "DimText"
			local accent = accentAt((index - 1) * KEYBIND_ROW)
			row.Light.BackgroundColor3 = accent
			animate(row.Light, { Size = UDim2.fromOffset(2, on and KEYBIND_ROW - 8 or 0) }, 0.2)
			row.Name.Text = more and ("+%d more"):format(extra) or option:GetName()
			row.Name.Size = UDim2.new(1, -(modes + keys + 37), 1, 0)
			row.Mode.Text = more and "" or option.Mode
			row.Mode.Position = UDim2.new(1, -(modes + keys + 18), 0, 0)
			row.Mode.Size = UDim2.new(0, modes + 2, 1, 0)
			row.Key.Text = more and "" or option.Value
			row.Key.Position = UDim2.new(1, -(keys + 8), 0, 0)
			row.Key.Size = UDim2.new(0, keys + 2, 1, 0)
			themed[row.Name] = { TextColor3 = token }
			animate(row.Name, { TextColor3 = Library.Theme[token] }, 0.2)
			themed[row.Key] = nil
			animate(row.Key, { TextColor3 = on and mix(accent, WHITE, 0.25) or Library.Theme.SoftText }, 0.2)
		end
	end

	local height = KEYBIND_CHROME + count * KEYBIND_ROW
	self.Body.Paint(accentAt(0))
	local glide = self.Frame.Visible and 0.25 or 0
	animate(self.Frame, { Size = UDim2.fromOffset(width, height) }, glide)
	self.Frame.Visible = self.Visible and count > 0 and (self.Moved or not (crowded and Library.Visible and #Library.Windows > 0))
	if not self.Moved then
		local x = below and viewport.X - width - 8 or 8
		local y = below or math.max((viewport.Y - height) / 2, top)
		animate(self.Frame, { Position = UDim2.fromOffset(math.floor(x * Library.Scale), math.floor(y * Library.Scale)) }, glide)
	end
end

function KeybindList:SetVisible(visible)
	self.Visible = visible
	self:Refresh()
end

function KeybindList:SetTitle(title)
	self.TitleLabel.Text = title
end

local function automaticScale()
	local viewport = viewportSize()
	local floor = UserInputService.PreferredInput == Enum.PreferredInput.Touch and 1 or 0.9
	return math.clamp(math.min(viewport.Y / 864, viewport.X / 1100), floor, 2.5) * Library.UserScale
end

local function rescale()
	closePopup()
	settle()
	Library.Scale = automaticScale()
	for instance in scales do
		instance.Scale = Library.Scale
	end
	for _, window in Library.Windows do
		window:_resize()
	end
	for _, panel in Library.StatusPanels do
		panel:_layout()
	end
end

function Window:_show(visible)
	if self.Shown == visible then
		return
	end
	self.Shown = visible
	if visible then
		if not self.Frame.Visible then
			self.Pop.Scale = 0.88
			self.Frame.Visible = true
		end
		animate(self.Pop, { Scale = 1 }, 0.3)
	else
		animate(self.Pop, { Scale = 0.88 }, 0.12, function()
			self.Frame.Visible = false
		end)
	end
end

local function applyVisibility()
	for _, window in Library.Windows do
		window:_show(Library.Visible)
	end
	if menuButton then
		menuButton.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch and #Library.Windows > 0
	end
	keybindsChanged()
end

local function start(parent)
	if Library.Unloaded then
		error("[SutzUI] This copy was unloaded or replaced by a newer run, so this script stopped.", 3)
	end
	if screen then
		return
	end
	if not parent then
		parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
	local previous = parent:FindFirstChild("SutzUI")
	if previous then
		previous:Destroy()
	end

	screen = make("ScreenGui", {
		Name = "SutzUI",
		DisplayOrder = 100,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, screen)
	popupLayer = make("Frame", { Name = "Popups", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, screen)
	Library.Gui = screen
	Library.Scale = automaticScale()

	tooltip = box(popupLayer, UDim2.new(), UDim2.fromOffset(100, 22))
	tooltip.Border.Visible = false
	tooltip.Border.ZIndex = 10
	tooltip.Label = label(tooltip.Fill, "", 14, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
	newScale(tooltip.Border)

	local menu = box(root, UDim2.new(0.5, 0, 0, topInset() / 2), UDim2.fromOffset(64, 28), "TextButton")
	menuButton = menu.Border
	menuButton.AnchorPoint = Vector2.new(0.5, 0.5)
	menuButton.ZIndex = 20
	menuButton.Visible = false
	label(menu.Fill, "Menu", 14, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
	newScale(menuButton)
	menuButton.Activated:Connect(function()
		Library:Toggle()
	end)

	connect(UserInputService.InputBegan, function(input, processed)
		if pickingKey then
			local name = keyName(input)
			if name then
				local finish = pickingKey
				pickingKey = nil
				finish(name == "Escape" and "None" or name)
			end
			return
		end
		if processed or UserInputService:GetFocusedTextBox() then
			return
		end
		local bind = Library.ToggleKeybind
		local pressed
		if bind and bind.Value ~= "None" then
			pressed = keyName(input) == bind.Value
		else
			pressed = input.KeyCode == Library.ToggleKey
		end
		if pressed then
			Library:Toggle()
			return
		end
		for _, option in Library.Options do
			if option.Input then
				option:Input(input, true)
			end
		end
	end)
	connect(UserInputService.InputEnded, function(input)
		for _, option in Library.Options do
			if option.Input and option.Mode == "Hold" and option.State then
				option:Input(input, false)
			end
		end
	end)
	connect(UserInputService:GetPropertyChangedSignal("PreferredInput"), function()
		rescale()
		applyVisibility()
	end)

	local cameraConnection
	local function watchCamera()
		if cameraConnection then
			cameraConnection:Disconnect()
		end
		local camera = Workspace.CurrentCamera
		if camera then
			cameraConnection = connect(camera:GetPropertyChangedSignal("ViewportSize"), rescale)
		end
	end
	watchCamera()
	connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)

	screen.Destroying:Connect(function()
		Library:Unload()
	end)
	screen.Parent = parent
end

function Library:CreateWindow(info)
	info = type(info) == "string" and { Title = info } or info or {}
	start(info.Parent)
	self.ToggleKey = info.ToggleKey or self.ToggleKey
	local window = setmetatable({
		Tabs = {},
		TabList = {},
		TabOffset = 0,
		WantedWidth = info.Width or WINDOW_WIDTH,
		WantedHeight = info.Height or WINDOW_HEIGHT,
	}, Window)

	local frame, fill, pop = accentFrame(root, "Window")
	window.Frame = frame
	window.Pop = pop
	frame.Visible = false
	local handle = button(fill, UDim2.new(), UDim2.new(1, 0, 0, 24))
	handle.Selectable = false
	makeDraggable(handle, frame, function()
		window.Moved = true
	end)
	window.TitleLabel = label(fill, "", 16, UDim2.fromOffset(5, 2), UDim2.new(1, -10, 0, 22))
	window.Separator = label(fill, "|", 16, UDim2.new(), UDim2.fromOffset(8, 22), nil, "DimText")
	window.SubtitleLabel = label(fill, "", 16, UDim2.new(), UDim2.new(1, -120, 0, 22))
	window.Footer = label(fill, info.Version or "", 14, UDim2.new(1, -86, 0, 2), UDim2.fromOffset(80, 22), Enum.TextXAlignment.Right, "DimText")
	window:SetTitle(info.Title or "Menu", info.Subtitle)

	local outline = make("Frame", { Name = "Body", Position = UDim2.fromOffset(7, 24), Size = UDim2.new(1, -14, 1, -31), Corner = 3, Theme = { BackgroundColor3 = "Outline" } }, fill)
	local border = make("Frame", { BackgroundColor3 = BLACK, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 3 }, outline)
	local inner = make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 2, Theme = { BackgroundColor3 = "Background" } }, border)
	local page = make("Frame", { Name = "PageOutline", Position = UDim2.fromOffset(7, 29), Size = UDim2.new(1, -14, 1, -36), Corner = 2, Theme = { BackgroundColor3 = "Outline" } }, inner)
	window.Page = make("Frame", { Name = "Page", ClipsDescendants = true, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 2, Theme = { BackgroundColor3 = "Main" } }, page)
	window.TabBar = make("ScrollingFrame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(7, 7),
		Size = UDim2.new(1, -14, 0, 23),
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		Selectable = false,
		ZIndex = 2,
	}, inner)

	table.insert(self.Windows, window)
	window:_resize()
	applyVisibility()
	return window
end

function Library:CreateStatusPanel(info)
	info = type(info) == "string" and { Title = info } or info or {}
	start(info.Parent)
	local panel = setmetatable({ Groups = {}, Collapsed = false }, StatusPanel)
	local frame, fill = accentFrame(root, "StatusPanel")
	panel.Frame = frame
	frame.ZIndex = 5
	local title = info.Title or "Live Status"
	local handle = button(fill, UDim2.new(), UDim2.new(1, -30, 0, 26))
	handle.Selectable = false
	makeDraggable(handle, frame, function()
		panel.Moved = true
	end)
	local x = 5 + textWidth(title, 16)
	panel.TitleLabel = label(fill, title, 16, UDim2.fromOffset(5, 2), UDim2.fromOffset(x, 22))
	panel.Separator = label(fill, "|", 16, UDim2.fromOffset(x + 7, 2), UDim2.fromOffset(8, 22), nil, "DimText")
	panel.StatusLabel = label(fill, "", 16, UDim2.fromOffset(x + 23, 2), UDim2.new(1, -(x + 48), 0, 22), nil, "DimText")
	panel.Arrow = chevron(fill, UDim2.new(1, -14, 0, 13))
	panel.Arrow.SetColor(Library.Theme.DimText)
	local collapse = button(fill, UDim2.new(1, -30, 0, 0), UDim2.fromOffset(30, 26))
	collapse.Activated:Connect(function()
		panel:SetCollapsed(not panel.Collapsed)
	end)

	panel.Page = make("Frame", { Name = "PageOutline", Position = UDim2.fromOffset(7, 24), Size = UDim2.new(1, -14, 1, -31), Corner = 3, Theme = { BackgroundColor3 = "Outline" } }, fill)
	local page = make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), Corner = 3, Theme = { BackgroundColor3 = "Main" } }, panel.Page)
	panel.Scroll = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -8, 1, -12),
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 2,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false,
		Theme = { ScrollBarImageColor3 = "Outline" },
	}, page)
	panel.Holder = make("Frame", { Name = "Groups", BackgroundTransparency = 1, Size = UDim2.new(1, -4, 1, 0) }, panel.Scroll)

	if info.Position then
		frame.Position = info.Position
		panel.Moved = true
	end
	table.insert(self.StatusPanels, panel)
	panel:SetStatus(info.Status)
	local collapsed = info.Collapsed
	if collapsed == nil then
		collapsed = viewportSize().X / Library.Scale < WINDOW_WIDTH + STATUS_WIDTH * 2
	end
	panel:SetCollapsed(collapsed)
	panel.Ready = true
	for _, window in self.Windows do
		window:_resize()
	end
	return panel
end

function Library:CreateKeybindList(info)
	info = type(info) == "string" and { Title = info } or info or {}
	start(info.Parent)
	if self.KeybindList then
		return self.KeybindList
	end
	local list = setmetatable({ Rows = {}, Visible = info.Visible ~= false }, KeybindList)
	local frame, fill = accentFrame(root, "KeybindList")
	list.Frame = frame
	frame.ZIndex = 5
	list.TitleLabel = label(fill, info.Title or "Keybinds", 16, UDim2.fromOffset(5, 2), UDim2.new(1, -10, 0, 22))
	local handle = button(fill, UDim2.new(), UDim2.new(1, 0, 0, 26))
	handle.Selectable = false
	makeDraggable(handle, frame, function()
		list.Moved = true
	end)
	list.Body = groupFrame(fill, 24)
	list.Body.Outline.Position = UDim2.fromOffset(6, 24)
	list.Body.Outline.Size = UDim2.new(1, -12, 1, -30)
	if info.Position then
		frame.Position = info.Position
		list.Moved = true
	end
	self.KeybindList = list
	list:Refresh()
	return list
end

local toasts = {}

local function layoutToasts()
	local y = topInset() + 8
	for _, toast in toasts do
		animate(toast.Frame, { Position = UDim2.fromOffset(12, y) }, 0.3)
		y += (toast.Height + 6) * Library.Scale
	end
end

function Library:Notify(info, duration)
	if self.Unloaded then
		return
	end
	info = type(info) == "string" and { Text = info } or info
	start(info.Parent)
	local lines = wrapText(info.Text or "", 44)
	local longest = info.Title and charCount(info.Title) or 0
	for _, line in lines do
		longest = math.max(longest, charCount(line))
	end
	local top = info.Title and 20 or 4
	local height = top + #lines * 15.4 + 7
	local width = longest * 7 + 22
	local parts = box(popupLayer, UDim2.fromOffset(-width * self.Scale, 60), UDim2.fromOffset(width, height))
	newScale(parts.Border)
	make("Frame", { Name = "Accent", Size = UDim2.new(0, 3, 1, 0), Corner = 1, BackgroundColor3 = info.Color or accentAt(0) }, parts.Fill)
	if info.Title then
		label(parts.Fill, info.Title, 14, UDim2.fromOffset(9, 2), UDim2.new(1, -12, 0, 18))
	end
	local body = label(parts.Fill, table.concat(lines, "\n"), 14, UDim2.fromOffset(9, top), UDim2.new(1, -9, 0, #lines * 15.4 + 2), nil, info.Title and "SoftText" or "Text")
	body.TextTruncate = Enum.TextTruncate.None
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.LineHeight = 1.1
	local toast = { Frame = parts.Border, Height = height }
	table.insert(toasts, toast)
	layoutToasts()
	task.delay(duration or info.Duration or 4, function()
		if Library.Unloaded then
			return
		end
		local index = table.find(toasts, toast)
		if index then
			table.remove(toasts, index)
			local away = UDim2.fromOffset(-(width + 12) * Library.Scale, toast.Frame.Position.Y.Offset)
			animate(toast.Frame, { Position = away }, 0.2, function()
				discard(toast.Frame)
			end, Enum.EasingStyle.Quad)
			layoutToasts()
		end
	end)
end

function Library:Toggle(visible)
	if visible == nil then
		visible = not self.Visible
	end
	self.Visible = visible
	closePopup()
	hideTooltip()
	applyVisibility()
end

function Library:SetScale(multiplier)
	self.UserScale = math.clamp(multiplier, 0.5, 2)
	if screen then
		rescale()
	end
end

function Library:SetAnimations(enabled)
	self.Animations = enabled
	if not enabled then
		settle()
	end
end

function Library:SetTheme(changes)
	for key, value in changes do
		self.Theme[key] = value
	end
	settle()
	for instance, entry in themed do
		if type(entry) == "function" then
			entry()
		else
			applyTheme(instance, entry)
		end
	end
	for _, window in self.Windows do
		window:_paintTabs()
		for _, tab in window.TabList do
			tab:Layout()
		end
	end
	for _, panel in self.StatusPanels do
		panel.Arrow.SetColor(self.Theme.DimText)
		panel:_layout()
	end
	keybindsChanged()
end

function Library:GetConfig(filter)
	local values = {}
	for _, store in { self.Toggles, self.Options } do
		for id, option in store do
			if filter and not filter(id) then
				continue
			end
			local value = option.Value
			if option.Type == "ColorPicker" then
				value = value:ToHex()
			end
			values[tostring(id)] = { Type = option.Type, Value = value, Mode = option.Mode }
		end
	end
	return HttpService:JSONEncode(values)
end

function Library:LoadConfig(text, filter)
	local ok, values = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	if not ok or type(values) ~= "table" then
		return false
	end
	for _, store in { self.Toggles, self.Options } do
		for id, option in store do
			local entry = values[tostring(id)]
			if type(entry) == "table" and entry.Type == option.Type and (not filter or filter(id)) then
				option:SetValue(entry.Value, entry.Mode)
			end
		end
	end
	return true
end

local memory = {}
local hasFiles = type(writefile) == "function"
	and type(readfile) == "function"
	and type(isfile) == "function"
	and type(delfile) == "function"
	and type(isfolder) == "function"
	and type(makefolder) == "function"
	and type(listfiles) == "function"

local Storage = { Permanent = hasFiles }
Library.Storage = Storage

function Storage.CleanName(name)
	name = string.match(tostring(name or ""), "^%s*(.-)%s*$")
	if name == "" then
		return nil, "Type a name first."
	elseif #name > 40 then
		return nil, "Use 40 characters or fewer."
	elseif string.find(name, "[^%w _%-]") then
		return nil, "Use only letters, numbers, spaces, - and _."
	end
	return name
end

function Storage.Write(path, text)
	if not hasFiles then
		memory[path] = text
		return true
	end
	return pcall(function()
		local folder = ""
		for part in string.gmatch(path, "([^/]+)/") do
			folder ..= part
			if not isfolder(folder) then
				makefolder(folder)
			end
			folder ..= "/"
		end
		writefile(path, text)
	end)
end

function Storage.Read(path)
	if not hasFiles then
		return memory[path]
	end
	local ok, text = pcall(function()
		return isfile(path) and readfile(path) or nil
	end)
	return ok and text or nil
end

function Storage.Delete(path)
	if not hasFiles then
		memory[path] = nil
		return true
	end
	return pcall(function()
		if isfile(path) then
			delfile(path)
		end
	end)
end

function Storage.List(folder)
	local paths = {}
	if hasFiles then
		pcall(function()
			if isfolder(folder) then
				paths = listfiles(folder)
			end
		end)
	else
		for path in memory do
			if string.sub(path, 1, #folder + 1) == folder .. "/" then
				table.insert(paths, path)
			end
		end
	end
	local names = {}
	for _, path in paths do
		local name = string.match(path, "([^/\\]+)%.json$")
		if name then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

function Library:BuildMenuSection(tab)
	local section = tab:AddLeftGroupbox("Menu")
	section:AddLabel("Menu key"):AddKeyPicker("MenuKeybind", { Default = self.ToggleKey.Name, Mode = "Press", NoUI = true })
	self.ToggleKeybind = self.Options.MenuKeybind
	section:AddLabel("Unload key"):AddKeyPicker("UnloadKeybind", { Default = "None", Mode = "Press", NoUI = true })
	self.Options.UnloadKeybind:OnClick(function()
		self:Unload()
	end)
	local list = self:CreateKeybindList()
	section:AddToggle("ShowKeybinds", {
		Text = "Show keybinds",
		Default = UserInputService.PreferredInput ~= Enum.PreferredInput.Touch,
		Tooltip = "A small list of your keys and which are on",
	}):OnChanged(function(visible)
		list:SetVisible(visible)
	end)
	section:AddToggle("SmoothAnimations", {
		Text = "Smooth animations",
		Default = self.Animations,
		Callback = function(enabled)
			self:SetAnimations(enabled)
		end,
	})
	section:AddDropdown("MenuSize", {
		Text = "Menu size",
		Values = { "75%", "100%", "125%", "150%" },
		Default = "100%",
		Callback = function(size)
			self:SetScale(tonumber(string.match(size, "%d+")) / 100)
		end,
	})
	section:AddButton({
		Text = "Unload",
		Risky = true,
		DoubleClick = true,
		Tooltip = "Removes the menu until you run the script again",
		Callback = function()
			self:Unload()
		end,
	})
	return section
end

function Library:OnUnload(callback)
	table.insert(unloadCallbacks, callback)
end

function Library:Unload()
	if self.Unloaded then
		return
	end
	self.Unloaded = true
	if shared.SutzUI == self then
		shared.SutzUI = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, callback in unloadCallbacks do
		task.spawn(callback)
	end
	for _, running in tweens do
		for _, entry in running do
			entry.Tween:Cancel()
		end
	end
	tweens = {}
	if screen then
		screen:Destroy()
	end
	table.clear(themed)
	table.clear(scales)
end

local older = shared.SutzUI
if type(older) == "table" and type(older.Unload) == "function" then
	local ok, problem = pcall(older.Unload, older)
	if not ok then
		warn("[SutzUI] The older menu did not unload cleanly: " .. tostring(problem))
	end
end
shared.SutzUI = Library

return Library
