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
fire(find(s.Gui, "P").Parent.Parent.Parent, "Activated") key(s, "RightShift")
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
local handle = frame.Edge.Fill.Button
press(s, handle, V3.new(700, 200, 0), V3.new(760, 230, 0))
check("window drags", frame.Position.X.Offset == start.X.Offset + 60 and frame.Position.Y.Offset == start.Y.Offset + 30)
press(s, handle, V3.new(700, 200, 0), V3.new(9000, 9000, 0))
check("window stays reachable", frame.Position.X.Offset <= 1860 and frame.Position.Y.Offset <= 1050)
L:SetTheme({ Accents = { roblox.Color3.fromHex("33c4ff"), roblox.Color3.fromHex("5fff5f") } }) task.wait(0.02)
frame.Position = start harness.dump(s, "tests/_theme.json")
fire(L.StatusPanels[1].Frame.Edge.Fill:GetChildren()[1], "Activated")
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
for _, e in harness.Errors do print(e) end
print(passed .. " passed, " .. failed .. " failed")
process.exit(failed == 0 and 0 or 1)
