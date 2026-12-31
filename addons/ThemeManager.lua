local HttpService = game:GetService("HttpService")

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local PREFIX = "ThemeManager_"

local ThemeManager = {
	Folder = "SutzUI",
	DefaultTheme = "Sutz",
	Order = { "Sutz", "Classic Blue", "Ocean", "Mint", "Midnight", "Ember", "Rose", "Gold", "Mono" },
	BuiltIn = {
		["Sutz"] = { Main = "1c1b21", Background = "131217", Outline = "35323e", Text = "ffffff", Accents = { "ff8a5c", "ff5a8a", "b765ff" } },
		["Classic Blue"] = { Main = "1c1c1c", Background = "141414", Outline = "323232", Text = "ffffff", Accents = { "3f86ff", "1f66ff", "0055ff" } },
		["Ocean"] = { Main = "161d26", Background = "0f141b", Outline = "2a3644", Text = "ffffff", Accents = { "4aa8ff", "35d0e6", "3fe0a8" } },
		["Mint"] = { Main = "19211e", Background = "111715", Outline = "2f3d38", Text = "f4fffa", Accents = { "9df0c0", "4fd6a0", "2fae9a" } },
		["Midnight"] = { Main = "191a2b", Background = "11121f", Outline = "30324d", Text = "eef0ff", Accents = { "7fa2ff", "8a7bff", "c07bff" } },
		["Ember"] = { Main = "231a18", Background = "181110", Outline = "42302b", Text = "fff6f0", Accents = { "ffc14d", "ff8a3c", "ff5040" } },
		["Rose"] = { Main = "241a20", Background = "181116", Outline = "43303b", Text = "fff4f8", Accents = { "ffb3c7", "ff7aa2", "e0559a" } },
		["Gold"] = { Main = "1f1d18", Background = "151410", Outline = "3b372c", Text = "fffbef", Accents = { "ffe08a", "f0bd4a", "c98f2a" } },
		["Mono"] = { Main = "1d1d1f", Background = "131315", Outline = "36363a", Text = "ffffff", Accents = { "f0f0f3", "c2c2c8", "94949c" } },
	},
	Fields = {
		{ "Background", "Background" },
		{ "Main", "Panels" },
		{ "Outline", "Outlines" },
		{ "Text", "Text" },
		{ "Accent1", "Accent, top" },
		{ "Accent2", "Accent, middle" },
		{ "Accent3", "Accent, bottom" },
	},
}

function ThemeManager:SetLibrary(library)
	self.Library = library
end

function ThemeManager:SetFolder(folder)
	self.Folder = folder
end

function ThemeManager:_path(name)
	return self.Folder .. "/themes/" .. name
end

function ThemeManager:_picker(field)
	return self.Library.Options[PREFIX .. field]
end

local function parse(theme)
	if type(theme) ~= "table" or type(theme.Accents) ~= "table" then
		return nil
	end
	local ok, colors = pcall(function()
		return {
			Main = Color3.fromHex(theme.Main),
			Background = Color3.fromHex(theme.Background),
			Outline = Color3.fromHex(theme.Outline),
			Text = Color3.fromHex(theme.Text),
			Accents = { Color3.fromHex(theme.Accents[1]), Color3.fromHex(theme.Accents[2]), Color3.fromHex(theme.Accents[3]) },
		}
	end)
	return ok and colors or nil
end

function ThemeManager:_apply(colors)
	self.Current = colors
	self.Library:SetTheme({
		Main = colors.Main,
		Background = colors.Background,
		Outline = colors.Outline,
		Text = colors.Text,
		SoftText = colors.Text:Lerp(colors.Background, 0.22),
		DimText = colors.Text:Lerp(colors.Background, 0.42),
		FieldTop = colors.Main:Lerp(WHITE, 0.027),
		FieldBottom = colors.Main:Lerp(BLACK, 0.13),
		Accents = colors.Accents,
	})
end

function ThemeManager:_show(colors)
	self.Busy = true
	for field, color in {
		Background = colors.Background,
		Main = colors.Main,
		Outline = colors.Outline,
		Text = colors.Text,
		Accent1 = colors.Accents[1],
		Accent2 = colors.Accents[2],
		Accent3 = colors.Accents[3],
	} do
		local picker = self:_picker(field)
		if picker then
			picker:SetValue(color)
		end
	end
	self.Busy = false
	self:_apply(colors)
end

function ThemeManager:GetCustomTheme(name)
	local text = self.Library.Storage.Read(self:_path(name .. ".json"))
	if not text then
		return nil
	end
	local ok, theme = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	return ok and parse(theme) or nil
end

function ThemeManager:ApplyTheme(name)
	local colors = self.BuiltIn[name] and parse(self.BuiltIn[name]) or self:GetCustomTheme(name)
	if not colors then
		return false
	end
	self:_show(colors)
	local list = self:_picker("ThemeList")
	if list then
		self.Busy = true
		list:SetValue(self.BuiltIn[name] and name or nil)
		self.Busy = false
	end
	return true
end

function ThemeManager:SaveCustomTheme(name)
	local clean, problem = self.Library.Storage.CleanName(name)
	if not clean then
		return false, problem
	elseif self.BuiltIn[clean] then
		return false, "That name belongs to a built-in theme."
	end
	local colors = self.Current or self.Library.Theme
	local accents = {}
	for index, color in colors.Accents do
		accents[index] = color:ToHex()
	end
	local text = HttpService:JSONEncode({
		Main = colors.Main:ToHex(),
		Background = colors.Background:ToHex(),
		Outline = colors.Outline:ToHex(),
		Text = colors.Text:ToHex(),
		Accents = accents,
	})
	local ok, err = self.Library.Storage.Write(self:_path(clean .. ".json"), text)
	return ok, ok and clean or tostring(err)
end

function ThemeManager:DeleteCustomTheme(name)
	local clean, problem = self.Library.Storage.CleanName(name)
	if not clean then
		return false, problem
	end
	if self.Library.Storage.Read(self:_path("default.txt")) == clean then
		self.Library.Storage.Delete(self:_path("default.txt"))
	end
	return self.Library.Storage.Delete(self:_path(clean .. ".json"))
end

function ThemeManager:ReloadCustomThemes()
	return self.Library.Storage.List(self.Folder .. "/themes")
end

function ThemeManager:SaveDefault(name)
	return self.Library.Storage.Write(self:_path("default.txt"), name)
end

function ThemeManager:LoadDefault()
	local name = self.Library.Storage.Read(self:_path("default.txt"))
	if not (name and self:ApplyTheme(name)) then
		self:ApplyTheme(self.DefaultTheme)
	end
end

function ThemeManager:ApplyToGroupbox(groupbox)
	local library = assert(self.Library, "Call ThemeManager:SetLibrary(Library) first")

	local function say(text)
		library:Notify({ Title = "Themes", Text = text, Duration = 3 })
	end
	local function setDefault(name)
		if not name then
			say("Pick a theme first.")
			return
		end
		local ok, err = self:SaveDefault(name)
		say(ok and ("%s now loads by itself."):format(name) or tostring(err))
	end

	groupbox:AddDropdown(PREFIX .. "ThemeList", {
		Text = "Theme",
		Values = self.Order,
		Callback = function(name)
			if name and not self.Busy then
				self:ApplyTheme(name)
			end
		end,
	})
	groupbox:AddButton("Set as default", function()
		setDefault(self:_picker("ThemeList").Value)
	end)
	groupbox:AddDivider()

	local function edited()
		if self.Busy then
			return
		end
		self:_apply({
			Main = self:_picker("Main").Value,
			Background = self:_picker("Background").Value,
			Outline = self:_picker("Outline").Value,
			Text = self:_picker("Text").Value,
			Accents = { self:_picker("Accent1").Value, self:_picker("Accent2").Value, self:_picker("Accent3").Value },
		})
		self.Busy = true
		self:_picker("ThemeList"):SetValue(nil)
		self.Busy = false
	end
	for _, field in self.Fields do
		groupbox:AddLabel(field[2]):AddColorPicker(PREFIX .. field[1], { Title = field[2], Callback = edited })
	end
	groupbox:AddDivider()

	groupbox:AddInput(PREFIX .. "CustomName", { Text = "Custom theme name", Placeholder = "My theme", MaxLength = 40 })
	groupbox:AddDropdown(PREFIX .. "CustomList", { Text = "Custom themes", Values = self:ReloadCustomThemes(), AllowNull = true })
	local list = self:_picker("CustomList")

	groupbox:AddButton("Save", function()
		local ok, result = self:SaveCustomTheme(self:_picker("CustomName").Value)
		if not ok then
			say(result)
			return
		end
		list:SetValues(self:ReloadCustomThemes())
		list:SetValue(result)
		say(("Saved %s."):format(result))
	end):AddButton("Load", function()
		if not list.Value then
			say("Pick a custom theme first.")
		elseif not self:ApplyTheme(list.Value) then
			say(("%s could not be read."):format(list.Value))
		end
	end)
	groupbox:AddButton("Set default", function()
		setDefault(list.Value)
	end):AddButton({
		Text = "Delete",
		Risky = true,
		DoubleClick = true,
		Callback = function()
			local name = list.Value
			if not name then
				say("Pick a custom theme first.")
				return
			end
			self:DeleteCustomTheme(name)
			list:SetValues(self:ReloadCustomThemes())
			say(("Deleted %s."):format(name))
		end,
	})
	groupbox:AddButton("Refresh list", function()
		list:SetValues(self:ReloadCustomThemes())
	end)

	self:LoadDefault()
	return groupbox
end

function ThemeManager:ApplyToTab(tab)
	return self:ApplyToGroupbox(tab:AddLeftGroupbox("Themes"))
end

return ThemeManager
