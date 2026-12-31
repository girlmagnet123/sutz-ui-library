local PREFIX = "SaveManager_"
local THEME_PREFIX = "ThemeManager_"

local SaveManager = {
	Folder = "SutzUI",
	Ignore = { MenuKeybind = true, UnloadKeybind = true, MenuSize = true },
	IgnoreThemes = false,
}

function SaveManager:SetLibrary(library)
	self.Library = library
end

function SaveManager:SetFolder(folder)
	self.Folder = folder
end

function SaveManager:SetIgnoreIndexes(ids)
	for _, id in ids do
		self.Ignore[id] = true
	end
end

function SaveManager:IgnoreThemeSettings()
	self.IgnoreThemes = true
end

function SaveManager:_path(name)
	return self.Folder .. "/settings/" .. name
end

function SaveManager:_filter()
	return function(id)
		local text = tostring(id)
		if self.Ignore[id] or string.sub(text, 1, #PREFIX) == PREFIX then
			return false
		end
		return not (self.IgnoreThemes and string.sub(text, 1, #THEME_PREFIX) == THEME_PREFIX)
	end
end

function SaveManager:Save(name)
	local clean, problem = self.Library.Storage.CleanName(name)
	if not clean then
		return false, problem
	end
	local ok, err = self.Library.Storage.Write(self:_path(clean .. ".json"), self.Library:GetConfig(self:_filter()))
	return ok, ok and clean or tostring(err)
end

function SaveManager:Load(name)
	local clean, problem = self.Library.Storage.CleanName(name)
	if not clean then
		return false, problem
	end
	local text = self.Library.Storage.Read(self:_path(clean .. ".json"))
	if not text then
		return false, ("%s was not found."):format(clean)
	elseif not self.Library:LoadConfig(text, self:_filter()) then
		return false, ("%s could not be read."):format(clean)
	end
	return true, clean
end

function SaveManager:Delete(name)
	local clean, problem = self.Library.Storage.CleanName(name)
	if not clean then
		return false, problem
	end
	if self:GetAutoload() == clean then
		self:SetAutoload(nil)
	end
	return self.Library.Storage.Delete(self:_path(clean .. ".json"))
end

function SaveManager:RefreshConfigList()
	return self.Library.Storage.List(self.Folder .. "/settings")
end

function SaveManager:GetAutoload()
	return self.Library.Storage.Read(self:_path("autoload.txt"))
end

function SaveManager:SetAutoload(name)
	if name then
		self.Library.Storage.Write(self:_path("autoload.txt"), name)
	else
		self.Library.Storage.Delete(self:_path("autoload.txt"))
	end
	if self.AutoloadLabel then
		self.AutoloadLabel:SetText("Autoload: " .. (name or "none"))
	end
end

function SaveManager:LoadAutoloadConfig()
	local name = self:GetAutoload()
	if not name then
		return false
	end
	local ok, result = self:Load(name)
	self.Library:Notify({ Title = "Configs", Text = ok and ("Loaded %s."):format(result) or result, Duration = 3 })
	return ok
end

function SaveManager:BuildConfigSection(tab)
	local library = assert(self.Library, "Call SaveManager:SetLibrary(Library) first")
	local section = tab:AddRightGroupbox("Configs")

	local function say(text)
		library:Notify({ Title = "Configs", Text = text, Duration = 3 })
	end

	section:AddInput(PREFIX .. "ConfigName", { Text = "Config name", Placeholder = "My config", MaxLength = 40 })
	section:AddDropdown(PREFIX .. "ConfigList", { Text = "Config list", Values = self:RefreshConfigList(), AllowNull = true })
	local list = library.Options[PREFIX .. "ConfigList"]

	local function refresh(selected)
		list:SetValues(self:RefreshConfigList())
		if selected then
			list:SetValue(selected)
		end
	end
	local function withSelected(action)
		return function()
			if list.Value then
				action(list.Value)
			else
				say("Pick a config from the list first.")
			end
		end
	end

	section:AddButton("Create", function()
		local name = library.Options[PREFIX .. "ConfigName"].Value
		local clean = library.Storage.CleanName(name)
		if clean and table.find(self:RefreshConfigList(), clean) then
			say(("%s already exists. Pick it and use Overwrite."):format(clean))
			return
		end
		local ok, result = self:Save(name)
		if ok then
			refresh(result)
		end
		say(ok and ("Saved %s."):format(result) or result)
	end):AddButton("Load", withSelected(function(name)
		local ok, result = self:Load(name)
		say(ok and ("Loaded %s."):format(result) or result)
	end))
	section:AddButton({
		Text = "Overwrite",
		DoubleClick = true,
		Callback = withSelected(function(name)
			local ok, result = self:Save(name)
			say(ok and ("Saved over %s."):format(result) or result)
		end),
	}):AddButton({
		Text = "Delete",
		Risky = true,
		DoubleClick = true,
		Callback = withSelected(function(name)
			self:Delete(name)
			refresh()
			say(("Deleted %s."):format(name))
		end),
	})
	section:AddButton("Set autoload", withSelected(function(name)
		self:SetAutoload(name)
		say(("%s now loads by itself."):format(name))
	end)):AddButton("Clear autoload", function()
		self:SetAutoload(nil)
	end)
	section:AddButton("Refresh list", function()
		refresh()
	end)
	self.AutoloadLabel = section:AddLabel("Autoload: " .. (self:GetAutoload() or "none"), true)
	if not library.Storage.Permanent then
		section:AddLabel("Files can't be saved here, so configs only last until you leave.", true)
	end
	return section
end

return SaveManager
