local harness = require("./harness")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local task = require("@lune/task")
local V2, V3, Enum = roblox.Vector2, roblox.Vector3, roblox.Enum
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 print("FAIL", name, detail or "") end
end
local function fire(instance, name, ...) harness.signalOf(instance, name):Fire(...) end
local function find(parent, text)
	for _, d in parent:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == text then return d end
	end
end
local function press(session, target, from, to, touch)
	local kind = touch and Enum.UserInputType.Touch or Enum.UserInputType.MouseButton1
	local input = { UserInputType = kind, KeyCode = { Name = "Unknown" }, Position = from, Changed = harness.newSignal(), UserInputState = Enum.UserInputState.Begin }
	fire(target, "InputBegan", input)
	if to then
		if touch then input.Position = to session.Input.InputChanged:Fire(input)
		else session.Input.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = to }) end
	end
	input.UserInputState = Enum.UserInputState.End
	input.Changed:Fire()
end
local function key(session, name, processed, up)
	session.Input[up and "InputEnded" or "InputBegan"]:Fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode[name] }, processed or false)
end

local ok, problem = xpcall(function()
local s = harness.load(V2.new(1920, 1080), "KeyboardAndMouse")
local L = s.Library
local T, O = L.Toggles, L.Options
harness.dump(s, "tests/_pc.json")

local count, seen = 0, nil
T.CenterDot:OnChanged(function(v) count += 1 seen = v end)
check("OnChanged runs at once", count == 1 and seen == false)
fire(T.CenterDot.Element.Frame:FindFirstChildOfClass("TextButton"), "Activated")
check("click toggles", T.CenterDot.Value == true and count == 2)
T.CenterDot:SetValue(true)
check("same value does not fire", count == 2)

local bar = O.CrosshairSize.Element.Frame:FindFirstChildOfClass("TextButton")
local function at(target, fx) return V3.new(target.TestPosition.X + target.TestSize.X * fx, target.TestPosition.Y + 4, 0) end
press(s, bar, at(bar, 0.5))
check("slider click", math.abs(O.CrosshairSize.Value - 50) <= 1, O.CrosshairSize.Value)
press(s, bar, at(bar, 0.5), at(bar, 3))
check("slider drag clamps", O.CrosshairSize.Value == 100)
O.CrosshairSize:SetValue("abc")
check("slider ignores bad value", O.CrosshairSize.Value == 100)
press(s, bar, at(bar, 0.2), at(bar, 0.2) + V3.new(0, 30, 0), true)
check("touch scroll leaves slider alone", O.CrosshairSize.Value == 100, O.CrosshairSize.Value)
press(s, bar, at(bar, 0.2), at(bar, 0.4), true)
check("touch drag moves slider", math.abs(O.CrosshairSize.Value - 40) <= 1, O.CrosshairSize.Value)
local tab = L.Windows[1].Tabs.Visuals
check("scrolling back on", tab.LeftScroll.ScrollingEnabled and tab.RightScroll.ScrollingEnabled)
s.Input.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = at(bar, 0.9) })
check("slider released", math.abs(O.CrosshairSize.Value - 40) <= 1)

local function popup() return s.Gui.SutzUI.Popups end
local field = O.Character.Element.Frame:FindFirstChildOfClass("TextButton")
fire(field, "Activated")
check("dropdown opens", find(popup(), "Wizard") ~= nil)
harness.dump(s, "tests/_dropdown.json")
fire(find(popup(), "Wizard").Parent, "Activated")
check("dropdown picks and closes", O.Character.Value == "Wizard" and find(popup(), "Wizard") == nil)
O.Character:SetValue("Nope")
check("dropdown ignores unknown", O.Character.Value == "Wizard")
fire(O.Parts.Element.Frame:FindFirstChildOfClass("TextButton"), "Activated")
fire(find(popup(), "Legs").Parent, "Activated")
fire(find(popup(), "Head").Parent, "Activated")
check("multi dropdown", O.Parts.Value.Legs and not O.Parts.Value.Head and O.Parts.Value.Torso)
L:Toggle() check("hide closes popup", find(popup(), "Legs") == nil and not L.Windows[1].Frame.Visible) L:Toggle()

local slider = O.TrailTransparency.Element
check("ShowIf shown", slider.Frame.Visible)
T.Trail:SetValue(false) task.wait(0.02)
check("ShowIf hides", not slider.Frame.Visible)
local before = T.CustomCharacter.Element.Frame.Position.Y.Offset
T.Trail:SetValue(true) task.wait(0.02)
check("ShowIf moves the rest", T.CustomCharacter.Element.Frame.Position.Y.Offset > before)

local arrows = T.QuestArrows.Value
key(s, "Q") check("keybind flips toggle", T.QuestArrows.Value == not arrows)
key(s, "Q", true) check("typing does not trigger keybind", T.QuestArrows.Value == not arrows)
local clicks = 0 O.ScreenshotKey:OnClick(function() clicks += 1 end)
key(s, "P") key(s, "P") check("press mode", clicks == 2)
fire(find(L.Windows[1].Frame, "P").Parent.Parent.Parent, "Activated") key(s, "RightShift")
check("rebind takes the key", O.ScreenshotKey.Value == "RightShift" and L.Visible)
O.ScreenshotKey:SetValue("P")
key(s, "RightShift") check("toggle key hides", not L.Visible) key(s, "RightShift")
O.ScreenshotKey:SetValue("H", "Hold")
key(s, "H") check("hold on", O.ScreenshotKey:GetState()) key(s, "H", false, true) check("hold off", not O.ScreenshotKey:GetState())

local swatch
for _, d in T.Crosshair.Element.Frame:GetChildren() do if d.Name == "Color" then swatch = d end end
fire(swatch, "Activated")
check("color popup opens", find(popup(), "Color") ~= nil)
harness.dump(s, "tests/_color.json")
local map = find(popup(), "Color").Parent:FindFirstChildOfClass("TextButton")
local a, z = map.TestPosition, map.TestSize
press(s, map, V3.new(a.X + 1, a.Y + 1, 0))
check("color drag to white", O.CrosshairColor.Value:ToHex() == "ffffff", O.CrosshairColor.Value:ToHex())
O.CrosshairColor:SetValue("00ff00") check("color from hex", O.CrosshairColor.Value:ToHex() == "00ff00")
fire(popup():FindFirstChild("Button"), "Activated") check("outside click closes", find(popup(), "Color") == nil)

local config = L:GetConfig()
T.Bloom:SetValue(true) O.Saturation:SetValue(5) O.CrosshairColor:SetValue("0000ff") O.Parts:SetValue({ "Head" }) O.Character:SetValue("Knight")
check("config loads", L:LoadConfig(config))
check("config restores", not T.Bloom.Value and O.Saturation.Value == 65 and O.CrosshairColor.Value:ToHex() == "00ff00" and O.Parts.Value.Legs and O.Character.Value == "Wizard")
check("bad config refused", L:LoadConfig("{oops") == false)

fire(find(s.Gui, "Reset").Parent.Parent.Parent, "Activated") task.wait(0.02)
check("button runs", O.Saturation.Value == 50)
fire(find(s.Gui, "Apply").Parent.Parent.Parent, "Activated") task.wait(0.02)
check("notification shows", find(popup(), "Applied") ~= nil)
local frame = L.Windows[1].Frame
local start = frame.Position
local handle = frame.Pop.Edge.Fill.Button
press(s, handle, V3.new(700, 200, 0), V3.new(760, 230, 0))
check("window drags", frame.Position.X.Offset == start.X.Offset + 60 and frame.Position.Y.Offset == start.Y.Offset + 30)
press(s, handle, V3.new(700, 200, 0), V3.new(9000, 9000, 0))
check("window stays reachable", frame.Position.X.Offset <= 1860 and frame.Position.Y.Offset <= 1050)
L:SetTheme({ Accents = { roblox.Color3.fromHex("33c4ff"), roblox.Color3.fromHex("5fff5f") } }) task.wait(0.02)
frame.Position = start harness.dump(s, "tests/_theme.json")
fire(L.StatusPanels[1].Frame.Pop.Edge.Fill:GetChildren()[1], "Activated")
L.StatusPanels[1]:SetCollapsed(true) check("status collapses", L.StatusPanels[1].Frame.Size.Y.Offset == 30)
local gone = false L:OnUnload(function() gone = true end)
L:Unload() L:Unload()
check("unload cleans up", gone and s.Gui:FindFirstChild("SutzUI") == nil)
local left = 0 for _ in s.Input.InputBegan.Handlers do left += 1 end
check("no listeners left", left == 0, left)

for name, v in { phone = V2.new(844, 390), portrait = V2.new(390, 844), laptop = V2.new(1366, 768) } do
	local p = harness.load(v, name == "laptop" and "KeyboardAndMouse" or "Touch")
	task.wait(0.05)
	local f = p.Library.Windows[1].Frame
	local pos, size = f.TestPosition, f.TestSize
	check(name .. " fits", pos.X >= 0 and pos.Y >= 0 and pos.X + size.X <= v.X and pos.Y + size.Y <= v.Y, `{pos} {size}`)
	local function overlap(x, y)
		local a, b, c, d = x.TestPosition, x.TestSize, y.TestPosition, y.TestSize
		return a.X < c.X + d.X and c.X < a.X + b.X and a.Y < c.Y + d.Y and c.Y < a.Y + b.Y
	end
	local panel = p.Library.StatusPanels[1].Frame
	check(name .. " panel clear of window", not overlap(f, panel), `{f.TestPosition} {f.TestSize} / {panel.TestPosition}`)
	local menu = p.Gui.SutzUI.Root.Box
	check(name .. " menu button", menu.Visible == (name ~= "laptop") and not (menu.Visible and (overlap(menu, f) or overlap(menu, panel))))
	harness.dump(p, "tests/_" .. name .. ".json")
	p.Library:Unload()
end
end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not ok then failed += 1 print("ERROR", problem) end
local again, againTrouble = xpcall(function()
	local r = harness.load(V2.new(1920, 1080), "KeyboardAndMouse", {})
	local function menus()
		local n = 0
		for _, child in r.Gui:GetChildren() do if child.Name == "SutzUI" then n += 1 end end
		return n
	end
	local function listeners()
		local n = 0
		for _, signal in { r.Input.InputBegan, r.Input.InputEnded, r.Input.InputChanged, r.Players.PlayerAdded, r.Players.PlayerRemoving } do
			for _ in signal.Handlers do n += 1 end
		end
		return n
	end
	local first, baseline = r.Library, listeners()
	local order = {}
	first:OnUnload(function() table.insert(order, r.Environment.shared.SutzUI == nil and "old cleaned" or "late") end)
	local old = first
	for i = 1, 5 do
		local new = r.Rerun()
		table.insert(order, "new ready")
		check("run " .. i .. " replaces the last", new ~= old and old.Unloaded and not new.Unloaded and menus() == 1 and new.Gui.Parent == r.Gui)
		old = new
	end
	check("old cleans up before new starts", order[1] == "old cleaned" and order[2] == "new ready" and #order == 6, table.concat(order, ","))
	check("no listeners pile up", listeners() == baseline, `{baseline} {listeners()}`)
	local newValue, oldValue = old.Toggles.QuestArrows.Value, first.Toggles.QuestArrows.Value
	key(r, "Q") check("only the new menu hears keys", old.Toggles.QuestArrows.Value ~= newValue and first.Toggles.QuestArrows.Value == oldValue)

	local slow = r.LoadLibrary()
	check("loading replaces the menu", old.Unloaded and menus() == 0)
	local latest = r.Rerun()
	local ok, message = pcall(function() slow:CreateWindow("Slow") end)
	check("a slow older run cannot take over", not ok and tostring(message):find("newer run") ~= nil and menus() == 1 and not latest.Unloaded)
	latest.Unload = function() latest.Unloaded = true error("broken on purpose") end
	local final = r.Rerun()
	local warned = table.remove(harness.Errors)
	check("a broken cleanup cannot block it", not final.Unloaded and menus() == 1 and tostring(warned):find("did not unload cleanly") ~= nil)
	final:Unload()
	check("normal unload clears the record", r.Environment.shared.SutzUI == nil and menus() == 0)
	local plain = roblox.Instance.new("ScreenGui") plain.Name = "SutzUI" plain.Parent = r.Gui
	local after = r.Rerun() check("menus from older versions go too", menus() == 1) after:Unload()
end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not again then failed += 1 print("ERROR", againTrouble) end
local moved, moveTrouble = xpcall(function()
	local m = harness.load(V2.new(1920, 1080), "KeyboardAndMouse")
	local lib, opt, tog = m.Library, m.Library.Options, m.Library.Toggles
	local window = lib.Windows[1]
	local popups = m.Gui.SutzUI.Popups
	local function run(seconds) for _ = 1, math.ceil(seconds / 0.02) do harness.step(0.02) end end
	local function count() local n = 0 for _ in harness.Playing do n += 1 end return n end
	harness.Hold = true

	local fill = opt.CrosshairSize.Element.Frame:FindFirstChildOfClass("TextButton").Outline.Fill.Value
	opt.CrosshairSize:SetValue(87) harness.step(0.03)
	check("slider glides", opt.CrosshairSize.Value == 87 and fill.Size.X.Scale > 0.07 and fill.Size.X.Scale < 0.87, fill.Size)
	run(0.3) check("slider lands", math.abs(fill.Size.X.Scale - 0.87) < 0.001)

	local light = tog.CenterDot.Element.Frame.Box.Outline.Fill
	for _ = 1, 7 do tog.CenterDot:SetValue(not tog.CenterDot.Value) harness.step(0.03) end
	run(0.5)
	check("toggle spam ends right", tog.CenterDot.Value and light.On.BackgroundTransparency == 0 and light.Tick.UIScale.Scale == 1)

	lib:Toggle() harness.step(0.04)
	check("window shrinks before hiding", window.Frame.Visible and window.Pop.Scale < 1)
	lib:Toggle() run(0.5)
	check("reopen while closing", window.Frame.Visible and window.Pop.Scale == 1)
	lib:Toggle() run(0.3) check("window hides", not window.Frame.Visible)
	lib:Toggle() run(0.5) check("window returns", window.Frame.Visible and window.Pop.Scale == 1)

	window:SelectTab("Settings") harness.step(0.04)
	check("page slides", window.Current.Page.Position.X.Offset > 0)
	window:SelectTab("Player") harness.step(0.04) window:SelectTab("Visuals") run(0.5)
	local shown = 0
	for _, t in window.TabList do if t.Page.Visible then shown += 1 end end
	check("fast tab switching", shown == 1 and window.Current.Title == "Visuals" and window.Current.Page.Position.X.Offset == 0)

	local below = tog.CustomCharacter.Element.Frame
	local y = below.Position.Y.Offset
	tog.Trail:SetValue(false) task.wait(0.02) harness.step(0.03)
	check("rows glide", below.Position.Y.Offset < y and below.Position.Y.Offset > y - 32, below.Position)
	run(0.5) check("rows land", below.Position.Y.Offset == y - 32, below.Position)
	tog.Trail:SetValue(true) task.wait(0.02) run(0.5)

	local field = opt.Character.Element.Frame:FindFirstChildOfClass("TextButton")
	local parts = opt.Parts.Element.Frame:FindFirstChildOfClass("TextButton")
	fire(field, "Activated") harness.step(0.04)
	local menu = find(popups, "Wizard")
	check("dropdown unrolls", menu ~= nil and popups.Button.Box.Size.Y.Offset < 64)
	fire(popups.Button, "Activated") harness.step(0.02)
	fire(parts, "Activated") run(0.5)
	check("swap dropdowns", find(popups, "Wizard") == nil and find(popups, "Legs") ~= nil)
	lib:SetTheme({ Text = roblox.Color3.fromHex("ff00ff") }) run(0.5)
	fire(popups.Button, "Activated") run(0.5) check("dropdown removed", find(popups, "Legs") == nil)

	tog.CenterDot:SetValue(false) harness.step(0.02)
	lib:SetTheme({ Text = roblox.Color3.fromHex("ffffff"), SoftText = roblox.Color3.fromHex("112233") }) task.wait(0.02) run(0.5)
	check("theme change mid-animation", tog.CenterDot.TextLabel.TextColor3:ToHex() == "112233", tog.CenterDot.TextLabel.TextColor3:ToHex())

	local panel = lib.StatusPanels[1]
	panel:SetCollapsed(true) harness.step(0.04)
	check("panel folds", panel.Page.Visible and panel.Frame.Size.Y.Offset > 30)
	panel:SetCollapsed(false) run(0.5) check("panel reopens", panel.Page.Visible and panel.Frame.Size.Y.Offset == panel.Height)

	lib:Notify("One", 0.05) harness.step(0.02) task.wait(0.1) run(0.6)
	check("notification leaves", find(popups, "One") == nil)

	tog.SmoothAnimations:SetValue(false)
	check("animations off finishes all", count() == 0)
	opt.CrosshairSize:SetValue(10) lib:Toggle(false)
	check("animations off is instant", count() == 0 and math.abs(fill.Size.X.Scale - 0.1) < 0.001 and not window.Frame.Visible)
	tog.SmoothAnimations:SetValue(true) lib:Toggle(true) harness.step(0.04)
	tog.CenterDot:SetValue(true) fire(field, "Activated")
	lib:Unload() check("unload mid-animation", count() == 0 and m.Gui:FindFirstChild("SutzUI") == nil)
	harness.Hold = false
end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not moved then failed += 1 harness.Hold = false print("ERROR", moveTrouble) end
local listed, listTrouble = xpcall(function()
	local k = harness.load(V2.new(1920, 1080), "KeyboardAndMouse")
	local lib, opt, tog = k.Library, k.Library.Options, k.Library.Toggles
	local list = lib.KeybindList
	local function row(name)
		for _, r in list.Rows do
			if r.Frame.Visible and r.Name.Text == name then return r end
		end
	end
	local function overlap(x, y)
		local a, b, c, d = x.TestPosition, x.TestSize, y.TestPosition, y.TestSize
		return a.X < c.X + d.X and c.X < a.X + b.X and a.Y < c.Y + d.Y and c.Y < a.Y + b.Y
	end
	check("keybind list shows", list.Frame.Visible and row("Quest Arrows") and row("Screenshot key"))
	check("menu keys hidden from list", not row("Menu key") and not row("Unload key"))
	check("list clear of window", not overlap(list.Frame, lib.Windows[1].Frame) and list.Frame.TestPosition.X >= 0)
	check("linked toggle lit", row("Quest Arrows").Light.Size.Y.Offset > 0 and opt.QuestArrowKey:GetState())
	tog.QuestArrows:SetValue(false) task.wait(0.02)
	check("mouse toggle updates list and state", row("Quest Arrows").Light.Size.Y.Offset == 0 and not opt.QuestArrowKey:GetState())
	key(k, "Q") task.wait(0.02)
	check("key lights list", row("Quest Arrows").Light.Size.Y.Offset > 0 and tog.QuestArrows.Value)
	opt.ScreenshotKey:SetValue("H", "Hold") key(k, "H") task.wait(0.02)
	check("hold lights", row("Screenshot key").Light.Size.Y.Offset > 0 and row("Screenshot key").Key.Text == "H" and row("Screenshot key").Mode.Text == "Hold")
	key(k, "H", false, true) task.wait(0.02)
	check("release goes dark", row("Screenshot key").Light.Size.Y.Offset == 0)
	harness.dump(k, "tests/_keybinds.json")
	key(k, "RightShift") task.wait(0.02)
	check("list stays when menu hides", list.Frame.Visible and not lib.Windows[1].Frame.Visible)
	key(k, "RightShift")
	opt.ScreenshotKey:SetValue("None") task.wait(0.02)
	check("cleared key leaves list", not row("Screenshot key"))
	tog.ShowKeybinds:SetValue(false) check("list turns off", not list.Frame.Visible)
	tog.ShowKeybinds:SetValue(true) check("list turns on", list.Frame.Visible)
	local many = lib.Windows[1].Tabs.World:AddLeftGroupbox("Many")
	for i = 1, 70 do many:AddLabel("Bind " .. i):AddKeyPicker("Bind" .. i, { Default = "Z" }) end
	task.wait(0.02)
	local f = list.Frame
	check("long list fits", f.TestPosition.Y >= 0 and f.TestPosition.Y + f.TestSize.Y <= 1080)
	local last = list.Rows[#list.Rows].Name.Text
	check("long list counts the rest", last == ("+%d more"):format(71 - #list.Rows + 1), last)
	local handle = f.Pop.Edge.Fill.Button
	press(k, handle, V3.new(20, 300, 0), V3.new(120, 300, 0))
	check("list drags", list.Moved)
	lib:Notify("Short", 0.05) lib:Notify("Shorter", 0.1)
	lib:Unload()
	check("notify after unload is ignored", pcall(lib.Notify, lib, "Late"))
	task.wait(0.2)

	for name, v in { phone = V2.new(844, 390), portrait = V2.new(390, 844), laptop = V2.new(1366, 768), small = V2.new(1024, 600) } do
		local p = harness.load(v, (name == "phone" or name == "portrait") and "Touch" or "KeyboardAndMouse")
		local l, w = p.Library.KeybindList.Frame, p.Library.Windows[1].Frame
		if name == "phone" or name == "portrait" then
			check(name .. " list off by default", not l.Visible)
			p.Library.Toggles.ShowKeybinds:SetValue(true)
		end
		local function clear()
			return not l.Visible or not (overlap(l, p.Library.StatusPanels[1].Frame) or (w.Visible and overlap(l, w)))
		end
		task.wait(0.02)
		check(name .. " list clear", clear(), `{l.TestPosition} {l.TestSize}`)
		harness.dump(p, "tests/_keybinds_" .. name .. ".json")
		p.Library.StatusPanels[1]:SetCollapsed(false) task.wait(0.02)
		check(name .. " list clear with panel open", clear())
		p.Library.StatusPanels[1]:SetCollapsed(true)
		p.Library:Toggle(false) task.wait(0.02)
		check(name .. " list shows with menu closed", l.Visible and clear())
		p.Library:Unload()
	end
end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not listed then failed += 1 print("ERROR", listTrouble) end
local good, trouble = xpcall(function()
	local disk = {}
	local function start(files)
		local session = harness.load(V2.new(1920, 1080), "KeyboardAndMouse", files)
		return session, session.Library, session.Library.Options, session.Library.Toggles
	end
	local function click(session, text, twice)
		local target = find(session.Gui.SutzUI.Root, text).Parent.Parent.Parent
		fire(target, "Activated")
		if twice then fire(target, "Activated") end
		task.wait(0.02)
	end
	local a, lib, opt, tog = start(disk)
	check("saves to files", lib.Storage.Permanent)
	check("default theme", opt.ThemeManager_ThemeList.Value == "Sutz" and lib.Theme.Main:ToHex() == "1c1b21", lib.Theme.Main:ToHex())
	lib.Windows[1]:SelectTab("Settings")
	harness.dump(a, "tests/_settings.json")

	click(a, "Create")
	check("empty config name refused", next(disk) == nil)
	opt.SaveManager_ConfigName:SetValue("../evil")
	click(a, "Create")
	check("unsafe config name refused", next(disk) == nil)
	opt.SaveManager_ConfigName:SetValue(" My config ")
	opt.Saturation:SetValue(12) tog.Bloom:SetValue(true) opt.ScreenshotKey:SetValue("J", "Hold")
	click(a, "Create")
	check("config file made", disk["SutzUI/Example/settings/My config.json"] ~= nil)
	check("config picked in list", opt.SaveManager_ConfigList.Value == "My config")
	local text = disk["SutzUI/Example/settings/My config.json"] or ""
	check("config skips menu and theme settings", not text:find("MenuKeybind") and not text:find("ThemeManager_") and not text:find("SaveManager_") and text:find("Saturation") ~= nil)
	opt.Saturation:SetValue(90)
	click(a, "Create")
	check("create never replaces", disk["SutzUI/Example/settings/My config.json"] == text)
	tog.Bloom:SetValue(false) opt.ScreenshotKey:SetValue("P", "Press")
	click(a, "Load")
	check("config loads back", opt.Saturation.Value == 12 and tog.Bloom.Value and opt.ScreenshotKey.Value == "J" and opt.ScreenshotKey.Mode == "Hold")
	opt.Saturation:SetValue(33)
	click(a, "Overwrite")
	check("overwrite asks first", disk["SutzUI/Example/settings/My config.json"] == text)
	click(a, "Are you sure?")
	check("overwrite saves", disk["SutzUI/Example/settings/My config.json"] ~= text)
	click(a, "Set autoload")
	check("autoload label", find(a.Gui, "Autoload: My config") ~= nil)

	opt.ThemeManager_ThemeList:SetValue("Ocean")
	check("built-in theme applies", lib.Theme.Main:ToHex() == "161d26" and opt.ThemeManager_Accent1.Value:ToHex() == "4aa8ff")
	task.wait(0.05)
	harness.dump(a, "tests/_ocean.json")
	local old = 0
	for _, d in lib.Windows[1].Frame:GetDescendants() do
		local shade = d:FindFirstChildOfClass("UIGradient")
		if shade and d:IsA("GuiObject") and d.Name ~= "Color" then
			for _, point in shade.Color.Keypoints do
				if table.find({ "ff8a5c", "ff5a8a", "b765ff" }, point.Value:ToHex()) then old += 1 end
			end
		end
	end
	check("no old accent left", old == 0, old)
	opt.ThemeManager_Accent1:SetValue("ff0000")
	check("editing a color applies", lib.Theme.Accents[1]:ToHex() == "ff0000" and lib.Theme.Main:ToHex() == "161d26" and opt.ThemeManager_ThemeList.Value == nil)
	opt.ThemeManager_CustomName:SetValue("Sutz")
	click(a, "Save")
	check("built-in name refused", disk["SutzUI/themes/Sutz.json"] == nil)
	opt.ThemeManager_CustomName:SetValue("Red sea")
	click(a, "Save")
	check("custom theme saved", disk["SutzUI/themes/Red sea.json"] ~= nil and opt.ThemeManager_CustomList.Value == "Red sea")
	click(a, "Set default")
	check("default theme saved", disk["SutzUI/themes/default.txt"] == "Red sea")
	lib:Unload()

	local b, lib2, opt2, tog2 = start(disk)
	check("autoload after restart", opt2.Saturation.Value == 33 and tog2.Bloom.Value)
	check("theme after restart", lib2.Theme.Accents[1]:ToHex() == "ff0000" and lib2.Theme.Main:ToHex() == "161d26")
	key(b, "RightShift") check("menu key hides", not lib2.Visible) key(b, "RightShift")
	opt2.MenuKeybind:SetValue("M")
	key(b, "RightShift") check("old menu key stops", lib2.Visible)
	key(b, "M") check("new menu key works", not lib2.Visible) key(b, "M")
	opt2.MenuKeybind:SetValue("None")
	key(b, "RightShift") check("no key falls back", not lib2.Visible) key(b, "RightShift")
	opt2.MenuSize:SetValue("125%") check("menu size", math.abs(lib2.Scale / 1.25 - 1.25) < 0.01, lib2.Scale)
	opt2.MenuSize:SetValue("100%")
	opt2.SaveManager_ConfigList:SetValue("My config")
	disk["SutzUI/Example/settings/My config.json"] = "{broken"
	local fine = pcall(click, b, "Load") check("broken config survives", fine and opt2.Saturation.Value == 33)
	opt2.UnloadKeybind:SetValue("K")
	key(b, "K") task.wait(0.02)
	check("unload key", lib2.Unloaded and b.Gui:FindFirstChild("SutzUI") == nil)

	local c, lib3, opt3 = start(nil)
	check("works without files", not lib3.Storage.Permanent)
	opt3.SaveManager_ConfigName:SetValue("Temp") click(c, "Create")
	check("keeps config in memory", opt3.SaveManager_ConfigList.Value == "Temp")
	click(c, "Unload") check("unload asks first", not lib3.Unloaded)
	click(c, "Are you sure?") check("unload button", lib3.Unloaded and c.Gui:FindFirstChild("SutzUI") == nil)
end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
if not good then failed += 1 print("ERROR", trouble) end
for _, e in harness.Errors do print(e) end
print(passed .. " passed, " .. failed .. " failed")
process.exit(failed == 0 and 0 or 1)
