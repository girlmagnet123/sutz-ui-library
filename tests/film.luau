local harness = require("./harness")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local s = harness.load(roblox.Vector2.new(1180, 640), "KeyboardAndMouse")
local L = s.Library
local T, O, W = L.Toggles, L.Options, L.Windows[1]
harness.Hold = true
local frame = 0
local function shoot(seconds)
	for _ = 1, math.floor(seconds * 25 + 0.5) do
		task.wait()
		frame += 1
		harness.dump(s, ("tests/_film_%03d.json"):format(frame))
		harness.step(0.04)
	end
end
local function open(option)
	harness.signalOf(option.Element.Frame:FindFirstChildOfClass("TextButton"), "Activated"):Fire()
end
L:Toggle(false) harness.step(1)
L:Toggle(true) shoot(0.5)
T.CenterDot:SetValue(true) O.CrosshairSize:SetValue(72) shoot(0.4)
T.Bloom:SetValue(true) O.Saturation:SetValue(20) shoot(0.4)
T.Trail:SetValue(false) shoot(0.4)
T.Trail:SetValue(true) shoot(0.4)
open(O.Character) shoot(0.4)
harness.signalOf(s.Gui.SutzUI.Popups.Button, "Activated"):Fire() shoot(0.3)
W:SelectTab("Settings") shoot(0.5)
W:SelectTab("Visuals") shoot(0.5)
T.CenterDot:SetValue(false) O.CrosshairSize:SetValue(7) T.Bloom:SetValue(false) O.Saturation:SetValue(65) shoot(0.4)
L:Toggle(false) shoot(0.3)
print("frames", frame)
require("@lune/process").exit(0)
