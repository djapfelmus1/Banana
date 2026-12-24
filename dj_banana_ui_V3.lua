-- Banana UI skeleton V3 (Banana yellow theme, empty category lists, shared WASOR music player)
-- Placeholder modules only: toggles and settings are visual, no gameplay logic.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Fixed Banana palette (warm cocoa darks, banana yellow accents); no theme picker.
local Palette = {
	Dim = Color3.fromHex("#07070A"), -- neutral gray-black, no color tint
	Ink = Color3.fromHex("#1B1408"), -- wells, settings panels, dark text on yellow
	Base = Color3.fromHex("#211A0B"),
	Surface = Color3.fromHex("#2A2110"), -- script rows, info cards
	Row = Color3.fromHex("#31270F"),
	Header = Color3.fromHex("#453712"),
	Line = Color3.fromHex("#5E4A1A"),
	Active = Color3.fromHex("#F4C430"), -- banana yellow
	Highlight = Color3.fromHex("#FFD84D"),
	Soft = Color3.fromHex("#E7C873"),
	Ice = Color3.fromHex("#FFF3C4"),
	Lavender = Color3.fromHex("#FFB13B"), -- orange-gold accent for the BANANA list
	Text = Color3.fromHex("#FFF4D6"),
	Danger = Color3.fromHex("#FF5C6C"),
	DangerDim = Color3.fromHex("#3D2118"),
}

local FontBrand = Enum.Font.GothamBlack
local FontHeader = Enum.Font.GothamBold
local FontBody = Enum.Font.GothamMedium
local FontMono = Enum.Font.RobotoMono

local ConfigFile = "banana_ui_layout.json"
local ConfigVersion = 3

-- Executor capability aware file cache. If the probe fails, caching is disabled completely.
local CacheSystem = {
	available = false,
	canClear = false,
	root = "banana_cache",
	legacyFiles = { "banana_logo_v1.png", "banana_select_v1.mp3", "banana_toast_v1.mp3" },
	onCleared = {},
}
do
	local deleteFile = nil
	if typeof(delfile) == "function" then
		deleteFile = delfile
	elseif typeof(removefile) == "function" then
		deleteFile = removefile
	end
	local deleteFolder = nil
	if typeof(delfolder) == "function" then
		deleteFolder = delfolder
	elseif typeof(removefolder) == "function" then
		deleteFolder = removefolder
	end
	local hasListFiles = typeof(listfiles) == "function"
	local hasFileApi = typeof(isfile) == "function" and typeof(readfile) == "function" and typeof(writefile) == "function" and typeof(makefolder) == "function"
	if hasFileApi then
		pcall(makefolder, CacheSystem.root)
		local probePath = CacheSystem.root .. "/.banana_probe"
		local token = "banana-probe-" .. tostring(os.clock()) .. "-" .. tostring(math.random(100000, 999999))
		local wrote = pcall(writefile, probePath, token)
		if wrote then
			local okIs, exists = pcall(isfile, probePath)
			local okRead, content = pcall(readfile, probePath)
			if okIs and exists == true and okRead and content == token then
				CacheSystem.available = true
			end
			local removed = false
			if deleteFile then
				removed = pcall(deleteFile, probePath)
			end
			if removed and hasListFiles then
				CacheSystem.canClear = true
			end
		end
	end

	function CacheSystem.ensureFolder(path)
		if not CacheSystem.available or typeof(makefolder) ~= "function" or not path or path == "" then
			return
		end
		local partial = ""
		for segment in string.gmatch(path, "[^/]+") do
			partial = partial == "" and segment or (partial .. "/" .. segment)
			pcall(makefolder, partial)
		end
	end

	function CacheSystem.pathIsDirectory(path)
		if typeof(isfile) == "function" then
			local okFile, isFile = pcall(isfile, path)
			if okFile and isFile == true then
				return false
			end
		end
		if typeof(isfolder) == "function" then
			local ok, result = pcall(isfolder, path)
			if ok and result ~= nil then
				return result == true
			end
		end
		if typeof(isdir) == "function" then
			local ok, result = pcall(isdir, path)
			if ok and result ~= nil then
				return result == true
			end
		end
		if hasListFiles then
			local ok, entries = pcall(listfiles, path)
			return ok and type(entries) == "table"
		end
		return false
	end

	function CacheSystem.readFile(path)
		if not CacheSystem.available then
			return nil
		end
		local existsOk, exists = pcall(isfile, path)
		if not (existsOk and exists == true) then
			return nil
		end
		local ok, data = pcall(readfile, path)
		if ok and type(data) == "string" then
			return data
		end
		return nil
	end

	function CacheSystem.writeFile(path, data)
		if not CacheSystem.available then
			return false
		end
		local dir = string.match(path, "^(.*)/[^/]+$")
		if dir then
			CacheSystem.ensureFolder(dir)
		else
			CacheSystem.ensureFolder(CacheSystem.root)
		end
		local ok = pcall(writefile, path, data)
		return ok == true
	end

	local function deletePath(path)
		local stats = { count = 0, bytes = 0 }
		local isDir = CacheSystem.pathIsDirectory(path)
		if isDir then
			if hasListFiles then
				local ok, entries = pcall(listfiles, path)
				if ok and type(entries) == "table" then
					for _, entry in ipairs(entries) do
						local full = tostring(entry)
						if string.sub(full, 1, #path) ~= path then
							full = path .. "/" .. full
						end
						local sub = deletePath(full)
						stats.count += sub.count
						stats.bytes += sub.bytes
					end
				end
			end
			if deleteFolder then
				pcall(deleteFolder, path)
			end
		else
			local size = 0
			local okRead, data = pcall(readfile, path)
			if okRead and type(data) == "string" then
				size = #data
			end
			if typeof(isfile) == "function" then
				local okExists, exists = pcall(isfile, path)
				if okExists and exists == true then
					if deleteFile and pcall(deleteFile, path) then
						stats.count += 1
						stats.bytes += size
					end
				elseif deleteFile and pcall(deleteFile, path) then
					stats.count += 1
					stats.bytes += size
				end
			end
		end
		return stats
	end

	function CacheSystem.clearCache()
		if not (CacheSystem.available and CacheSystem.canClear) then
			return nil
		end
		local total = { count = 0, bytes = 0 }
		local roots = { CacheSystem.root }
		for _, root in ipairs(roots) do
			local okExists, exists = pcall(isfile, root)
			if okExists and exists then
				local part = deletePath(root)
				total.count += part.count
				total.bytes += part.bytes
			end
			local okDir, isDir = pcall(CacheSystem.pathIsDirectory, root)
			if okDir and isDir then
				local part = deletePath(root)
				total.count += part.count
				total.bytes += part.bytes
			end
		end
		for _, legacy in ipairs(CacheSystem.legacyFiles) do
			local okExists, exists = pcall(isfile, legacy)
			if okExists and exists then
				local part = deletePath(legacy)
				total.count += part.count
				total.bytes += part.bytes
			end
		end
		for _, callback in ipairs(CacheSystem.onCleared) do
			pcall(callback)
		end
		return total.count, total.bytes
	end
end

-- Branding assets come from the public Banana repository on GitHub.
local RepoBaseUrl = "https://raw.githubusercontent.com/djapfelmus1/Banana/main/"
local BrandName = "BANANA"
local BrandTagline = "UI SKELETON V3"
local BrandLogoUrl = RepoBaseUrl .. "Banana.png"
local BrandLogoCache = "banana_cache/banana_logo_v1.png"

local DefaultUiScalePercent = 75
local MinUiScalePercent = 50
local MaxUiScalePercent = 150
local UiScaleStep = 5

local HeaderHeight = 32
local RowHeight = 30
local ModuleRowHeight = 33
local HandleHeight = 10
local ListGap = 8
local SideMargin = 14
local TopMargin = 48
local MinListWidth = 104
local MaxListWidth = 244
local MinListLimit = 60
local BottomMargin = 10
local SettingsWindowWidth = 300
local SettingsBodyHeight = 684
local SettingsInfoHeight = 26
local SettingsCloseHeight = 30
local ToastHeight = 32
local MusicWindowWidth = 300
local MusicWindowBodyHeight = 522

local PanelGap = 6
local PanelMargin = 10
local ModuleGap = 0
local DragThreshold = 4

local CollapseTime = 0.2
local ChevronTime = 0.18
local PanelTime = 0.18
local FeedbackTime = 0.1
local SwitchTime = 0.12
local PanelOpenTime = 0.14
local PanelCloseTime = 0.1
local PanelSlideOffset = 8
local ToastInTime = 0.16
local ToastOutTime = 0.14
local ResetTime = 0.2
local CollapseTweenInfo = TweenInfo.new(CollapseTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local ChevronTweenInfo = TweenInfo.new(ChevronTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local PanelTweenInfo = TweenInfo.new(PanelTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local FeedbackTweenInfo = TweenInfo.new(FeedbackTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SwitchTweenInfo = TweenInfo.new(SwitchTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PanelOpenTweenInfo = TweenInfo.new(PanelOpenTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local PanelCloseTweenInfo = TweenInfo.new(PanelCloseTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local ToastInTweenInfo = TweenInfo.new(ToastInTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local ToastOutTweenInfo = TweenInfo.new(ToastOutTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local ResetTweenInfo = TweenInfo.new(ResetTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local ActiveTweens = setmetatable({}, { __mode = "k" })

local function cancelTween(instance, key)
	local cache = ActiveTweens[instance]
	local entry = cache and cache[key]
	if entry and entry.tween then
		pcall(function()
			entry.tween:Cancel()
		end)
	end
	if cache then
		cache[key] = nil
	end
end

local function tweenProps(instance, key, info, props)
	local cache = ActiveTweens[instance]
	if not cache then
		cache = {}
		ActiveTweens[instance] = cache
	end
	local entry = cache[key]
	if entry then
		local unchanged = true
		for prop, value in pairs(props) do
			if entry.targets[prop] ~= value or instance[prop] ~= value then
				unchanged = false
				break
			end
		end
		if unchanged then
			return entry.tween
		end
		if entry.tween then
			pcall(function()
				entry.tween:Cancel()
			end)
		end
	else
		local alreadyThere = true
		for prop, value in pairs(props) do
			if instance[prop] ~= value then
				alreadyThere = false
				break
			end
		end
		if alreadyThere then
			return nil
		end
	end
	local tween = TweenService:Create(instance, info, props)
	cache[key] = { tween = tween, targets = props }
	tween:Play()
	return tween
end

local function tweenColor(instance, prop, color, info)
	return tweenProps(instance, prop, info or FeedbackTweenInfo, { [prop] = color })
end

local function make(className, props)
	local instance = Instance.new(className)
	for key, value in pairs(props) do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	instance.Parent = props.Parent
	return instance
end

local function addCorner(parent, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function addStroke(parent, color, thickness, transparency)
	return make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		Parent = parent,
	})
end

local function addSpacer(parent, height, order)
	return make("Frame", {
		Name = "Spacer",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = parent,
	})
end

local function windowKey(categoryId, name)
	return categoryId .. "/" .. name
end

-- Category shells: module placeholders were removed in V2.5; real modules come later.
local RawCategories = {
	{ id = "combat", title = "COMBAT", modules = { "Aimbot", "TriggerBot", "Wallbang", "Silent Aim", "Taser Aimbot", "Remove Knife Cooldown", "Remove Screwdriver Cooldown", "Crowbar Attack Mode", "Ziptie Aura" } },
	{ id = "misc", title = "MISC", modules = { "Avatar Censor", "Name Censor", "Leaderboard Censor", "VC Booster", "Instant Prompts", "Force Respawn", "Force Respawn At Location", "Auto Respawn At Death Location", "Friends List" } },
	{ id = "render", title = "RENDER", modules = { "ESP", "Chams", "Crosshair", "Remove Viewbob", "Third Person Camera", "Knife & Crowbar ESP", "Fullbright", "Block Wall Blur", "Block Flashbang", "Block Smoke / Gas / CS", "Block Screen Effects (Static)", "Block Illnesses", "Block Low Health Overlay", "Block Sudden Death Overlay", "Block PG Gun Overlay", "Block NVG Fade", "Block Adrenaline Overlay", "Block Hunger Overlay" } },
	{ id = "movement", title = "MOVEMENT", modules = { "Fly Bypass", "Noclip", "Speed", "JumpPower", "Gravity" } },
	{ id = "world", title = "WORLD", modules = { "Give BTools", "Disable Touch Hazard", "Door Black Hole", "Intercom Anywhere", "Intercom Spam", "Intercom Morse" } },
}

local Categories = {}
for _, raw in ipairs(RawCategories) do
	table.insert(Categories, { id = raw.id, title = raw.title, modules = raw.modules or {} })
end

-- List definitions: the script's own list comes first, then the five empty category lists.
local ListConfigs = {
	{
		id = "banana",
		title = "BANANA",
		titleSize = 16,
		titleFont = FontBrand,
		accentColor = Palette.Lavender,
		surfaceColor = Palette.Surface,
		kind = "script",
		defaultCollapsed = false,
	},
}
for _, category in ipairs(Categories) do
	table.insert(ListConfigs, {
		id = category.id,
		title = category.title,
		titleSize = 14,
		titleFont = FontHeader,
		accentColor = Palette.Highlight,
		surfaceColor = Palette.Row,
		kind = "category",
		defaultCollapsed = true,
		category = category,
	})
end

local ScriptActions = {
	{ id = "settings", label = "Settings", panel = true },
	{ id = "music", label = "Music Player", panel = true },
	{ id = "activeModules", label = "Active Modules", panel = true },
	{ id = "resetLayout", label = "Reset Layout" },
	{ id = "resetModules", label = "Reset Modules" },
	{ id = "panic", label = "Panic Mode", style = "panic" },
	{ id = "rejoin", label = "Rejoin" },
	{ id = "hide", label = "Hide Overlay" },
	{ id = "unload", label = "Unload", style = "unload", gapBefore = true },
	{ id = "clearCache", label = "Clear Cache", style = "clearCache" },
}

local function newSetting(kind, id, label, value, extra)
	local setting = { kind = kind, id = id, label = label, value = value }
	if extra then
		for key, extraValue in pairs(extra) do
			setting[key] = extraValue
		end
	end
	return setting
end

local function slider(id, label, value, min, max, step, suffix)
	return newSetting("slider", id, label, value, {
		min = min,
		max = max,
		step = step,
		suffix = suffix or "",
	})
end

local function toggle(id, label, value)
	return newSetting("toggle", id, label, value)
end

local function dropdown(id, label, value, options)
	return newSetting("dropdown", id, label, value, { options = options })
end

local function keybind(id, label, value)
	return newSetting("keybind", id, label, value or "None")
end

local function textSetting(id, label, value, placeholder)
	return newSetting("text", id, label, value or "", { placeholder = placeholder or "" })
end

local function teamSelect(id, label, value, placeholder)
	return newSetting("text", id, label, value or "", { placeholder = placeholder or "", teamPicker = true })
end

local function infoSetting(id, text)
	return newSetting("info", id, text, nil)
end

local function censorSettings()
	local modes = { "Only Listed", "Except Listed" }
	return {
		toggle("all", "Censor All", false),
		dropdown("teamsMode", "Teams Mode", "Only Listed", modes),
		teamSelect("teams", "Teams", "", "Patient, Security"),
		dropdown("playersMode", "Players Mode", "Only Listed", modes),
		textSetting("players", "Players", "", "verity, Killsteal413"),
	}
end

local SettingOverrides = {
	["Avatar Censor"] = censorSettings(),
	["Name Censor"] = censorSettings(),
	["Leaderboard Censor"] = censorSettings(),
	["Fly Bypass"] = {
		keybind("keybind", "Fly Bypass Key", "None"),
		dropdown("version", "Bypass Version", "V2", { "V2", "V1" }),
		slider("speed", "Bypass Speed factor", 30, 10, 300, 1, ""),
		toggle("shiftBoost", "Shift 2x Speed Boost", true),
		toggle("autoNoclip", "Auto Noclip", true),
	},
	["Noclip"] = {
		keybind("keybind", "Noclip Key", "None"),
	},
	Fly = {
		slider("speed", "Speed", 60, 1, 200, 1, ""),
		dropdown("mode", "Mode", "Normal", { "Normal", "Fast", "Hover" }),
		toggle("autoHover", "Auto Hover", false),
		keybind("keybind", "Keybind", "None"),
	},
	Flight = {
		slider("speed", "Speed", 60, 1, 200, 1, ""),
		dropdown("mode", "Mode", "Normal", { "Normal", "Fast", "Hover" }),
		toggle("autoHover", "Auto Hover", false),
		keybind("keybind", "Keybind", "None"),
	},
	Speed = {
		slider("speed", "Speed", 35, 1, 100, 1, ""),
		dropdown("mode", "Mode", "Strafe", { "Legit", "Strafe", "Ground" }),
		toggle("autoJump", "Auto Jump", false),
	},
	NoClip = {
		slider("speed", "Speed", 40, 1, 100, 1, ""),
		toggle("checkWalls", "Check Walls", true),
		keybind("keybind", "Keybind", "None"),
	},
	KillAura = {
		slider("range", "Range", 3, 1, 8, 1, " blocks"),
		slider("cps", "CPS", 12, 1, 20, 1, ""),
		dropdown("priority", "Priority", "Distance", { "Distance", "Health", "Angle" }),
		toggle("playersOnly", "Players Only", true),
	},
	Aimbot = {
		keybind("keybind", "Aimbot Keybind", "None"),
		slider("fov", "FOV", 120, 10, 600, 5, " px"),
		slider("smoothness", "Smoothness", 5, 1, 20, 1, ""),
		dropdown("targetBone", "Target Bone", "Head", { "Head", "Torso", "Nearest" }),
		slider("maxDistance", "Max Distance", 250, 5, 1000, 5, " studs"),
		toggle("visibleOnly", "Visible Only", true),
		dropdown("teamsMode", "Teams Mode", "Only Listed", { "Only Listed", "Except Listed" }),
		teamSelect("teams", "Teams", "", "Patient, Security, Max Security Patient"),
		toggle("ignoreFriends", "Ignore Friends List", true),
	},
	AimAssist = {
		slider("range", "Range", 70, 5, 180, 1, "°"),
		slider("strength", "Strength", 45, 1, 100, 1, "%"),
		toggle("visibleOnly", "Visible Only", true),
	},
	AutoClicker = {
		slider("cps", "CPS", 10, 1, 20, 1, ""),
		slider("jitter", "Jitter", 2, 0, 10, 1, ""),
		keybind("keybind", "Keybind", "None"),
	},
	TriggerBot = {
		slider("maxDistance", "Max Distance", 200, 5, 1000, 5, " studs"),
		slider("delay", "Delay", 60, 0, 500, 5, " ms"),
		toggle("visibleOnly", "Visible Only", true),
		dropdown("teamsMode", "Teams Mode", "Only Listed", { "Only Listed", "Except Listed" }),
		teamSelect("teams", "Teams", "", "Patient, Security, Max Security Patient"),
		toggle("ignoreFriends", "Ignore Friends List", true),
	},
	Velocity = {
		slider("horizontal", "Horizontal", 50, 0, 100, 1, "%"),
		slider("vertical", "Vertical", 50, 0, 100, 1, "%"),
		toggle("reduceOnly", "Reduce Only", true),
	},
	ESP = {
		keybind("keybind", "ESP Key", "None"),
		toggle("ESPBoxes", "ESP Boxes", true),
		slider("ESPTransparency", "Box Transparency (%)", 80, 0, 100, 1, "%"),
		dropdown("ESPColor", "ESP Color", "Red", { "Team Color", "Red", "Green", "Blue", "Yellow", "Cyan", "White" }),
		dropdown("ESPBoxStyle", "ESP Box Style", "Full", { "Full", "Corners", "3D Box", "Brackets", "Tech Hex", "Top-Bottom", "Split diamond", "Focus", "Side rails", "Chevron" }),
		toggle("ESPTracers", "ESP Tracers", false),
		dropdown("TracerOrigin", "Tracer Origin", "Bottom", { "Bottom", "Top", "Center", "Mouse" }),
		toggle("ESPNames", "Show Player Names", false),
		dropdown("ESPNameFormat", "Name Display Format", "Both (Display & User)", { "Both (Display & User)", "Display Name Only", "Username Only" }),
		toggle("ESPKeepRobloxNames", "Keep Default Roblox Names", false),
		toggle("ESPHealth", "Show Health", false),
		toggle("ESPDistances", "Show Distance", false),
		toggle("SkeletonESP", "Skeleton ESP", false),
		toggle("LineOfSight", "Line of Sight", false),
		toggle("LineOfSightTeamCheck", "Line of Sight Team Check", false),
		toggle("LineOfSightFriendCheck", "Line of Sight Friend Check", false),
		slider("LineOfSightLength", "Line of Sight Length", 30, 10, 100, 1, ""),
		toggle("OutOfViewIndicators", "Out-of-View Indicators", false),
		toggle("OutOfViewFilled", "Solid Arrow", true),
		toggle("OutOfViewTeamCheck", "Indicator Team Check", false),
		slider("OutOfViewIndicatorRadius", "Indicator Radius", 200, 50, 400, 1, "px"),
		slider("OutOfViewMaxDistance", "Indicator Max Distance", 300, 50, 1000, 1, ""),
		slider("OutOfViewSize", "Arrow Size", 10, 5, 30, 1, "px"),
		toggle("ESPDistanceColor", "Distance Based Color", false),
		toggle("ESPTeamCheck", "Skip Teammates", false),
		toggle("ESPIgnoreFriends", "Hide Friends Too", false),
	},
	Chams = {
		keybind("keybind", "Chams Keybind", "None"),
		dropdown("ChamsColor", "Chams Color", "Team Color", { "Team Color", "Red", "Green", "Blue", "Yellow", "Cyan", "White" }),
	},
	["Friends List"] = {
		textSetting("friends", "Friends", "", "Username, @Name, comma separated"),
		toggle("ignoreRobloxFriends", "Also Ignore Roblox Friends", false),
	},
	Wallbang = {
		slider("range", "Max Distance", 500, 10, 1000, 10, " studs"),
		slider("fov", "Aim FOV", 8, 1, 40, 1, " px"),
		toggle("ignoreFriends", "Ignore Friends List", true),
		dropdown("teamsMode", "Teams Mode", "Only Listed", { "Only Listed", "Except Listed" }),
		teamSelect("teams", "Teams", "", "Patient, Security"),
	},
	["Silent Aim"] = {
		slider("circleSize", "Circle Radius", 80, 10, 400, 5, " px"),
		slider("maxDistance", "Max Distance", 500, 10, 1000, 10, " studs"),
		slider("delay", "Delay", 60, 0, 500, 5, " ms"),
		toggle("visibleOnly", "Visible Only", true),
		toggle("autoReload", "Auto Reload", true),
		toggle("autoCock", "Auto Cock (T)", true),
		toggle("ignoreFriends", "Ignore Friends List", true),
		dropdown("teamsMode", "Teams Mode", "Only Listed", { "Only Listed", "Except Listed" }),
		teamSelect("teams", "Teams", "", "Patient, Security"),
	},
	["Taser Aimbot"] = {
		slider("fov", "Aim FOV", 60, 5, 400, 5, " px"),
		slider("maxDistance", "Max Distance", 200, 10, 1000, 10, " studs"),
		slider("delay", "Fire Delay", 500, 0, 3000, 50, " ms"),
		dropdown("targetPart", "Target Part", "Torso", { "Torso", "Head" }),
		toggle("visibleOnly", "Visible Only", true),
		toggle("ignoreFriends", "Ignore Friends List", true),
		dropdown("teamsMode", "Teams Mode", "Only Listed", { "Only Listed", "Except Listed" }),
		teamSelect("teams", "Teams", "", "Patient, Security"),
	},
	["Intercom Spam"] = {
		slider("interval", "Interval", 0.75, 0.2, 5, 0.05, " s"),
	},
	["Intercom Morse"] = {
		textSetting("message", "Message", "SOS", "Type a message"),
		slider("unit", "Dot Length", 0.35, 0.15, 2, 0.05, " s"),
		toggle("loop", "Repeat", false),
	},
	Crosshair = {
		{ kind = "button", id = "crosshairEditor", label = "Crosshair Editor", value = nil },
	},
	["Third Person Camera"] = {
		slider("distance", "Distance", 7, 2, 20, 0.5, " studs"),
		slider("height", "Height", 1.5, 0, 10, 0.5, " studs"),
		slider("side", "Side Offset", 1.5, -10, 10, 0.5, " studs"),
		slider("mouseSensitivity", "Mouse Sensitivity", 5, 0.5, 20, 0.5, ""),
	},

	["Ziptie Aura"] = {
		slider("range", "Range", 15, 1, 50, 1, " studs"),
		toggle("backCuffOnly", "Back Cuff Only", true),
		dropdown("teamsMode", "Teams Mode", "Only Listed", { "Only Listed", "Except Listed" }),
		teamSelect("teams", "Teams", "", "Patient, Security"),
		dropdown("playersMode", "Players Mode", "Only Listed", { "Only Listed", "Except Listed" }),
		textSetting("players", "Players", "", "verity, Killsteal413"),
	},
	Speed = {
		slider("speed", "Speed", 16, 1, 200, 1, ""),
		{ kind = "button", id = "resetSpeed", label = "Reset Speed to Default (16)", value = nil },
	},
	JumpPower = {
		slider("jumpPower", "Jump Power", 25, 1, 500, 1, ""),
		{ kind = "button", id = "resetJumpPower", label = "Reset Jump Power to Default (25)", value = nil },
	},
	Gravity = {
		slider("gravity", "Gravity", 170, 0, 500, 0.1, ""),
		{ kind = "button", id = "resetGravity", label = "Reset Gravity to Default (170)", value = nil },
	},
	Fullbright = {
		slider("FullbrightBrightness", "Fullbright Brightness", 2, 1, 10, 0.5, ""),
	},
	["VC Booster"] = {
		infoSetting("vcStatus", "Boosted Targets: 0 selected"),
		slider("VCBoosterGainX10", "Boost Gain (x10)", 30, 1, 30, 1, ""),
		textSetting("VCPlayers", "Players to Boost", "", "Username, @Name, comma separated"),
		{ kind = "button", id = "vcBoostAll", label = "Boost All Players", value = nil },
		{ kind = "button", id = "vcClear", label = "Clear Selections", value = nil },
	},
	["Mod Detector"] = {
		toggle("ModKickOnDetect", "Instant Kick on Mod Detected", false),
		{ kind = "button", id = "modSimulate", label = "Simulate Mod Join", value = nil },
	},
	Tracers = {
		slider("range", "Range", 128, 16, 256, 1, " studs"),
		dropdown("style", "Style", "Line", { "Line", "Beam", "Arrow" }),
		toggle("playersOnly", "Players Only", true),
	},
	FullBright = {
		slider("gamma", "Gamma", 75, 0, 100, 1, "%"),
		toggle("smooth", "Smooth Transition", true),
		keybind("keybind", "Keybind", "None"),
	},
	Xray = {
		slider("opacity", "Opacity", 35, 0, 100, 1, "%"),
		dropdown("mode", "Mode", "Ores", { "Ores", "Storage", "All" }),
	},
	Scaffold = {
		slider("delay", "Delay", 50, 0, 300, 5, " ms"),
		toggle("tower", "Tower", false),
		toggle("keepY", "Keep Y", true),
	},
}

local function settingsFor(moduleName)
	local override = SettingOverrides[moduleName]
	if override then
		return override
	end
	return {}
end

-- Non-module options shown in the Settings window.
local SfxSettings = {
	enabled = toggle("sfxEnabled", "Sound Effects", true),
	volume = slider("sfxVolume", "UI Volume", 25, 0, 100, 5, "%"),
}

local UiScaleSettings = {
	scale = slider("uiScale", "UI Scale", DefaultUiScalePercent, MinUiScalePercent, MaxUiScalePercent, UiScaleStep, "%"),
}

local MusicSettings = {
	enabled = toggle("musicEnabled", "Music Player", true),
	master = slider("masterVolume", "Master Volume", 100, 0, 100, 1, "%"),
	volume = slider("uiMusicVolume", "UI Music Volume", 100, 0, 100, 1, "%"),
	background = slider("musicBackgroundVolume", "Background Volume", 12, 0, 100, 1, "%"),
}

local MusicPlayerMaster = slider("masterVolumePlayer", "Master", 100, 0, 100, 1, "%")
local MusicPlayerVolume = slider("uiMusicVolumePlayer", "UI Music", 100, 0, 100, 1, "%")
local MusicBackgroundVolume = slider("musicBackgroundVolumePlayer", "Background", 12, 0, 100, 1, "%")

-- Per-category sound triggers shown in the Settings window.
local SfxTriggerSettings = {
	overlay = toggle("sfxTriggerOverlay", "Overlay Sounds", true),
	lists = toggle("sfxTriggerLists", "List Sounds", true),
	modules = toggle("sfxTriggerModules", "Module Toggle Sounds", true),
	controls = toggle("sfxTriggerControls", "Button Sounds", true),
	toast = toggle("sfxTriggerToast", "Toast Sounds", true),
}

local SfxTriggerOrder = { "overlay", "lists", "modules", "controls", "toast" }

local ActiveModulesHudState = {
	enabled = false,
	x = nil,
	y = nil,
	scale = nil,
}

local function loadState()
	if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then
		return nil
	end
	local ok, exists = pcall(isfile, ConfigFile)
	if not ok or not exists then
		return nil
	end
	local readOk, raw = pcall(readfile, ConfigFile)
	if not readOk or type(raw) ~= "string" then
		return nil
	end
	local decodeOk, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if decodeOk and type(decoded) == "table" and decoded.version == ConfigVersion then
		return decoded
	end
	return nil
end

local savedState = loadState()
if type(savedState) == "table" and type(savedState.options) == "table" then
	if type(savedState.options.uiScale) == "number" then
		UiScaleSettings.scale.value = math.clamp(savedState.options.uiScale, MinUiScalePercent, MaxUiScalePercent)
	end
	if type(savedState.options.musicEnabled) == "boolean" then
		MusicSettings.enabled.value = savedState.options.musicEnabled
	end
	if type(savedState.options.masterVolume) == "number" then
		MusicSettings.master.value = math.clamp(savedState.options.masterVolume, 0, 100)
	end
	if type(savedState.options.uiMusicVolume) == "number" then
		MusicSettings.volume.value = math.clamp(savedState.options.uiMusicVolume, 0, 100)
	elseif type(savedState.options.musicVolume) == "number" then
		MusicSettings.volume.value = math.clamp(math.floor(savedState.options.musicVolume / 2 + 0.5), 0, 100)
	end
	if type(savedState.options.musicBackgroundVolume) == "number" then
		MusicSettings.background.value = math.clamp(savedState.options.musicBackgroundVolume, MusicSettings.background.min, MusicSettings.background.max)
	end
	if type(savedState.options.activeModulesHudEnabled) == "boolean" then
		ActiveModulesHudState.enabled = savedState.options.activeModulesHudEnabled
	end
	if type(savedState.options.activeModulesHudX) == "number" then
		ActiveModulesHudState.x = savedState.options.activeModulesHudX
	end
	if type(savedState.options.activeModulesHudY) == "number" then
		ActiveModulesHudState.y = savedState.options.activeModulesHudY
	end
	if type(savedState.options.activeModulesHudScale) == "number" then
		ActiveModulesHudState.scale = math.clamp(savedState.options.activeModulesHudScale, 0.6, 1.8)
	end
end
MusicPlayerMaster.value = MusicSettings.master.value
MusicPlayerVolume.value = MusicSettings.volume.value
MusicBackgroundVolume.value = MusicSettings.background.value

-- Prefer the executor's protected GUI container so Banana draws above Roblox's top bar and escape menu.
local topGuiParent = (function()
	if typeof(gethui) == "function" then
		local ok, container = pcall(gethui)
		if ok and container ~= nil and container.FindFirstChild ~= nil then
			return container
		end
	end
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui ~= nil and coreGui.FindFirstChild ~= nil then
		return coreGui
	end
	return nil
end)()

-- A previous run replaces itself cleanly; its Destroying handler disconnects old bindings.
if topGuiParent ~= nil and topGuiParent ~= PlayerGui then
	local existingTop = topGuiParent:FindFirstChild("BananaHub")
	if existingTop then
		existingTop:Destroy()
	end
end
if PlayerGui:FindFirstChild("BananaHub") then
	PlayerGui:FindFirstChild("BananaHub"):Destroy()
end

local function getViewport()
	local camera = workspace.CurrentCamera
	if camera then
		return camera.ViewportSize
	end
	return Vector2.new(1920, 1080)
end

local function computeScale(viewport)
	return math.clamp(math.min(viewport.X / 1920, viewport.Y / 1080), 0.85, 1.5) * (UiScaleSettings.scale.value / 100)
end

local function defaultHeightLimitFor(viewport)
	return math.max(MinListLimit, math.floor(viewport.Y * 0.66) - HeaderHeight - HandleHeight)
end

local function computeLayout(viewport)
	local count = #ListConfigs
	local listWidth = math.clamp(
		math.floor((viewport.X - SideMargin * 2 - ListGap * (count - 1)) / count),
		MinListWidth,
		MaxListWidth
	)
	local totalWidth = listWidth * count + ListGap * (count - 1)
	local startX = math.max(SideMargin, math.floor((viewport.X - totalWidth) / 2))
	local positions = {}
	for index, config in ipairs(ListConfigs) do
		positions[config.id] = Vector2.new(startX + (index - 1) * (listWidth + ListGap), TopMargin)
	end
	local defaultLimit = defaultHeightLimitFor(viewport)
	local settingsHeight = HeaderHeight + SettingsBodyHeight
	local settingsY = TopMargin + HeaderHeight + defaultLimit + HandleHeight + 12
	if settingsY + settingsHeight > viewport.Y - 8 then
		settingsY = math.max(TopMargin, viewport.Y - 8 - settingsHeight)
	end
	positions.settings = Vector2.new(startX, settingsY)
	positions.music = Vector2.new(startX + SettingsWindowWidth + 10, settingsY)
	return {
		listWidth = listWidth,
		positions = positions,
		defaultLimit = defaultLimit,
	}
end

local currentViewport = getViewport()
local Scale = computeScale(currentViewport)
local BaseViewport = Vector2.new(currentViewport.X / Scale, currentViewport.Y / Scale)
local Layout = computeLayout(BaseViewport)

local screenGui = make("ScreenGui", {
	Name = "BananaHub",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 2147483647,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = PlayerGui,
})
if topGuiParent ~= nil and topGuiParent ~= PlayerGui then
	local parentOk = pcall(function()
		screenGui.Parent = topGuiParent
	end)
	if not parentOk then
		screenGui.Parent = PlayerGui
	end
end
if typeof(protect_gui) == "function" then
	pcall(protect_gui, screenGui)
end
if typeof(syn) == "table" and type(syn.protect_gui) == "function" then
	pcall(syn.protect_gui, screenGui)
end
if typeof(getgenv) == "function" then
	pcall(function()
		local env = getgenv()
		if type(env) == "table" then
			env.__bananaHubGui = screenGui
		end
	end)
end

-- Root is sized to 1/Scale and scaled back up by UIScale, so all offsets below are base units.
local root = make("Frame", {
	Name = "Root",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1 / Scale, 1 / Scale),
	Visible = true,
	Parent = screenGui,
})
local uiScale = make("UIScale", { Scale = Scale, Parent = root })

-- Custom assets (logo, SFX) are fetched from GitHub once, cached locally, and mapped
-- through the executor's getcustomasset/getsynasset. Built-in ticks are the SFX fallback.
local SfxPoolSize = 3
local SfxFallbackId = "rbxasset://sounds/volume_slider.ogg"

local SfxFiles = {
	select = { url = RepoBaseUrl .. "Select.mp3", cache = "banana_cache/banana_select_v1.mp3" },
	toast = { url = RepoBaseUrl .. "NeutralToast.mp3", cache = "banana_cache/banana_toast_v1.mp3" },
}

local SfxDefs = {
	click = { source = SfxFiles.select, speed = 1.0, volume = 1.0, fallbackSpeed = 1.35, fallbackVolume = 1.0 },
	toggle = { source = SfxFiles.select, speed = 1.12, volume = 0.9, fallbackSpeed = 1.1, fallbackVolume = 0.85 },
	toggleOn = { source = SfxFiles.select, speed = 1.1, volume = 1.0, fallbackSpeed = 1.25, fallbackVolume = 0.95 },
	toggleOff = { source = SfxFiles.select, speed = 0.92, volume = 0.9, fallbackSpeed = 1.0, fallbackVolume = 0.8 },
	listOpen = { source = SfxFiles.select, speed = 1.18, volume = 0.9, fallbackSpeed = 1.3, fallbackVolume = 0.8 },
	listClose = { source = SfxFiles.select, speed = 0.86, volume = 0.85, fallbackSpeed = 1.0, fallbackVolume = 0.75 },
	overlayOpen = { source = SfxFiles.select, speed = 1.08, volume = 0.95, fallbackSpeed = 1.15, fallbackVolume = 0.85 },
	overlayClose = { source = SfxFiles.select, speed = 0.88, volume = 0.9, fallbackSpeed = 0.9, fallbackVolume = 0.8 },
	toast = { source = SfxFiles.toast, speed = 1.0, volume = 0.9, fallbackSpeed = 1.0, fallbackVolume = 0.85 },
	alert = { source = SfxFiles.toast, speed = 1.22, volume = 1.0, fallbackSpeed = 1.3, fallbackVolume = 0.95 },
}

local SfxTriggerForKind = {
	overlayOpen = "overlay",
	overlayClose = "overlay",
	listOpen = "lists",
	listClose = "lists",
	toggleOn = "modules",
	toggleOff = "modules",
	click = "controls",
	toggle = "controls",
	toast = "toast",
	alert = "toast",
}

local function customAssetFunction()
	if typeof(getcustomasset) == "function" then
		return getcustomasset
	end
	if typeof(getsynasset) == "function" then
		return getsynasset
	end
	return nil
end

local AssetCache = {}

local function loadCustomAsset(url, cachePath)
	if not url or url == "" then
		return nil
	end
	if AssetCache[cachePath] then
		return AssetCache[cachePath]
	end
	if not CacheSystem.available then
		return nil
	end
	local assetFn = customAssetFunction()
	if not assetFn then
		return nil
	end

	if not CacheSystem.readFile(cachePath) then
		local ok, body = pcall(function()
			return game:HttpGet(url)
		end)
		if not ok or type(body) ~= "string" or #body == 0 then
			return nil
		end
		if not CacheSystem.writeFile(cachePath, body) then
			return nil
		end
	end

	local assetOk, assetId = pcall(assetFn, cachePath)
	if assetOk and type(assetId) == "string" and assetId ~= "" then
		AssetCache[cachePath] = assetId
		return assetId
	end
	return nil
end

local function resolveSfxAsset(def)
	local source = def.source
	if not source then
		return nil
	end
	return loadCustomAsset(source.url, source.cache)
end

local LogoAssetId = loadCustomAsset(BrandLogoUrl, BrandLogoCache)

local function createLogoBadge(parent, size)
	if LogoAssetId then
		return make("ImageLabel", {
			Name = "Logo",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(0, size, 0, size),
			Image = LogoAssetId,
			ScaleType = Enum.ScaleType.Fit,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			Parent = parent,
		})
	end
	local badge = make("Frame", {
		Name = "Logo",
		Size = UDim2.new(0, size, 0, size),
		BackgroundColor3 = Palette.Active,
		BorderSizePixel = 0,
		Parent = parent,
	})
	addCorner(badge, math.floor(size * 0.3))
	make("TextLabel", {
		Name = "Glyph",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Text = "B",
		Font = FontBrand,
		TextSize = math.max(9, math.floor(size * 0.62)),
		TextColor3 = Palette.Ink,
		Parent = badge,
	})
	return badge
end

local SfxPools = {}

local function getSfxPool(kind)
	local pool = SfxPools[kind]
	if pool then
		return pool
	end
	local def = SfxDefs[kind] or SfxDefs.click
	local resolvedKind = SfxDefs[kind] and kind or "click"
	local customId = resolveSfxAsset(def)
	pool = {
		kind = resolvedKind,
		def = def,
		custom = customId ~= nil,
		sounds = {},
		nextIndex = 1,
	}
	for index = 1, SfxPoolSize do
		table.insert(pool.sounds, make("Sound", {
			Name = "Sfx_" .. resolvedKind .. "_" .. index,
			SoundId = customId or SfxFallbackId,
			Volume = 0,
			PlaybackSpeed = 1,
			Parent = screenGui,
		}))
	end
	SfxPools[resolvedKind] = pool
	if resolvedKind ~= kind then
		SfxPools[kind] = pool
	end
	return pool
end

local function playSfx(kind)
	if not SfxSettings.enabled.value then
		return
	end
	local category = SfxTriggerForKind[kind]
	if category and not SfxTriggerSettings[category].value then
		return
	end
	local percent = SfxSettings.volume.value
	if percent <= 0 then
		return
	end
	local pool = getSfxPool(kind)
	local def = pool.def
	local sound = pool.sounds[pool.nextIndex]
	pool.nextIndex = (pool.nextIndex % #pool.sounds) + 1

	local volumeMultiplier = pool.custom and def.volume or def.fallbackVolume
	local speed = pool.custom and def.speed or def.fallbackSpeed
	sound.Volume = (percent / 100) * 0.45 * volumeMultiplier
	sound.PlaybackSpeed = speed
	pcall(function()
		sound:Stop()
		sound.TimePosition = 0
		sound:Play()
	end)
end

make("TextButton", {
	Name = "Dim",
	BackgroundColor3 = Palette.Dim,
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Size = UDim2.new(1, 0, 1, 0),
	ZIndex = 1,
	Active = true,
	Parent = root,
})

local Connections = {}
local Unloaded = false

-- Warm custom asset pools and SFX instances in the background.
task.spawn(function()
	for kind in pairs(SfxDefs) do
		if Unloaded then
			return
		end
		pcall(getSfxPool, kind)
	end
end)

local function track(connection)
	table.insert(Connections, connection)
	return connection
end

-- Forward declarations for cross-referenced UI functions.
local saveState
local refreshSetting
local refreshHeader
local refreshList
local refreshResizeHandle
local setCollapsed
local bringToFront
local setOverlayVisible
local showToast
local setModuleSettingsOpen
local refreshRow
local toggleSettingsWindow
local resetLayout
local resetModules
local buildSettingsPanel
local beginWindowDrag
local beginResizeDrag
local refreshActionRow
local runScriptAction
local updateViewport
local toggleMusicWindow
local refreshMusicWindow
local refreshPanelToggles
local ActionRows = {}
local ModuleByName = {}
local openPanel
local hidePanel
local isPanelOpen
local cancelWindowMotion
local refreshActiveModulesHud
local toggleActiveModulesHud
local updateActiveModulesHudLayout
local resetActiveModulesHud
local cancelActiveModulesHudDrag
local RuntimeCleanups = {}
local moduleTick

local WindowList = {}
local WindowMap = {}
local listWindows = {}
local OrderedModules = {}
local topZ = 10
local activeWindowDrag = nil
local activeSliderDrag = nil
local activeResizeDrag = nil
local listeningSetting = nil
local overlayVisible = false
local previousMouseBehavior = Enum.MouseBehavior.Default
local previousMouseIconEnabled = true
local toastToken = 0
local CursorBindName = "BananaOverlayCursor"
local cursorBound = false

-- Runs late in the frame so the shift lock controller cannot re-lock the cursor.
local function forceOverlayCursor()
	if Unloaded or not overlayVisible then
		return
	end
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	if not UserInputService.MouseIconEnabled then
		UserInputService.MouseIconEnabled = true
	end
end

local function bindOverlayCursor()
	if cursorBound then
		return
	end
	local ok = pcall(function()
		RunService:BindToRenderStep(CursorBindName, 3000, forceOverlayCursor)
	end)
	if ok then
		cursorBound = true
	end
end

local function unbindOverlayCursor()
	if not cursorBound then
		return
	end
	cursorBound = false
	pcall(function()
		RunService:UnbindFromRenderStep(CursorBindName)
	end)
end

isPanelOpen = function(win)
	return win ~= nil and win.frame ~= nil and win.frame.Visible == true and win.hiding ~= true and win.collapsed ~= true
end

cancelWindowMotion = function(win)
	if win.resetTween then
		pcall(function()
			win.resetTween:Cancel()
		end)
		win.resetTween = nil
	end
	if win.slideTween then
		pcall(function()
			win.slideTween:Cancel()
		end)
		win.slideTween = nil
	end
end

local function panelRestPosition(win)
	return UDim2.fromOffset(win.pos.X, win.pos.Y)
end

openPanel = function(win, persist)
	if not win then
		return
	end
	win.hideToken += 1
	local wasHidden = win.frame.Visible ~= true
	local wasHiding = win.hiding == true
	local wasCollapsed = win.collapsed == true
	win.hiding = false
	win.frame.Visible = true
	if win.collapsed then
		setCollapsed(win, false, false, false)
	end
	bringToFront(win)
	if wasHidden or wasHiding then
		if wasHidden then
			win.frame.Position = UDim2.fromOffset(win.pos.X, win.pos.Y + PanelSlideOffset)
		end
		win.slideTween = tweenProps(win.frame, "panelSlide", PanelOpenTweenInfo, {
			Position = panelRestPosition(win),
		})
	elseif wasCollapsed then
		win.frame.Position = panelRestPosition(win)
	end
	if refreshPanelToggles then
		refreshPanelToggles()
	end
	if persist then
		saveState()
	end
end

hidePanel = function(win, persist)
	if not win then
		return
	end
	if win.frame.Visible ~= true then
		win.hiding = false
		win.frame.Position = panelRestPosition(win)
		if refreshPanelToggles then
			refreshPanelToggles()
		end
		if persist then
			saveState()
		end
		return
	end
	win.hideToken += 1
	local token = win.hideToken
	if win.collapsed then
		win.hiding = false
		win.frame.Visible = false
		win.frame.Position = panelRestPosition(win)
		win.slideTween = nil
		if refreshPanelToggles then
			refreshPanelToggles()
		end
		if persist then
			saveState()
		end
		return
	end
	win.hiding = true
	win.slideTween = tweenProps(win.frame, "panelSlide", PanelCloseTweenInfo, {
		Position = UDim2.fromOffset(win.pos.X, win.pos.Y + PanelSlideOffset),
	})
	if refreshPanelToggles then
		refreshPanelToggles()
	end
	if persist then
		saveState()
	end
	task.delay(PanelCloseTime + 0.01, function()
		if Unloaded or win.hideToken ~= token then
			return
		end
		win.hiding = false
		win.frame.Visible = false
		win.frame.Position = panelRestPosition(win)
		win.slideTween = nil
		if refreshPanelToggles then
			refreshPanelToggles()
		end
	end)
end

-- Shared WASOR / xzyp music engine. The engine keeps its own cache under xzyp/
-- so tracks downloaded by WASOR or Banana are immediately available to both.
local MusicEngineUrl = "https://raw.githubusercontent.com/MizunoSync/WASOR/main/musicplayer.lua"
local MusicEngineCache = "xzyp/System/banana_musicplayer_v1.lua"
local MusicEngineApiVersion = 2

local function getMusicBackgroundGain()
	return math.clamp(MusicSettings.background.value / 100, 0, 1)
end
local function getMusicContextGain()
	if overlayVisible then
		return math.clamp(MusicSettings.volume.value / 100, 0, 1)
	end
	return getMusicBackgroundGain()
end

local musicEngine = nil
local musicEngineError = nil
local musicGain = 0
local musicSongsCache = {}
local musicSearchResults = {}
local musicListSignature = nil
local musicTab = "all"
local musicPollElapsed = 0
local activeMusicSeek = nil

local function getExecutorEnv()
	if typeof(getgenv) ~= "function" then
		return nil
	end
	local ok, env = pcall(getgenv)
	if ok and type(env) == "table" then
		return env
	end
	return nil
end

local function currentMusicEngine()
	local env = getExecutorEnv()
	local player = env and env.xzypPlayer or nil
	if type(player) == "table" and player.BananaApi == MusicEngineApiVersion then
		return player
	end
	return nil
end

local function patchMusicEngineSource(source)
	if type(source) ~= "string" or #source < 1000 then
		return nil, "Music engine source is empty."
	end
	if source:find("BananaApi = 2,", 1, true) and source:find("DeleteSong = function(path)", 1, true) then
		return source, nil
	end
	if source:find("BananaApi = 1,", 1, true) then
		source = source:gsub("BananaApi = 1,", [====[        BananaApi = 2,
        DeleteSong = function(path)
            local sObj = nil
            for _, song in ipairs(RT.songs) do
                if song.path == path then
                    sObj = song
                    break
                end
            end
            if sObj == nil then
                return false
            end
            if type(delfile) ~= "function" then
                return false
            end
            local ok, result = pcall(delfile, sObj.path)
            if not ok or result == false then
                return false
            end
            local checked, exists = pcall(isfile, sObj.path)
            if not checked or exists then
                return false
            end
            if RT.cur == sObj then
                RT.playbackRevision = (RT.playbackRevision or 0) + 1
                RT.playing, RT.seeking, RT.cur = false, false, nil
                RT.pausedAt = 0
                Sound:Stop()
                Sound.SoundId = ""
                Lyrics.reset()
                Lyrics.setStatus("IDLE", "Idle", nil, CLR.TEXT_MUTED, false)
                setTrackTitleText("No track playing")
                UI.MiniTitle.Text = "xzyp"
                UI.MiniArt.Image, UI.CoverImg.Image = RT.defaultCover, RT.defaultCover
                UI.TrackSub.Text = "Track removed"
                UI.TrackSub.TextColor3 = CLR.TEXT_SECONDARY
                UI.SourceTag.Text = "IDLE"
            end
            if RT.library then
                RT.library.favorites[sObj.path], RT.library.excluded[sObj.path] = nil, nil
                if type(RT.library.lists) == "table" then
                    for _, list in pairs(RT.library.lists) do
                        if type(list) == "table" then
                            list[sObj.path] = nil
                        end
                    end
                end
                saveState()
            end
            if RT.lastSong == sObj then
                RT.lastSong = nil
            end
            if State.lastSong == sObj.path then
                State.lastSong = ""
                saveState()
            end
            local idxPos = table.find(RT.songs, sObj)
            if idxPos then
                table.remove(RT.songs, idxPos)
            end
            if type(RT.songRows) == "table" then
                local rowInfo = RT.songRows[sObj]
                if type(rowInfo) == "table" and rowInfo.Row then
                    pcall(function() rowInfo.Row:Destroy() end)
                end
                RT.songRows[sObj] = nil
            end
            pcall(refreshPlayStateUI)
            return true
        end,
        ]====], 1)
		return source, nil
	end

	local searchAnchor = "local function renderSearchResults(results)\n    for _, child in ipairs(UI.SearchResultsScroll:GetChildren()) do"
	local searchReplacement = "local function renderSearchResults(results)\n    RT.lastSearchResults = results\n    for _, child in ipairs(UI.SearchResultsScroll:GetChildren()) do"
	local searchStart = source:find(searchAnchor, 1, true)
	if searchStart then
		source = source:sub(1, searchStart - 1) .. searchReplacement .. source:sub(searchStart + #searchAnchor)
	end

	local anchor = "        GetLyricStatus = function()\n            return RT.lyricStatus, RT.lyricMatchLabel, RT.lyricSourceName\n        end,"
	local anchorStart = source:find(anchor, 1, true)
	if not anchorStart then
		return nil, "Music engine layout changed."
	end
	if not searchStart then
		return nil, "Music engine search layout changed."
	end

	local methods = [====[
        BananaApi = 2,
        DeleteSong = function(path)
            local sObj = nil
            for _, song in ipairs(RT.songs) do
                if song.path == path then
                    sObj = song
                    break
                end
            end
            if sObj == nil then
                return false
            end
            if type(delfile) ~= "function" then
                return false
            end
            local ok, result = pcall(delfile, sObj.path)
            if not ok or result == false then
                return false
            end
            local checked, exists = pcall(isfile, sObj.path)
            if not checked or exists then
                return false
            end
            if RT.cur == sObj then
                RT.playbackRevision = (RT.playbackRevision or 0) + 1
                RT.playing, RT.seeking, RT.cur = false, false, nil
                RT.pausedAt = 0
                Sound:Stop()
                Sound.SoundId = ""
                Lyrics.reset()
                Lyrics.setStatus("IDLE", "Idle", nil, CLR.TEXT_MUTED, false)
                setTrackTitleText("No track playing")
                UI.MiniTitle.Text = "xzyp"
                UI.MiniArt.Image, UI.CoverImg.Image = RT.defaultCover, RT.defaultCover
                UI.TrackSub.Text = "Track removed"
                UI.TrackSub.TextColor3 = CLR.TEXT_SECONDARY
                UI.SourceTag.Text = "IDLE"
            end
            if RT.library then
                RT.library.favorites[sObj.path], RT.library.excluded[sObj.path] = nil, nil
                if type(RT.library.lists) == "table" then
                    for _, list in pairs(RT.library.lists) do
                        if type(list) == "table" then
                            list[sObj.path] = nil
                        end
                    end
                end
                saveState()
            end
            if RT.lastSong == sObj then
                RT.lastSong = nil
            end
            if State.lastSong == sObj.path then
                State.lastSong = ""
                saveState()
            end
            local idxPos = table.find(RT.songs, sObj)
            if idxPos then
                table.remove(RT.songs, idxPos)
            end
            if type(RT.songRows) == "table" then
                local rowInfo = RT.songRows[sObj]
                if type(rowInfo) == "table" and rowInfo.Row then
                    pcall(function() rowInfo.Row:Destroy() end)
                end
                RT.songRows[sObj] = nil
            end
            pcall(refreshPlayStateUI)
            return true
        end,
        Next = function()
            step(1)
        end,
        Prev = function()
            step(-1)
        end,
        ToggleShuffle = function()
            Opts.shuffle = not Opts.shuffle
            State.shuffle = Opts.shuffle
            syncModeButtons()
            saveState()
            return Opts.shuffle
        end,
        ToggleLoopOne = function()
            Opts.loopOne = not Opts.loopOne
            State.loopOne = Opts.loopOne
            syncModeButtons()
            saveState()
            return Opts.loopOne
        end,
        PlayPath = function(path)
            for _, song in ipairs(RT.songs) do
                if song.path == path then
                    playSong(song)
                    return true
                end
            end
            return false
        end,
        GetState = function()
            local cur = RT.cur
            local status = "Idle"
            if cur then
                if RT.playing then
                    status = "Playing"
                elseif RT.stopped then
                    status = "Stopped"
                else
                    status = "Paused"
                end
            end
            local msgColor = UI.ImportStatus and UI.ImportStatus.TextColor3
            local statusKind = "idle"
            if msgColor == CLR.STATUS_OK then
                statusKind = "ok"
            elseif msgColor == CLR.STATUS_ERR then
                statusKind = "err"
            elseif msgColor == CLR.STATUS_WARN then
                statusKind = "warn"
            end
            return {
                status = status,
                title = cur and cur.name or "",
                creator = cur and cur.creator or "",
                source = cur and cur.source or "",
                path = cur and cur.path or "",
                timePosition = Sound.TimePosition or 0,
                timeLength = Sound.TimeLength or 0,
                volume = Opts.volume,
                shuffle = Opts.shuffle == true,
                loopOne = Opts.loopOne == true,
                downloading = RT.downloading == true,
                searching = RT.searching == true,
                statusText = UI.ImportStatus and UI.ImportStatus.Text or "",
                statusKind = statusKind,
                lyricStatus = RT.lyricStatus,
                lyricLabel = RT.lyricMatchLabel,
                songCount = #RT.songs,
                cover = coverOf(cur),
            }
        end,
        GetSongs = function()
            local out = {}
            for index, song in ipairs(RT.songs) do
                out[#out + 1] = {
                    index = index,
                    path = song.path,
                    name = song.name,
                    creator = song.creator,
                    source = song.source,
                    ytId = song.ytId,
                    favorite = RT.library.favorites[song.path] == true,
                    excluded = RT.library.excluded[song.path] == true,
                }
            end
            return out
        end,
        ToggleFavorite = function(path)
            local favorites = RT.library.favorites
            favorites[path] = not favorites[path] or nil
            saveState()
            refreshQueueVisuals()
            return favorites[path] == true
        end,
        ToggleExcluded = function(path)
            local excluded = RT.library.excluded
            excluded[path] = not excluded[path] or nil
            saveState()
            refreshQueueVisuals()
            return excluded[path] == true
        end,
        Search = function(query)
            RT.lastSearchResults = nil
            RT.schedule(0, function()
                handleSearchOrImport(query)
            end)
        end,
        DownloadResult = function(result)
            if type(result) ~= "table" then
                return
            end
            RT.schedule(0, function()
                downloadYoutubeById(result.id, result.title, result.creator, nil, false)
            end)
        end,
        GetSearchResults = function()
            return RT.lastSearchResults or {}
        end,
        ClearSearchResults = function()
            RT.lastSearchResults = {}
            pcall(setSearchResultsExpanded, false)
            if UI.ImportStatus then
                UI.ImportStatus.Text = ""
            end
        end,
        GetVolume = function()
            return Opts.volume
        end,
        HideGui = function()
            if UI.Gui then
                UI.Gui.Enabled = false
            end
        end,
]====]
	local endIdx = anchorStart + #anchor - 1
	return source:sub(1, endIdx) .. "\n" .. methods .. source:sub(endIdx + 1), nil
end

local function readMusicEngineSource()
	if CacheSystem.available then
		local cached = CacheSystem.readFile(MusicEngineCache)
		if type(cached) == "string" and #cached > 1000 then
			return cached, nil
		end
	end
	local ok, body = pcall(function()
		return game:HttpGet(MusicEngineUrl)
	end)
	if ok and type(body) == "string" and #body > 1000 then
		if CacheSystem.available then
			CacheSystem.writeFile(MusicEngineCache, body)
		end
		return body, nil
	end
	return nil, "Could not download the shared music engine."
end

local function applyMusicVolume()
	local engine = musicEngine
	if not engine then
		return
	end
	local fraction = math.clamp(MusicSettings.master.value / 100, 0, 1)
	pcall(function()
		engine.Transport.Volume(fraction)
	end)
end

local function ensureMusicEngine()
	local existing = currentMusicEngine()
	if existing then
		musicEngine = existing
		musicEngineError = nil
		return existing, nil
	end
	if typeof(loadstring) ~= "function" then
		musicEngineError = "Executor does not support music loadstring."
		return nil, musicEngineError
	end

	local raw, readErr = readMusicEngineSource()
	if not raw then
		musicEngineError = readErr or "Music engine source missing."
		return nil, musicEngineError
	end
	local patched, patchErr = patchMusicEngineSource(raw)
	if not patched then
		musicEngineError = patchErr or "Music engine could not be prepared."
		return nil, musicEngineError
	end

	local env = getExecutorEnv()
	if env and type(env.xzypPlayer) == "table" then
		pcall(function()
			env.xzypPlayer.Destroy()
		end)
		env.xzypPlayer = nil
	end

	local fn, compileErr = loadstring(patched)
	if not fn then
		musicEngineError = "Music engine parse error: " .. tostring(compileErr)
		return nil, musicEngineError
	end
	local ok, runErr = pcall(fn)
	if not ok then
		musicEngineError = "Music engine error: " .. tostring(runErr)
		return nil, musicEngineError
	end

	local player = env and env.xzypPlayer or nil
	if type(player) ~= "table" or player.BananaApi ~= MusicEngineApiVersion then
		musicEngineError = "Music engine did not expose the Banana API."
		return nil, musicEngineError
	end
	musicEngine = player
	musicEngineError = nil
	musicGain = getMusicContextGain()
	pcall(function()
		player.HideGui()
	end)
	applyMusicVolume()
	return player, nil
end

local function stopMusicEngine()
	local engine = musicEngine
	if engine then
		if engine.Sound then
			pcall(function()
				engine.Sound:Stop()
			end)
		end
		pcall(function()
			engine.Destroy()
		end)
		local env = getExecutorEnv()
		if env and env.xzypPlayer == engine then
			env.xzypPlayer = nil
		end
	end
	musicEngine = nil
	musicGain = 0
end

local function cleanup()
	if Unloaded then
		return
	end
	pcall(saveState)
	Unloaded = true
	toastToken += 1
	if RuntimeCleanups.censor then
		pcall(RuntimeCleanups.censor)
	end
	if RuntimeCleanups.movement then
		pcall(RuntimeCleanups.movement)
	end
	for _, key in ipairs({ "propEsp", "lighting", "overlayBlockers", "instantPrompts", "giveBTools", "chams", "vcBooster", "esp", "modDetector", "touchHazards", "respawn", "combatTools", "doorBlackHole", "antiCheat", "screwdriver", "ziptieAura", "basicMovement", "illnessExtras", "aimbot", "triggerbot", "crosshair", "removeViewbob", "thirdPersonCamera", "wallbang", "silentAim", "taserAimbot", "intercomAnywhere", "intercomSpam", "intercomMorse" }) do
		local fn = RuntimeCleanups[key]
		if type(fn) == "function" then
			pcall(fn)
		end
	end
	unbindOverlayCursor()
	stopMusicEngine()
	if overlayVisible then
		pcall(function()
			UserInputService.MouseBehavior = previousMouseBehavior
		end)
		pcall(function()
			UserInputService.MouseIconEnabled = previousMouseIconEnabled
		end)
	end
	for _, connection in ipairs(Connections) do
		connection:Disconnect()
	end
	table.clear(Connections)
end

track(screenGui.Destroying:Connect(cleanup))

local function clampWindowPos(pos, win)
	local maxX = math.max(0, BaseViewport.X - win.width)
	local maxY = math.max(0, BaseViewport.Y - HeaderHeight)
	return Vector2.new(
		math.clamp(pos.X, 0, maxX),
		math.clamp(pos.Y, 0, maxY)
	)
end

local function maxHeightLimit(win)
	return math.max(MinListLimit, BaseViewport.Y - win.pos.Y - HeaderHeight - HandleHeight - BottomMargin)
end

bringToFront = function(win)
	topZ += 1
	win.frame.ZIndex = topZ
end

local function savedWindow(windowId)
	if type(savedState) == "table" and type(savedState.windows) == "table" then
		local data = savedState.windows[windowId]
		if type(data) == "table" then
			return data
		end
	end
	return nil
end

local function formatNumber(value, step)
	if step >= 1 then
		return tostring(math.floor(value + 0.5))
	end
	if step >= 0.1 then
		return string.format("%.1f", value)
	end
	return string.format("%.2f", value)
end

refreshHeader = function(win)
	local hovered = win.headerHovered == true
	tweenColor(win.header, "BackgroundColor3", hovered and Palette.Surface or Palette.Base)
	local restBarColor = win.accentColor == Palette.Lavender and Palette.Lavender or Palette.Soft
	local barColor = hovered and Palette.Ice or restBarColor
	for _, bar in ipairs(win.chevronBars) do
		tweenColor(bar, "BackgroundColor3", barColor)
	end
	tweenColor(win.stripe, "BackgroundColor3", (not win.collapsed) and win.accentColor or Palette.Header)
end

-- Explicit arm poses: right-pointing when collapsed, down-pointing when expanded.
-- The arms are tweened directly instead of rotating a parent container.
local ChevronPoses = {
	Right = {
		{ Position = UDim2.new(0.5, 0, 0.5, -2.9), Rotation = 45 },
		{ Position = UDim2.new(0.5, 0, 0.5, 2.9), Rotation = -45 },
	},
	Down = {
		{ Position = UDim2.new(0.5, 2.9, 0.5, 0), Rotation = 135 },
		{ Position = UDim2.new(0.5, -2.9, 0.5, 0), Rotation = 45 },
	},
}

local function createChevron(parent, expanded)
	local chevron = make("Frame", {
		Name = "Chevron",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 12, 0, 12),
		Parent = parent,
	})
	local pose = expanded and ChevronPoses.Down or ChevronPoses.Right
	local function createArm(name, armPose)
		local arm = make("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = armPose.Position,
			Size = UDim2.new(0, 8.5, 0, 2.2),
			BackgroundColor3 = Palette.Soft,
			BorderSizePixel = 0,
			Rotation = armPose.Rotation,
			Parent = chevron,
		})
		addCorner(arm, 1)
		return arm
	end
	local armA = createArm("ArmA", pose[1])
	local armB = createArm("ArmB", pose[2])
	return chevron, { armA, armB }
end

local activeTeamPopup = nil
local activeTeamPopupBackdrop = nil
local function closeTeamPopup()
	if activeTeamPopup ~= nil then
		local popup = activeTeamPopup
		activeTeamPopup = nil
		pcall(function()
			popup:Destroy()
		end)
	end
	if activeTeamPopupBackdrop ~= nil then
		local backdrop = activeTeamPopupBackdrop
		activeTeamPopupBackdrop = nil
		pcall(function()
			backdrop:Destroy()
		end)
	end
end
local function parseTeamTokens(raw)
	local tokens = {}
	local seen = {}
	for piece in string.gmatch(tostring(raw or ""), "[^,;\n]+") do
		local token = string.match(piece, "^%s*(.-)%s*$")
		if token ~= "" and not seen[token] then
			seen[token] = true
			tokens[#tokens + 1] = token
		end
	end
	return tokens
end
local function getGameTeamNames()
	local names = {}
	local ok, teamsService = pcall(function()
		return game:GetService("Teams")
	end)
	if ok and teamsService then
		local okTeams, list = pcall(function()
			return teamsService:GetTeams()
		end)
		if okTeams and type(list) == "table" then
			for _, team in ipairs(list) do
				local teamName = nil
				pcall(function()
					teamName = team.Name
				end)
				if type(teamName) == "string" and teamName ~= "" then
					names[#names + 1] = teamName
				end
			end
		end
	end
	table.sort(names)
	return names
end
local function openTeamPopup(setting, anchor)
	closeTeamPopup()
	local names = getGameTeamNames()
	local tokens = parseTeamTokens(setting.value)
	local function isSelected(name)
		for _, token in ipairs(tokens) do
			if token == name then
				return true
			end
		end
		return false
	end
	local backdrop = make("TextButton", {
		Name = "TeamPickerBackdrop",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 6900,
		Parent = root,
	})
	activeTeamPopupBackdrop = backdrop
	track(backdrop.MouseButton1Click:Connect(function()
		playSfx("click")
		closeTeamPopup()
	end))
	local absPos = anchor.AbsolutePosition
	local absSize = anchor.AbsoluteSize
	local rowHeight = 24
	local listHeight = math.min(math.max(#names, 1), 9) * (rowHeight + 2) + 8
	local x = absPos.X / Scale
	local y = absPos.Y / Scale + absSize.Y / Scale + 4
	y = math.min(y, math.max(8, BaseViewport.Y - listHeight - 12))
	local popup = make("Frame", {
		Name = "TeamPickerPopup",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(absSize.X / Scale, listHeight),
		BackgroundColor3 = Palette.Surface,
		BorderSizePixel = 0,
		ZIndex = 7000,
		Parent = root,
	})
	addCorner(popup, 4)
	addStroke(popup, Palette.Line, 1, 0)
	local scroll = make("ScrollingFrame", {
		Name = "Teams",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, math.max(0, #names) * (rowHeight + 2)),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Palette.Highlight,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 7001,
		Parent = popup,
	})
	make("UIListLayout", {
		Parent = scroll,
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
	})
	if #names == 0 then
		make("TextLabel", {
			Name = "Empty",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, rowHeight),
			BackgroundTransparency = 1,
			Text = "No teams in game",
			Font = FontBody,
			TextSize = 11,
			TextColor3 = Palette.Soft,
			ZIndex = 7002,
			Parent = scroll,
		})
	else
		local entries = {}
		for index, name in ipairs(names) do
			local entry = make("TextButton", {
				Name = "Team_" .. name,
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, rowHeight),
				BackgroundColor3 = isSelected(name) and Palette.Header or Palette.Row,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = (isSelected(name) and "✓ " or "   ") .. name,
				Font = FontBody,
				TextSize = 11,
				TextColor3 = isSelected(name) and Palette.Highlight or Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 7002,
				Parent = scroll,
			})
			addCorner(entry, 3)
			entries[name] = entry
			track(entry.MouseButton1Click:Connect(function()
				playSfx("click")
				local updated = parseTeamTokens(setting.value)
				local found = nil
				for tokenIndex, token in ipairs(updated) do
					if token == name then
						found = tokenIndex
						break
					end
				end
				if found then
					table.remove(updated, found)
				else
					updated[#updated + 1] = name
				end
				table.sort(updated)
				setting.value = table.concat(updated, ", ")
				tokens = updated
				for teamName, button in pairs(entries) do
					local selected = isSelected(teamName)
					button.Text = (selected and "✓ " or "   ") .. teamName
					button.BackgroundColor3 = selected and Palette.Header or Palette.Row
					button.TextColor3 = selected and Palette.Highlight or Palette.Text
				end
				refreshSetting(setting)
				saveState()
			end))
		end
	end
	activeTeamPopup = popup
end

local function createSettingControl(parent, setting, order)
	local kind = setting.kind
	local height = 34
	if kind == "slider" then
		height = 46
	elseif kind == "dropdown" or kind == "keybind" then
		height = 50
	elseif kind == "text" then
		height = 52
	elseif kind == "info" then
		height = 26
	end

	local row = make("Frame", {
		Name = "Setting_" .. setting.id,
		LayoutOrder = order,
		Size = UDim2.new(1, -16, 0, height),
		BackgroundColor3 = Palette.Row,
		BorderSizePixel = 0,
		Parent = parent,
	})
	addCorner(row, 4)

	if kind == "slider" then
		local label = make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 5),
			Size = UDim2.new(1, -90, 0, 16),
			Text = setting.label,
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		local valueLabel = make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(1, -74, 0, 5),
			Size = UDim2.new(0, 64, 0, 16),
			Text = "",
			Font = FontMono,
			TextSize = 11,
			TextColor3 = Palette.Soft,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = row,
		})
		local bar = make("Frame", {
			Position = UDim2.new(0, 10, 0, 30),
			Size = UDim2.new(1, -20, 0, 6),
			BackgroundColor3 = Palette.Header,
			BorderSizePixel = 0,
			Parent = row,
		})
		addCorner(bar, 3)
		local fill = make("Frame", {
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = Palette.Highlight,
			BorderSizePixel = 0,
			Parent = bar,
		})
		addCorner(fill, 3)
		local knob = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.new(0, 12, 0, 12),
			BackgroundColor3 = Palette.Ice,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = bar,
		})
		addCorner(knob, 6)
		local hit = make("TextButton", {
			Position = UDim2.new(0, 0, 0, 23),
			Size = UDim2.new(1, 0, 0, 23),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 3,
			Parent = row,
		})
		setting.ui = { label = label, valueLabel = valueLabel, fill = fill, knob = knob, hit = hit }
		track(hit.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			if activeWindowDrag or activeResizeDrag then
				return
			end
			local range = setting.max - setting.min
			activeSliderDrag = {
				setting = setting,
				startMouseX = input.Position.X,
				startAlpha = range > 0 and (setting.value - setting.min) / range or 0,
				width = math.max(hit.AbsoluteSize.X, 1),
			}
		end))
	elseif kind == "toggle" then
		local label = make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 0),
			Size = UDim2.new(1, -60, 1, 0),
			Text = setting.label,
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		local switch = make("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0, 36, 0, 18),
			BackgroundColor3 = Palette.Header,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Parent = row,
		})
		addCorner(switch, 9)
		local knob = make("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 3, 0.5, 0),
			Size = UDim2.new(0, 12, 0, 12),
			BackgroundColor3 = Palette.Soft,
			BorderSizePixel = 0,
			Parent = switch,
		})
		addCorner(knob, 6)
		setting.ui = { label = label, switch = switch, knob = knob }
		track(switch.MouseButton1Click:Connect(function()
			setting.value = not setting.value
			refreshSetting(setting)
			playSfx("click")
			saveState()
		end))
	elseif kind == "dropdown" then
		local label = make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 5),
			Size = UDim2.new(1, -20, 0, 16),
			Text = setting.label,
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		local button = make("TextButton", {
			Position = UDim2.new(0, 10, 0, 25),
			Size = UDim2.new(1, -20, 0, 21),
			BackgroundColor3 = Palette.Header,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Font = FontMono,
			TextSize = 11,
			TextColor3 = Palette.Text,
			Parent = row,
		})
		addCorner(button, 4)
		setting.ui = { label = label, button = button, hovered = false }
		track(button.MouseEnter:Connect(function()
			setting.ui.hovered = true
			refreshSetting(setting)
		end))
		track(button.MouseLeave:Connect(function()
			setting.ui.hovered = false
			refreshSetting(setting)
		end))
		track(button.MouseButton1Click:Connect(function()
			local options = setting.options
			local nextValue = options[1]
			for index = 1, #options do
				if options[index] == setting.value then
					nextValue = options[(index % #options) + 1]
					break
				end
			end
			setting.value = nextValue
			refreshSetting(setting)
			playSfx("click")
			saveState()
		end))
	elseif kind == "keybind" then
		local label = make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 5),
			Size = UDim2.new(1, -20, 0, 16),
			Text = setting.label,
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		local button = make("TextButton", {
			Position = UDim2.new(0, 10, 0, 25),
			Size = UDim2.new(1, -20, 0, 21),
			BackgroundColor3 = Palette.Header,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Font = FontMono,
			TextSize = 11,
			TextColor3 = Palette.Text,
			Parent = row,
		})
		addCorner(button, 4)
		setting.ui = { label = label, button = button, hovered = false }
		track(button.MouseEnter:Connect(function()
			setting.ui.hovered = true
			refreshSetting(setting)
		end))
		track(button.MouseLeave:Connect(function()
			setting.ui.hovered = false
			refreshSetting(setting)
		end))
		track(button.MouseButton1Click:Connect(function()
			playSfx("click")
			if listeningSetting == setting then
				listeningSetting = nil
				refreshSetting(setting)
				return
			end
			local previous = listeningSetting
			listeningSetting = setting
			if previous then
				refreshSetting(previous)
			end
			refreshSetting(setting)
		end))
		track(button.MouseButton2Click:Connect(function()
			if listeningSetting == setting then
				listeningSetting = nil
			end
			setting.value = "None"
			refreshSetting(setting)
			playSfx("click")
			saveState()
		end))
	elseif kind == "button" then
		local button = make("TextButton", {
			Position = UDim2.new(0, 4, 0, 3),
			Size = UDim2.new(1, -8, 0, 28),
			BackgroundColor3 = Palette.Header,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = setting.label,
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			Parent = row,
		})
		addCorner(button, 4)
		setting.ui = { button = button, hovered = false }
		track(button.MouseEnter:Connect(function()
			setting.ui.hovered = true
			tweenColor(button, "BackgroundColor3", Palette.Highlight)
			tweenColor(button, "TextColor3", Palette.Base)
		end))
		track(button.MouseLeave:Connect(function()
			setting.ui.hovered = false
			tweenColor(button, "BackgroundColor3", Palette.Header)
			tweenColor(button, "TextColor3", Palette.Text)
			end))
		track(button.MouseButton1Click:Connect(function()
			playSfx("click")
			if type(setting.onClick) == "function" then
				pcall(setting.onClick)
			end
		end))
	elseif kind == "info" then
		local label = make("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 0),
			Size = UDim2.new(1, -20, 1, 0),
			Text = setting.text or "",
			Font = FontBody,
			TextSize = 11,
			TextColor3 = Palette.Soft,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		setting.ui = { label = label }
	elseif kind == "text" then
		local label = make("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 5),
			Size = UDim2.new(1, -20, 0, 16),
			Text = setting.label,
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		if setting.teamPicker then
			local button = make("TextButton", {
				Name = "Input",
				Position = UDim2.new(0, 10, 0, 25),
				Size = UDim2.new(1, -20, 0, 21),
				BackgroundColor3 = Palette.Header,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "Select teams...",
				Font = FontMono,
				TextSize = 10,
				TextColor3 = Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
			addCorner(button, 4)
			setting.ui = { label = label, input = button, teamPicker = true }
			track(button.MouseEnter:Connect(function()
				tweenColor(button, "BackgroundColor3", Palette.Highlight)
				tweenColor(button, "TextColor3", Palette.Base)
			end))
			track(button.MouseLeave:Connect(function()
				tweenColor(button, "BackgroundColor3", Palette.Header)
				tweenColor(button, "TextColor3", Palette.Text)
			end))
			track(button.MouseButton1Click:Connect(function()
				playSfx("click")
				openTeamPopup(setting, button)
			end))
		else
			local input = make("TextBox", {
			Name = "Input",
			Position = UDim2.new(0, 10, 0, 25),
			Size = UDim2.new(1, -20, 0, 21),
			BackgroundColor3 = Palette.Header,
			BorderSizePixel = 0,
			ClearTextOnFocus = false,
			Text = "",
			PlaceholderText = setting.placeholder or "",
			PlaceholderColor3 = Palette.Soft,
			Font = FontMono,
			TextSize = 10,
			TextColor3 = Palette.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		addCorner(input, 4)
		setting.ui = { label = label, input = input }
		track(input.Focused:Connect(function()
			tweenColor(input, "BackgroundColor3", Palette.Ink)
		end))
		track(input.FocusLost:Connect(function()
			setting.value = input.Text
			refreshSetting(setting)
			tweenColor(input, "BackgroundColor3", Palette.Header)
			playSfx("toggle")
			saveState()
		end))
	end

	end

	refreshSetting(setting)
	return height
end


refreshSetting = function(setting)
	local ui = setting.ui
	if not ui then
		return
	end
	if setting.kind == "slider" then
		local range = setting.max - setting.min
		local alpha = range > 0 and (setting.value - setting.min) / range or 0
		alpha = math.clamp(alpha, 0, 1)
		ui.fill.Size = UDim2.new(alpha, 0, 1, 0)
		ui.knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		ui.valueLabel.Text = formatNumber(setting.value, setting.step) .. (setting.suffix or "")
	elseif setting.kind == "toggle" then
		local first = ui.toggleState == nil
		if first or ui.toggleState ~= setting.value then
			ui.toggleState = setting.value
			local switchColor = setting.value and Palette.Active or Palette.Header
			local knobColor = setting.value and Palette.Ink or Palette.Soft
			local knobPos = setting.value and UDim2.new(1, -15, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
			if first then
				ui.switch.BackgroundColor3 = switchColor
				ui.knob.BackgroundColor3 = knobColor
				ui.knob.Position = knobPos
			else
				tweenColor(ui.switch, "BackgroundColor3", switchColor)
				tweenColor(ui.knob, "BackgroundColor3", knobColor)
				tweenProps(ui.knob, "Position", SwitchTweenInfo, { Position = knobPos })
			end
		end
	elseif setting.kind == "dropdown" then
		ui.button.Text = "<  " .. tostring(setting.value) .. "  >"
		tweenColor(ui.button, "BackgroundColor3", ui.hovered and Palette.Highlight or Palette.Header)
		tweenColor(ui.button, "TextColor3", ui.hovered and Palette.Base or Palette.Text)
	elseif setting.kind == "keybind" then
		if listeningSetting == setting then
			ui.button.Text = "Press a key..."
			ui.button.TextSize = 10
			tweenColor(ui.button, "BackgroundColor3", Palette.Highlight)
			tweenColor(ui.button, "TextColor3", Palette.Base)
		else
			ui.button.Text = tostring(setting.value)
			ui.button.TextSize = 11
			tweenColor(ui.button, "BackgroundColor3", ui.hovered and Palette.Highlight or Palette.Header)
			tweenColor(ui.button, "TextColor3", ui.hovered and Palette.Base or Palette.Text)
		end
	elseif setting.kind == "text" then
		if setting.teamPicker then
			local value = tostring(setting.value or "")
			ui.input.Text = value ~= "" and value or "Select teams..."
		else
			ui.input.Text = tostring(setting.value or "")
		end
	elseif setting.kind == "info" then
		ui.label.Text = tostring(setting.text or "")
	end
end

refreshResizeHandle = function(win)
	if not win.grip then
		return
	end
	local active = activeResizeDrag ~= nil and activeResizeDrag.win == win
	local color = Palette.Line
	if active then
		color = Palette.Ice
	elseif win.handleHovered then
		color = Palette.Highlight
	end
	tweenColor(win.grip, "BackgroundColor3", color)
end

local function createWindow(config)
	local saved = savedWindow(config.id)
	local collapsed = config.defaultCollapsed == true
	if saved and type(saved.collapsed) == "boolean" then
		collapsed = saved.collapsed
	end

	local heightLimit = Layout.defaultLimit
	local heightCustomized = false
	if config.kind == "list" and saved and type(saved.heightLimit) == "number" then
		heightLimit = math.max(MinListLimit, saved.heightLimit)
		heightCustomized = saved.heightCustomized == true
	end

	local frame = make("Frame", {
		Name = config.id,
		BackgroundColor3 = Palette.Base,
		BorderSizePixel = 0,
		Size = UDim2.new(0, config.width, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Visible = true,
		ZIndex = 10,
		Parent = root,
	})
	addCorner(frame, 6)
	addStroke(frame, Palette.Line, 1, 0)
	make("UIListLayout", {
		Parent = frame,
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		Padding = UDim.new(0, 0),
	})

	local header = make("TextButton", {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, HeaderHeight),
		BackgroundColor3 = Palette.Base,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 2,
		Parent = frame,
	})
	local stripe = make("Frame", {
		Name = "Stripe",
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = config.accentColor or Palette.Highlight,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = header,
	})
	make("Frame", {
		Name = "Divider",
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Palette.Line,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = header,
	})
	local headerContent = make("Frame", {
		Name = "HeaderContent",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -22, 1, 0),
		Position = UDim2.new(0, 12, 0, 0),
		Parent = header,
	})
	local logo = createLogoBadge(headerContent, 20)
	logo.AnchorPoint = Vector2.new(0, 0.5)
	logo.Position = UDim2.new(0, 0, 0.5, 0)
	local title = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 26, 0, 0),
		Size = UDim2.new(1, -50, 1, 0),
		Text = config.title,
		Font = config.titleFont or FontHeader,
		TextSize = config.titleSize or 14,
		TextColor3 = Palette.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = headerContent,
	})
	local chevron, chevronBars = createChevron(headerContent, not collapsed)

	local startPos = Layout.positions[config.id] or Vector2.new(SideMargin, TopMargin)
	if saved and type(saved.x) == "number" and type(saved.y) == "number" then
		startPos = Vector2.new(saved.x, saved.y)
	end

	local win = {
		id = config.id,
		kind = config.kind,
		title = config.title,
		defaultCollapsed = config.defaultCollapsed == true,
		accentColor = config.accentColor or Palette.Highlight,
		width = config.width,
		frame = frame,
		header = header,
		stripe = stripe,
		titleLabel = title,
		chevron = chevron,
		chevronBars = chevronBars,
		chevronTweens = {},
		headerHovered = false,
		pos = clampWindowPos(startPos, { width = config.width }),
		collapsed = collapsed,
		scroller = nil,
		listLayout = nil,
		body = nil,
		handle = nil,
		grip = nil,
		handleHovered = false,
		fixedBodyHeight = 0,
		contentHeight = 0,
		visibleHeight = 0,
		heightLimit = heightLimit,
		heightCustomized = heightCustomized,
		animatingCollapse = false,
		tweenToken = 0,
		bodyTween = nil,
		handleTween = nil,
		hiding = false,
		hideToken = 0,
		slideTween = nil,
		resetTween = nil,
		modules = {},
		actions = {},
	}
	if config.kind == "list" then
		win.heightLimit = math.clamp(heightLimit, MinListLimit, maxHeightLimit(win))
	end
	frame.Position = UDim2.fromOffset(win.pos.X, win.pos.Y)

	if config.kind == "panel" then
		if saved and type(saved.visible) == "boolean" then
			win.frame.Visible = saved.visible
		else
			win.frame.Visible = config.visibleByDefault == true
		end
	end

	if config.kind == "list" then
		local scroller = make("ScrollingFrame", {
			Name = "Content",
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundColor3 = config.surfaceColor or Palette.Row,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = Palette.Highlight,
			ScrollBarImageTransparency = 0,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ElasticBehavior = Enum.ElasticBehavior.Never,
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			Visible = not collapsed,
			Parent = frame,
		})
		local listLayout = make("UIListLayout", {
			Parent = scroller,
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, ModuleGap),
		})
		local handle = make("TextButton", {
			Name = "ResizeHandle",
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, collapsed and 0 or HandleHeight),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Visible = not collapsed,
			Parent = frame,
		})
		local grip = make("Frame", {
			Name = "Grip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(0, 34, 0, 2),
			BackgroundColor3 = Palette.Line,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = handle,
		})
		addCorner(grip, 1)
		win.scroller = scroller
		win.listLayout = listLayout
		win.body = scroller
		win.handle = handle
		win.grip = grip
		track(handle.MouseEnter:Connect(function()
			win.handleHovered = true
			refreshResizeHandle(win)
		end))
		track(handle.MouseLeave:Connect(function()
			win.handleHovered = false
			refreshResizeHandle(win)
		end))
		track(handle.InputBegan:Connect(function(input)
			beginResizeDrag(win, input)
		end))
	else
		local bodyHeight = config.bodyHeight or 0
		local body = make("Frame", {
			Name = "Content",
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, collapsed and 0 or bodyHeight),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = not collapsed,
			Parent = frame,
		})
		win.body = body
		win.fixedBodyHeight = bodyHeight
		win.visibleHeight = collapsed and 0 or bodyHeight
		win.contentHeight = bodyHeight
	end

	table.insert(WindowList, win)
	WindowMap[config.id] = win

	refreshHeader(win)
	track(header.MouseEnter:Connect(function()
		win.headerHovered = true
		refreshHeader(win)
	end))
	track(header.MouseLeave:Connect(function()
		win.headerHovered = false
		refreshHeader(win)
	end))
	track(header.InputBegan:Connect(function(input)
		beginWindowDrag(win, input)
	end))

	return win
end

refreshList = function(win)
	if win.kind ~= "list" or not win.scroller then
		return
	end
	local contentHeight = win.listLayout.AbsoluteContentSize.Y / Scale
	if contentHeight < 0 then
		contentHeight = 0
	end
	win.contentHeight = contentHeight
	win.scroller.CanvasSize = UDim2.new(0, 0, 0, math.ceil(contentHeight))
	if win.collapsed or win.animatingCollapse then
		return
	end
	local target = math.min(contentHeight, win.heightLimit)
	win.visibleHeight = target
	win.scroller.Size = UDim2.new(1, 0, 0, target)
end

local function applyChevronPose(win, expanded, instant)
	local pose = expanded and ChevronPoses.Down or ChevronPoses.Right
	for index, arm in ipairs(win.chevronBars) do
		local armPose = pose[index]
		if instant then
			arm.Position = armPose.Position
			arm.Rotation = armPose.Rotation
		else
			local tween = TweenService:Create(arm, ChevronTweenInfo, {
				Position = armPose.Position,
				Rotation = armPose.Rotation,
			})
			tween:Play()
			win.chevronTweens[index] = tween
		end
	end
end

setCollapsed = function(win, collapsed, persist, instant)
	if instant then
		win.tweenToken += 1
		win.collapsed = collapsed
		win.animatingCollapse = false
		applyChevronPose(win, not collapsed, true)
		refreshHeader(win)
		if win.kind == "list" then
			win.handle.Visible = not collapsed
			win.handle.Size = UDim2.new(1, 0, 0, collapsed and 0 or HandleHeight)
			if collapsed then
				win.scroller.Visible = false
				win.scroller.Size = UDim2.new(1, 0, 0, 0)
				win.visibleHeight = 0
			else
				win.scroller.Visible = true
				refreshList(win)
			end
		else
			win.body.Visible = not collapsed
			win.body.Size = UDim2.new(1, 0, 0, collapsed and 0 or win.fixedBodyHeight)
			win.visibleHeight = collapsed and 0 or win.fixedBodyHeight
		end
		if win.kind == "panel" and refreshPanelToggles then
			refreshPanelToggles()
		end
		if persist then
			saveState()
		end
		return
	end

	if win.collapsed == collapsed and not win.animatingCollapse then
		return
	end

	win.collapsed = collapsed
	win.tweenToken += 1
	local token = win.tweenToken
	win.animatingCollapse = true
	applyChevronPose(win, not collapsed, false)
	refreshHeader(win)
	if win.kind == "panel" and refreshPanelToggles then
		refreshPanelToggles()
	end

	if win.kind == "list" then
		local startBody = (win.scroller.Visible and win.scroller.Size.Y.Offset) or 0
		local startHandle = (win.handle.Visible and win.handle.Size.Y.Offset) or 0
		win.scroller.Visible = true
		win.handle.Visible = true
		win.scroller.Size = UDim2.new(1, 0, 0, startBody)
		win.handle.Size = UDim2.new(1, 0, 0, startHandle)

		if collapsed then
			win.bodyTween = TweenService:Create(win.scroller, CollapseTweenInfo, {
				Size = UDim2.new(1, 0, 0, 0),
			})
			win.handleTween = TweenService:Create(win.handle, CollapseTweenInfo, {
				Size = UDim2.new(1, 0, 0, 0),
			})
			win.visibleHeight = 0
		else
			local target = math.min(win.contentHeight, win.heightLimit)
			win.visibleHeight = target
			win.bodyTween = TweenService:Create(win.scroller, CollapseTweenInfo, {
				Size = UDim2.new(1, 0, 0, target),
			})
			win.handleTween = TweenService:Create(win.handle, CollapseTweenInfo, {
				Size = UDim2.new(1, 0, 0, HandleHeight),
			})
		end
		win.bodyTween:Play()
		win.handleTween:Play()

		task.delay(CollapseTime + 0.02, function()
			if Unloaded or win.tweenToken ~= token then
				return
			end
			win.animatingCollapse = false
			if win.collapsed then
				win.scroller.Visible = false
				win.handle.Visible = false
				win.visibleHeight = 0
			else
				local finalTarget = math.min(win.contentHeight, win.heightLimit)
				win.scroller.Visible = true
				win.handle.Visible = true
				win.handle.Size = UDim2.new(1, 0, 0, HandleHeight)
				win.scroller.Size = UDim2.new(1, 0, 0, finalTarget)
				win.visibleHeight = finalTarget
				refreshList(win)
			end
		end)
	else
		local startHeight = (win.body.Visible and win.body.Size.Y.Offset) or 0
		local target = collapsed and 0 or win.fixedBodyHeight
		win.body.Visible = true
		win.body.Size = UDim2.new(1, 0, 0, startHeight)
		win.visibleHeight = target
		win.bodyTween = TweenService:Create(win.body, CollapseTweenInfo, {
			Size = UDim2.new(1, 0, 0, target),
		})
		win.bodyTween:Play()
		task.delay(CollapseTime + 0.02, function()
			if Unloaded or win.tweenToken ~= token then
				return
			end
			win.animatingCollapse = false
			if win.collapsed and win.kind == "panel" then
				win.body.Visible = false
				win.visibleHeight = 0
			end
		end)
	end

	if persist then
		saveState()
	end
end

refreshRow = function(module)
	local background = Palette.Row
	local labelColor = Palette.Soft
	if module.active then
		background = Palette.Active
		labelColor = Palette.Ink
	elseif module.hovered then
		background = Palette.Header
		labelColor = Palette.Text
	end
	tweenColor(module.row, "BackgroundColor3", background)
	tweenColor(module.label, "TextColor3", labelColor)
	module.accent.Visible = module.active == true
end

refreshActionRow = function(action)
	local style = action.style or "normal"
	local background = Palette.Surface
	local labelColor = Palette.Text
	local accentVisible = false

	if style == "panic" then
		labelColor = Palette.Danger
		accentVisible = true
		if action.hovered or action.pressed then
			background = Palette.DangerDim
		end
	elseif style == "unload" then
		if action.hovered or action.pressed then
			background = Palette.DangerDim
			labelColor = Palette.Danger
			accentVisible = true
		else
			labelColor = Palette.Soft
		end
	elseif style == "clearCache" then
		accentVisible = true
		if action.hovered or action.pressed or action.confirming then
			background = Palette.Danger
			labelColor = Palette.Ink
		else
			background = Palette.DangerDim
			labelColor = Palette.Danger
		end
	else
		if action.active then
			background = Palette.Active
			labelColor = Palette.Ink
			accentVisible = true
		elseif action.pressed then
			background = Palette.Active
			labelColor = Palette.Ink
		elseif action.hovered then
			background = Palette.Header
		end
	end

	tweenColor(action.row, "BackgroundColor3", background)
	tweenColor(action.label, "TextColor3", labelColor)
	action.accent.Visible = accentVisible
	if style == "panic" or style == "unload" or style == "clearCache" then
		action.accent.BackgroundColor3 = Palette.Danger
	elseif action.panel then
		action.accent.BackgroundColor3 = action.active and Palette.Ink or Palette.Soft
	end
end

local function createListRow(win, layoutOrder, labelText, name, accentColor, accentVisible, labelColor, background, height, textSize)
	local row = make("TextButton", {
		Name = name,
		LayoutOrder = layoutOrder,
		Size = UDim2.new(1, -4, 0, height or RowHeight),
		BackgroundColor3 = background or Palette.Row,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = win.scroller,
	})
	local accent = make("Frame", {
		Name = "Accent",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = accentColor or Palette.Soft,
		BorderSizePixel = 0,
		Visible = accentVisible == true,
		ZIndex = 2,
		Parent = row,
	})
	make("Frame", {
		Name = "Separator",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Palette.Line,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = row,
	})
	local label = make("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0, 0),
		Size = UDim2.new(1, -22, 1, 0),
		Text = labelText,
		Font = FontBody,
		TextSize = textSize or 13,
		TextColor3 = labelColor or Palette.Soft,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	return row, label, accent
end

local function createBrandBanner(win)
	local banner = make("Frame", {
		Name = "BrandBanner",
		LayoutOrder = 1,
		Size = UDim2.new(1, -8, 0, 54),
		BackgroundColor3 = Palette.Header,
		BorderSizePixel = 0,
		Parent = win.scroller,
	})
	addCorner(banner, 4)
	local logo = createLogoBadge(banner, 38)
	logo.AnchorPoint = Vector2.new(0, 0.5)
	logo.Position = UDim2.new(0, 8, 0.5, 0)
	make("TextLabel", {
		Name = "BrandName",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 52, 0, 8),
		Size = UDim2.new(1, -60, 0, 22),
		Text = BrandName,
		Font = FontBrand,
		TextSize = 18,
		TextColor3 = Palette.Ice,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = banner,
	})
	make("TextLabel", {
		Name = "BrandTagline",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 52, 0, 30),
		Size = UDim2.new(1, -60, 0, 14),
		Text = BrandTagline,
		Font = FontMono,
		TextSize = 9,
		TextColor3 = Palette.Soft,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = banner,
	})
	make("Frame", {
		Name = "BrandAccent",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -4),
		Size = UDim2.new(0, 0.55, 0, 2),
		BackgroundColor3 = Palette.Active,
		BorderSizePixel = 0,
		Parent = banner,
	})
	return banner
end

buildSettingsPanel = function(module)
	local win = module.window
	local panel = make("Frame", {
		Name = "Settings",
		LayoutOrder = module.row.LayoutOrder + 1,
		Size = UDim2.new(1, -4, 0, 0),
		BackgroundColor3 = Palette.Ink,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
		Parent = win.scroller,
	})
	make("UIListLayout", {
		Parent = panel,
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, PanelGap),
	})
	addSpacer(panel, PanelMargin, 0)
	local order = 1
	local controlsHeight = 0
	for _, setting in ipairs(module.settings) do
		controlsHeight += createSettingControl(panel, setting, order)
		order += 1
	end
	addSpacer(panel, PanelMargin, order)
	module.panel = panel
	module.panelHeight = PanelMargin * 2 + controlsHeight + ((#module.settings + 1) * PanelGap)
end

setModuleSettingsOpen = function(module, open, persist, immediate)
	if open and not module.panel then
		buildSettingsPanel(module)
	end
	module.settingsOpen = open
	if not module.panel then
		if persist then
			saveState()
		end
		return
	end
	module.panelToken = (module.panelToken or 0) + 1
	local token = module.panelToken
	local panel = module.panel
	local targetHeight = open and module.panelHeight or 0

	if immediate then
		panel.Visible = open
		panel.Size = UDim2.new(1, -4, 0, targetHeight)
	else
		local startHeight = (panel.Visible and panel.Size.Y.Offset) or 0
		if open then
			panel.Visible = true
		end
		panel.Size = UDim2.new(1, -4, 0, startHeight)
		module.panelTween = TweenService:Create(panel, PanelTweenInfo, {
			Size = UDim2.new(1, -4, 0, targetHeight),
		})
		module.panelTween:Play()
		if not open then
			task.delay(PanelTime + 0.02, function()
				if Unloaded or module.panelToken ~= token then
					return
				end
				if module.panel and not module.settingsOpen then
					module.panel.Visible = false
				end
			end)
		end
	end

	if persist then
		saveState()
	end
end

local function registerModule(win, categoryId, moduleName, index, layoutOrder)
	local moduleSettings = settingsFor(moduleName)
	local module = {
		key = windowKey(categoryId, moduleName),
		name = moduleName,
		categoryId = categoryId,
		window = win,
		settings = moduleSettings,
		settingById = {},
		active = false,
		settingsOpen = false,
		hovered = false,
		row = nil,
		label = nil,
		accent = nil,
		panel = nil,
		panelHeight = 0,
		panelToken = 0,
	}
	for _, setting in ipairs(moduleSettings) do
		module.settingById[setting.id] = setting
	end
	ModuleByName[moduleName] = module

	local row, label, accent = createListRow(
		win,
		layoutOrder or (index * 2),
		moduleName,
		"Module_" .. moduleName,
		Palette.Ink,
		false,
		Palette.Soft,
		Palette.Row,
		ModuleRowHeight,
		14
	)
	module.row = row
	module.label = label
	module.accent = accent

	track(row.MouseEnter:Connect(function()
		module.hovered = true
		refreshRow(module)
	end))
	track(row.MouseLeave:Connect(function()
		module.hovered = false
		refreshRow(module)
	end))
	track(row.MouseButton1Click:Connect(function()
		if module.actionOnly then
			playSfx("click")
			if type(module.onTrigger) == "function" then
				pcall(module.onTrigger)
			end
			return
		end
		if module.confirmToggle and not module.active then
			local now = os.clock()
			if not (module.confirmUntil and now <= module.confirmUntil) then
				module.confirmUntil = now + 3
				module.label.Text = "Confirm?"
				module.label.TextColor3 = Palette.Danger
				playSfx("click")
				if module.confirmMessage then
					RuntimeCleanups.notify(module.confirmMessage, "alert")
				end
				task.delay(3.05, function()
					if Unloaded or module.active then
						return
					end
					if module.confirmUntil and os.clock() >= module.confirmUntil - 0.05 then
						module.confirmUntil = nil
						module.label.Text = module.name
						refreshRow(module)
					end
				end)
				return
			end
			module.confirmUntil = nil
			module.label.Text = module.name
		end
		module.active = not module.active
		refreshRow(module)
		playSfx(module.active and "toggleOn" or "toggleOff")
		refreshActiveModulesHud(true)
		saveState()
	end))
	track(row.MouseButton2Click:Connect(function()
		if #module.settings > 0 then
			setModuleSettingsOpen(module, not module.settingsOpen, true, false)
		end
	end))

	table.insert(win.modules, module)
	table.insert(OrderedModules, module)
end

local function registerActionRow(win, layoutOrder, config)
	local style = config.style or "normal"
	local row, label, accent = createListRow(
		win,
		layoutOrder,
		config.label,
		"ScriptAction_" .. config.id,
		style == "normal" and Palette.Soft or Palette.Danger,
		style == "panic",
		style == "panic" and Palette.Danger or ((style == "unload" or style == "clearCache") and Palette.Danger or Palette.Text),
		Palette.Surface
	)
	local action = {
		id = config.id,
		style = style,
		panel = config.panel == true,
		active = false,
		row = row,
		label = label,
		accent = accent,
		hovered = false,
		pressed = false,
	}
	ActionRows[config.id] = action
	refreshActionRow(action)

	track(row.MouseEnter:Connect(function()
		action.hovered = true
		refreshActionRow(action)
	end))
	track(row.MouseLeave:Connect(function()
		action.hovered = false
		action.pressed = false
		refreshActionRow(action)
	end))
	track(row.MouseButton1Down:Connect(function()
		action.pressed = true
		refreshActionRow(action)
	end))
	track(row.MouseButton1Up:Connect(function()
		action.pressed = false
		refreshActionRow(action)
	end))
	track(row.MouseButton1Click:Connect(function()
		action.pressed = false
		refreshActionRow(action)
		playSfx("click")
		runScriptAction(action.id)
	end))

	table.insert(win.actions, action)
end

saveState = function()
	local snapshot = {
		version = ConfigVersion,
		windows = {},
		modules = {},
		options = {
			sfxEnabled = SfxSettings.enabled.value,
			sfxVolume = SfxSettings.volume.value,
			uiScale = UiScaleSettings.scale.value,
			musicEnabled = MusicSettings.enabled.value,
			masterVolume = MusicSettings.master.value,
			uiMusicVolume = MusicSettings.volume.value,
			musicBackgroundVolume = MusicSettings.background.value,
			activeModulesHudEnabled = ActiveModulesHudState.enabled,
			activeModulesHudX = ActiveModulesHudState.x and math.floor(ActiveModulesHudState.x + 0.5) or nil,
			activeModulesHudY = ActiveModulesHudState.y and math.floor(ActiveModulesHudState.y + 0.5) or nil,
			activeModulesHudScale = ActiveModulesHudState.scale or 1,
			modDetectorX = RuntimeCleanups.modDetectorPos and math.floor(RuntimeCleanups.modDetectorPos.x + 0.5) or nil,
			modDetectorY = RuntimeCleanups.modDetectorPos and math.floor(RuntimeCleanups.modDetectorPos.y + 0.5) or nil,
			sfxTriggers = {
				overlay = SfxTriggerSettings.overlay.value,
				lists = SfxTriggerSettings.lists.value,
				modules = SfxTriggerSettings.modules.value,
				controls = SfxTriggerSettings.controls.value,
				toast = SfxTriggerSettings.toast.value,
			},
		},
	}
	for _, win in ipairs(WindowList) do
		local data = {
			x = math.floor(win.pos.X + 0.5),
			y = math.floor(win.pos.Y + 0.5),
			collapsed = win.collapsed,
			visible = win.frame.Visible == true and win.hiding ~= true,
		}
		if win.kind == "list" then
			data.heightLimit = math.floor(win.heightLimit + 0.5)
			data.heightCustomized = win.heightCustomized
		end
		snapshot.windows[win.id] = data
	end
	for _, module in ipairs(OrderedModules) do
		local values = {}
		for _, setting in ipairs(module.settings) do
			values[setting.id] = setting.value
		end
		snapshot.modules[module.key] = {
			active = module.active,
			settingsOpen = module.settingsOpen,
			values = values,
		}
	end
	if typeof(writefile) == "function" then
		local ok, encoded = pcall(HttpService.JSONEncode, HttpService, snapshot)
		if ok and type(encoded) == "string" then
			pcall(writefile, ConfigFile, encoded)
		end
	end
end

beginWindowDrag = function(win, input)
	if not overlayVisible then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if activeWindowDrag or activeSliderDrag or activeResizeDrag then
		return
	end
	if win.resetTween or win.slideTween then
		cancelWindowMotion(win)
		win.frame.Position = UDim2.fromOffset(win.pos.X, win.pos.Y)
	end
	activeWindowDrag = {
		win = win,
		startMouse = Vector2.new(input.Position.X, input.Position.Y),
		startPos = win.pos,
		moved = false,
		pendingPos = win.pos,
	}
	bringToFront(win)
end

beginResizeDrag = function(win, input)
	if not overlayVisible then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if win.kind ~= "list" or win.collapsed or win.animatingCollapse then
		return
	end
	if activeWindowDrag or activeSliderDrag or activeResizeDrag then
		return
	end
	activeResizeDrag = {
		win = win,
		startMouseY = input.Position.Y,
		startLimit = win.heightLimit,
	}
	bringToFront(win)
	refreshResizeHandle(win)
end

runScriptAction = function(actionId)
	if actionId == "settings" then
		toggleSettingsWindow()
	elseif actionId == "music" then
		toggleMusicWindow()
	elseif actionId == "activeModules" then
		toggleActiveModulesHud()
	elseif actionId == "resetLayout" then
		resetLayout()
	elseif actionId == "resetModules" then
		resetModules()
	elseif actionId == "panic" then
		showToast("Panic Mode is not wired yet.")
	elseif actionId == "rejoin" then
		showToast("Rejoin is not wired yet.")
	elseif actionId == "hide" then
		setOverlayVisible(false)
	elseif actionId == "unload" then
		cleanup()
		screenGui:Destroy()
	elseif actionId == "clearCache" then
		local action = ActionRows.clearCache
		if not action or not CacheSystem.canClear then
			return
		end
		local now = os.clock()
		if not (action.confirmUntil and now <= action.confirmUntil) then
			action.confirmUntil = now + 3
			action.confirming = true
			action.label.Text = "Confirm Clear Cache?"
			refreshActionRow(action)
			task.delay(3.05, function()
				if Unloaded then
					return
				end
				if action.confirmUntil and os.clock() >= action.confirmUntil - 0.05 then
					action.confirmUntil = nil
					action.confirming = false
					action.label.Text = "Clear Cache"
					refreshActionRow(action)
				end
			end)
			return
		end
		action.confirmUntil = nil
		action.confirming = false
		action.label.Text = "Clear Cache"
		refreshActionRow(action)
		local count, bytes = CacheSystem.clearCache()
		if count then
			if listeningSetting then
				local setting = listeningSetting
				listeningSetting = nil
				refreshSetting(setting)
			end
			for _, module in ipairs(OrderedModules) do
				for _, setting in ipairs(module.settings) do
					if setting.kind == "keybind" then
						setting.value = "None"
						refreshSetting(setting)
					end
				end
			end
			refreshActiveModulesHud(true)
			saveState()
			local kb = bytes / 1024
			showToast(string.format("Cache cleared: %d files (%.1f KB) | Keybinds reset", count, kb))
		else
			showToast("Cache could not be cleared.")
		end
	end
end

-- List windows: BANANA script list and the seven category lists.
for _, config in ipairs(ListConfigs) do
	local win = createWindow({
		id = config.id,
		title = config.title,
		titleSize = config.titleSize,
		titleFont = config.titleFont,
		accentColor = config.accentColor,
		surfaceColor = config.surfaceColor,
		width = Layout.listWidth,
		kind = "list",
		defaultCollapsed = config.defaultCollapsed,
	})
	listWindows[config.id] = win
	addSpacer(win.scroller, 2, 0)

	if config.kind == "script" then
		createBrandBanner(win)
		registerModule(win, "banana", "Mod Detector", 1, 2)
		local order = 4
		for _, action in ipairs(ScriptActions) do
			if action.id == "clearCache" and not CacheSystem.canClear then
				order += 0
			else
			if action.gapBefore then
				local separator = make("Frame", {
					Name = "ActionSeparator",
					LayoutOrder = order,
					Size = UDim2.new(1, -16, 0, 5),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Parent = win.scroller,
				})
				make("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 0, 0.5, 0),
					Size = UDim2.new(1, 0, 0, 1),
					BackgroundColor3 = Palette.Line,
					BorderSizePixel = 0,
					Parent = separator,
				})
				order += 1
			end
				registerActionRow(win, order, action)
				order += 1
			end
		end
	else
		local moduleCount = #config.category.modules
		for index, moduleName in ipairs(config.category.modules) do
			registerModule(win, config.id, moduleName, index)
		end
		if moduleCount == 0 then
			local emptyState = make("Frame", {
				Name = "EmptyState",
				LayoutOrder = 2,
				Size = UDim2.new(1, -8, 0, 34),
				BackgroundColor3 = Palette.Row,
				BorderSizePixel = 0,
				Parent = win.scroller,
			})
			addCorner(emptyState, 4)
			make("TextLabel", {
				Name = "Label",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -12, 1, 0),
				Position = UDim2.new(0, 6, 0, 0),
				Text = "No modules yet",
				Font = FontBody,
				TextSize = 11,
				TextColor3 = Palette.Soft,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				Parent = emptyState,
			})
		end
	end

	addSpacer(win.scroller, 2, 1000000)
	refreshResizeHandle(win)

	local listWin = win
	track(win.listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		refreshList(listWin)
	end))
	task.defer(function()
		if not Unloaded then
			refreshList(listWin)
		end
	end)
end

-- Standalone Settings window (opened from the BANANA list).
local settingsWin = createWindow({
	id = "settings",
	title = "SETTINGS",
	titleSize = 14,
	width = SettingsWindowWidth,
	kind = "panel",
	bodyHeight = SettingsBodyHeight,
	defaultCollapsed = false,
	visibleByDefault = false,
})
make("UIListLayout", {
	Parent = settingsWin.body,
	FillDirection = Enum.FillDirection.Vertical,
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 6),
})
addSpacer(settingsWin.body, 6, 0)

local function addInfoRow(parent, order, labelText, valueText)
	local row = make("Frame", {
		Name = "Info_" .. labelText,
		LayoutOrder = order,
		Size = UDim2.new(1, -20, 0, SettingsInfoHeight),
		BackgroundColor3 = Palette.Surface,
		BorderSizePixel = 0,
		Parent = parent,
	})
	addCorner(row, 4)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(0.5, -10, 1, 0),
		Text = labelText,
		Font = FontBody,
		TextSize = 12,
		TextColor3 = Palette.Soft,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = row,
	})
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(0.5, -10, 1, 0),
		Text = valueText,
		Font = FontMono,
		TextSize = 11,
		TextColor3 = Palette.Ice,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	return row
end

addInfoRow(settingsWin.body, 1, "Theme", "Banana (locked)")
addInfoRow(settingsWin.body, 2, "Overlay keybind", ".")
addInfoRow(settingsWin.body, 3, "Modules", "UI placeholders")
createSettingControl(settingsWin.body, SfxSettings.enabled, 4)
createSettingControl(settingsWin.body, SfxSettings.volume, 5)
createSettingControl(settingsWin.body, UiScaleSettings.scale, 6)
createSettingControl(settingsWin.body, MusicSettings.enabled, 7)
createSettingControl(settingsWin.body, MusicSettings.master, 8)
createSettingControl(settingsWin.body, MusicSettings.volume, 9)
createSettingControl(settingsWin.body, MusicSettings.background, 10)
for index, category in ipairs(SfxTriggerOrder) do
	createSettingControl(settingsWin.body, SfxTriggerSettings[category], 10 + index)
end

local closeSettingsButton = make("TextButton", {
	Name = "CloseSettings",
	LayoutOrder = 17,
	Size = UDim2.new(1, -20, 0, SettingsCloseHeight),
	BackgroundColor3 = Palette.Row,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "Close Window",
	Font = FontBody,
	TextSize = 12,
	TextColor3 = Palette.Text,
	Parent = settingsWin.body,
})
addCorner(closeSettingsButton, 4)
local closeHovered = false
local function restCloseSettings()
	tweenColor(closeSettingsButton, "BackgroundColor3", closeHovered and Palette.Header or Palette.Row)
	tweenColor(closeSettingsButton, "TextColor3", Palette.Text)
end
track(closeSettingsButton.MouseEnter:Connect(function()
	closeHovered = true
	restCloseSettings()
end))
track(closeSettingsButton.MouseLeave:Connect(function()
	closeHovered = false
	restCloseSettings()
end))
track(closeSettingsButton.MouseButton1Down:Connect(function()
	tweenColor(closeSettingsButton, "BackgroundColor3", Palette.Active)
	tweenColor(closeSettingsButton, "TextColor3", Palette.Ink)
end))
track(closeSettingsButton.MouseButton1Up:Connect(restCloseSettings))
track(closeSettingsButton.MouseButton1Click:Connect(function()
	hidePanel(settingsWin, true)
end))
addSpacer(settingsWin.body, 6, 16)

-- Banana Music Player window: own UI on top of the shared WASOR/xzyp engine.
local musicWin = createWindow({
	id = "music",
	title = "MUSIC",
	titleSize = 14,
	width = MusicWindowWidth,
	kind = "panel",
	bodyHeight = MusicWindowBodyHeight,
	defaultCollapsed = false,
	visibleByDefault = false,
})

refreshPanelToggles = function()
	local settingsAction = ActionRows.settings
	if settingsAction then
		local active = isPanelOpen(settingsWin)
		if settingsAction.active ~= active then
			settingsAction.active = active
			refreshActionRow(settingsAction)
		end
	end
	local musicAction = ActionRows.music
	if musicAction then
		local active = isPanelOpen(musicWin)
		if musicAction.active ~= active then
			musicAction.active = active
			refreshActionRow(musicAction)
		end
	end
	local activeModulesAction = ActionRows.activeModules
	if activeModulesAction then
		local active = ActiveModulesHudState.enabled == true
		if activeModulesAction.active ~= active then
			activeModulesAction.active = active
			refreshActionRow(activeModulesAction)
		end
	end
end

make("UIListLayout", {
	Parent = musicWin.body,
	FillDirection = Enum.FillDirection.Vertical,
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 6),
})
addSpacer(musicWin.body, 6, 0)

local musicUi = {}

local function musicFormatTime(seconds)
	local n = math.max(0, math.floor(seconds or 0))
	return string.format("%d:%02d", math.floor(n / 60), n % 60)
end

local function createMusicNowCard()
	local card = make("Frame", {
		Name = "NowPlaying",
		LayoutOrder = 1,
		Size = UDim2.new(1, -16, 0, 46),
		BackgroundColor3 = Palette.Surface,
		BorderSizePixel = 0,
		Parent = musicWin.body,
	})
	addCorner(card, 4)
	musicUi.statusTag = make("TextLabel", {
		Name = "StatusTag",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 4),
		Size = UDim2.new(0, 44, 0, 14),
		Text = "IDLE",
		Font = FontMono,
		TextSize = 9,
		TextColor3 = Palette.Soft,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	})
	musicUi.nowTitle = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 4),
		Size = UDim2.new(1, -60, 0, 18),
		Text = "No track loaded",
		Font = FontHeader,
		TextSize = 12,
		TextColor3 = Palette.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	musicUi.nowSub = make("TextLabel", {
		Name = "Subtitle",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 23),
		Size = UDim2.new(1, -16, 0, 16),
		Text = "Pick a track or search below",
		Font = FontMono,
		TextSize = 9,
		TextColor3 = Palette.Soft,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	make("Frame", {
		Name = "Accent",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = Palette.Active,
		BorderSizePixel = 0,
		Parent = card,
	})
	return card
end

local function createMusicSeekRow()
	local row = make("Frame", {
		Name = "Seek",
		LayoutOrder = 2,
		Size = UDim2.new(1, -16, 0, 32),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = musicWin.body,
	})
	local bar = make("Frame", {
		Name = "Bar",
		Position = UDim2.new(0, 0, 0, 8),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = Palette.Line,
		BorderSizePixel = 0,
		Parent = row,
	})
	addCorner(bar, 2)
	musicUi.seekBar = bar
	musicUi.seekFill = make("Frame", {
		Name = "Fill",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = Palette.Active,
		BorderSizePixel = 0,
		Parent = bar,
	})
	addCorner(musicUi.seekFill, 2)
	musicUi.seekKnob = make("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(0, 8, 0, 8),
		BackgroundColor3 = Palette.Ice,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = bar,
	})
	addCorner(musicUi.seekKnob, 4)
	musicUi.seekTime = make("TextLabel", {
		Name = "Time",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 16),
		Size = UDim2.new(1, 0, 0, 14),
		Text = "0:00 / 0:00",
		Font = FontMono,
		TextSize = 9,
		TextColor3 = Palette.Soft,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	local hit = make("TextButton", {
		Name = "SeekHit",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 3,
		Parent = row,
	})
	musicUi.seekHit = hit
	return row
end

local function createMusicControlsRow()
	local row = make("Frame", {
		Name = "Controls",
		LayoutOrder = 3,
		Size = UDim2.new(1, -16, 0, 34),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = musicWin.body,
	})
	make("UIListLayout", {
		Parent = row,
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 4),
	})
	local function addButton(name, text, order, onClick)
		local button = make("TextButton", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.new(1 / 6, -4, 1, 0),
			BackgroundColor3 = Palette.Row,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = text,
			Font = FontBody,
			TextSize = 9,
			TextColor3 = Palette.Text,
			Parent = row,
		})
		addCorner(button, 4)
		track(button.MouseButton1Click:Connect(function()
			local engine = musicEngine or currentMusicEngine()
			if not engine then
				return
			end
			playSfx("click")
			pcall(onClick, engine)
			musicPollElapsed = 1
		end))
		return button
	end
	musicUi.prevButton = addButton("Prev", "<", 1, function(engine)
		engine.Prev()
	end)
	musicUi.playButton = addButton("Play", "PLAY", 2, function(engine)
		engine.Transport.Toggle()
	end)
	musicUi.nextButton = addButton("Next", ">", 3, function(engine)
		engine.Next()
	end)
	musicUi.stopButton = addButton("Stop", "STOP", 4, function(engine)
		engine.Transport.Stop()
	end)
	musicUi.shuffleButton = addButton("Shuffle", "SHF", 5, function(engine)
		engine.ToggleShuffle()
	end)
	musicUi.loopButton = addButton("Repeat", "REP", 6, function(engine)
		engine.ToggleLoopOne()
	end)
	return row
end

createMusicNowCard()
createMusicSeekRow()
createMusicControlsRow()
createSettingControl(musicWin.body, MusicPlayerMaster, 4)
createSettingControl(musicWin.body, MusicPlayerVolume, 5)
createSettingControl(musicWin.body, MusicBackgroundVolume, 6)

local tabsRow = make("Frame", {
	Name = "Tabs",
	LayoutOrder = 8,
	Size = UDim2.new(1, -16, 0, 24),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = musicWin.body,
})
make("UIListLayout", {
	Parent = tabsRow,
	FillDirection = Enum.FillDirection.Horizontal,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 4),
})
musicUi.tabButtons = {}
for order, def in ipairs({ { id = "all", label = "ALL" }, { id = "fav", label = "FAV" }, { id = "queue", label = "QUEUE" } }) do
	local tabButton = make("TextButton", {
		Name = "Tab_" .. def.id,
		LayoutOrder = order,
		Size = UDim2.new(1 / 3, -4, 1, 0),
		BackgroundColor3 = Palette.Row,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = def.label,
		Font = FontBody,
		TextSize = 9,
		TextColor3 = Palette.Text,
		Parent = tabsRow,
	})
	addCorner(tabButton, 4)
	track(tabButton.MouseButton1Click:Connect(function()
		musicTab = def.id
		musicListSignature = nil
		playSfx("click")
		refreshMusicWindow(true)
	end))
	musicUi.tabButtons[def.id] = tabButton
end

local importRow = make("Frame", {
	Name = "SearchRow",
	LayoutOrder = 9,
	Size = UDim2.new(1, -16, 0, 26),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = musicWin.body,
})
local searchInput = make("TextBox", {
	Name = "SearchInput",
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, -62, 1, 0),
	BackgroundColor3 = Palette.Row,
	BorderSizePixel = 0,
	ClearTextOnFocus = false,
	PlaceholderText = "Song, YouTube or Spotify link",
	PlaceholderColor3 = Palette.Soft,
	Text = "",
	Font = FontBody,
	TextSize = 10,
	TextColor3 = Palette.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = importRow,
})
addCorner(searchInput, 4)
musicUi.searchInput = searchInput
local searchButton = make("TextButton", {
	Name = "SearchButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.new(0, 58, 1, 0),
	BackgroundColor3 = Palette.Header,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "SEARCH",
	Font = FontBody,
	TextSize = 9,
	TextColor3 = Palette.Text,
	Parent = importRow,
})
addCorner(searchButton, 4)
musicUi.searchButton = searchButton

musicUi.statusLabel = make("TextLabel", {
	Name = "Status",
	LayoutOrder = 10,
	Size = UDim2.new(1, -16, 0, 14),
	BackgroundTransparency = 1,
	Text = "",
	Font = FontMono,
	TextSize = 9,
	TextColor3 = Palette.Soft,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Parent = musicWin.body,
})

local musicList = make("ScrollingFrame", {
	Name = "TrackList",
	LayoutOrder = 11,
	Size = UDim2.new(1, -16, 0, 136),
	BackgroundColor3 = Palette.Ink,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = Palette.Highlight,
	ScrollBarImageTransparency = 0,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ElasticBehavior = Enum.ElasticBehavior.Never,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	Parent = musicWin.body,
})
addCorner(musicList, 4)
make("UIListLayout", {
	Parent = musicList,
	FillDirection = Enum.FillDirection.Vertical,
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 2),
})
musicUi.list = musicList

local function clearMusicList()
	for _, child in ipairs(musicList:GetChildren()) do
		if child.ClassName ~= "UIListLayout" then
			child:Destroy()
		end
	end
end

local function addMusicEmptyLabel(text)
	make("TextLabel", {
		Name = "EmptyLabel",
		LayoutOrder = 1,
		Size = UDim2.new(1, -8, 0, 40),
		BackgroundTransparency = 1,
		Text = text,
		Font = FontBody,
		TextSize = 10,
		TextColor3 = Palette.Soft,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = musicList,
	})
end

local function rebuildMusicList()
	clearMusicList()
	local engine = musicEngine or currentMusicEngine()
	if not engine then
		addMusicEmptyLabel("Music engine unavailable")
		return
	end

	if #musicSearchResults > 0 then
		for index, item in ipairs(musicSearchResults) do
			local row = make("TextButton", {
				Name = "MusicResult_" .. index,
				LayoutOrder = index,
				Size = UDim2.new(1, -4, 0, 30),
				BackgroundColor3 = Palette.Row,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "  GET  " .. tostring(item.title or "Unknown") .. "  -  " .. tostring(item.creator or ""),
				Font = FontBody,
				TextSize = 10,
				TextColor3 = Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = musicList,
			})
			addCorner(row, 3)
			track(row.MouseButton1Click:Connect(function()
				playSfx("click")
				pcall(function()
					engine.ClearSearchResults()
				end)
				pcall(function()
					engine.DownloadResult(item)
				end)
				musicSearchResults = {}
				musicListSignature = nil
				musicPollElapsed = 1
				refreshMusicWindow(true)
			end))
		end
		return
	end

	local shown = 0
	for _, song in ipairs(musicSongsCache) do
		local included = musicTab == "all"
			or (musicTab == "fav" and song.favorite)
			or (musicTab == "queue" and not song.excluded)
		if included then
			shown += 1
			local canDelete = CacheSystem.canClear and type(engine.DeleteSong) == "function"
			local row = make("Frame", {
				Name = "MusicTrack_" .. shown,
				LayoutOrder = shown,
				Size = UDim2.new(1, -4, 0, 30),
				BackgroundColor3 = Palette.Row,
				BorderSizePixel = 0,
				Parent = musicList,
			})
			addCorner(row, 3)
			local playButton = make("TextButton", {
				Name = "Play",
				Size = UDim2.new(1, canDelete and -70 or -48, 1, 0),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "  " .. tostring(song.name or "Unknown"),
				Font = FontBody,
				TextSize = 10,
				TextColor3 = Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
			track(playButton.MouseButton1Click:Connect(function()
				playSfx("click")
				pcall(function()
					engine.PlayPath(song.path)
				end)
				musicPollElapsed = 1
			end))
			local favButton = make("TextButton", {
				Name = "Favorite",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, canDelete and -66 or -42, 0.5, 0),
				Size = UDim2.new(0, 18, 0, 18),
				BackgroundColor3 = Palette.Header,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = song.favorite and "★" or "☆",
				Font = FontBody,
				TextSize = 11,
				TextColor3 = song.favorite and Palette.Active or Palette.Soft,
				Parent = row,
			})
			addCorner(favButton, 3)
			track(favButton.MouseButton1Click:Connect(function()
				playSfx("click")
				pcall(function()
					engine.ToggleFavorite(song.path)
				end)
				musicListSignature = nil
				musicPollElapsed = 1
			end))
			local queueButton = make("TextButton", {
				Name = "QueueToggle",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, canDelete and -46 or -22, 0.5, 0),
				Size = UDim2.new(0, 18, 0, 18),
				BackgroundColor3 = Palette.Header,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = song.excluded and "+" or "-",
				Font = FontBody,
				TextSize = 11,
				TextColor3 = song.excluded and Palette.Soft or Palette.Ice,
				Parent = row,
			})
			addCorner(queueButton, 3)
			track(queueButton.MouseButton1Click:Connect(function()
				playSfx("click")
				pcall(function()
					engine.ToggleExcluded(song.path)
				end)
				musicListSignature = nil
				musicPollElapsed = 1
			end))
			if canDelete then
				local pending, busy = false, false
				local deleteButton = make("TextButton", {
					Name = "DeleteTrack",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -26, 0.5, 0),
					Size = UDim2.new(0, 18, 0, 18),
					BackgroundColor3 = Palette.Header,
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Text = "×",
					Font = FontBody,
					TextSize = 11,
					TextColor3 = Palette.Soft,
					Parent = row,
				})
				addCorner(deleteButton, 3)
				local confirm = make("TextButton", {
					Name = "DeleteConfirm",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -6, 0.5, 0),
					Size = UDim2.new(0, 90, 0, 22),
					BackgroundColor3 = Palette.DangerDim,
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Text = "Delete file?",
					Font = FontHeader,
					TextSize = 10,
					TextColor3 = Palette.Danger,
					Visible = false,
					ZIndex = 3,
					Parent = row,
				})
				addCorner(confirm, 3)
				local function resetDelete()
					pending = false
					confirm.Text = "Delete file?"
					confirm.Visible = false
					deleteButton.Visible = true
				end
				track(deleteButton.MouseEnter:Connect(function()
					tweenColor(deleteButton, "TextColor3", Palette.Danger)
				end))
				track(deleteButton.MouseLeave:Connect(function()
					tweenColor(deleteButton, "TextColor3", Palette.Soft)
				end))
				track(deleteButton.MouseButton1Click:Connect(function()
					playSfx("click")
					if busy then
						return
					end
					if pending then
						resetDelete()
						return
					end
					pending = true
					confirm.Text = "Delete file?"
					confirm.Visible = true
					deleteButton.Visible = false
					task.delay(4, function()
						if pending and not busy and row.Parent ~= nil then
							resetDelete()
						end
					end)
				end))
				track(confirm.MouseButton1Click:Connect(function()
					playSfx("click")
					if not pending or busy then
						return
					end
					pending = false
					busy = true
					local ok, result = pcall(engine.DeleteSong, song.path)
					if not ok or result ~= true then
						confirm.Text = "Delete failed"
						task.delay(1.5, function()
							busy = false
							if row.Parent ~= nil then
								resetDelete()
							end
						end)
						return
					end
					busy = false
					musicListSignature = nil
					musicPollElapsed = 1
					refreshMusicWindow(true)
				end))
			end
		end
	end
	if shown == 0 then
		if musicTab == "fav" then
			addMusicEmptyLabel("No favorites yet")
		elseif musicTab == "queue" then
			addMusicEmptyLabel("Queue is empty")
		else
			addMusicEmptyLabel("No tracks in the shared cache")
		end
	end
end

local function styleMusicButton(button, active)
	if active then
		tweenColor(button, "BackgroundColor3", Palette.Active)
		tweenColor(button, "TextColor3", Palette.Ink)
	else
		tweenColor(button, "BackgroundColor3", Palette.Row)
		tweenColor(button, "TextColor3", Palette.Text)
	end
end

local function musicListSignatureFor()
	local parts = { musicTab }
	if #musicSearchResults > 0 then
		table.insert(parts, "results")
		for _, item in ipairs(musicSearchResults) do
			table.insert(parts, tostring(item.id or item.title or ""))
		end
	else
		for _, song in ipairs(musicSongsCache) do
			local included = musicTab == "all"
				or (musicTab == "fav" and song.favorite)
				or (musicTab == "queue" and not song.excluded)
			if included then
				table.insert(parts, tostring(song.path) .. "|" .. tostring(song.favorite) .. "|" .. tostring(song.excluded))
			end
		end
	end
	return table.concat(parts, ";")
end

refreshMusicWindow = function(force)
	local engine = musicEngine or currentMusicEngine()
	if not engine then
		musicUi.nowTitle.Text = "Music Player"
		musicUi.nowSub.Text = musicEngineError or "Open Music Player to load the shared engine"
		musicUi.statusTag.Text = "OFF"
		musicUi.statusLabel.Text = musicEngineError or "Shared WASOR cache: xzyp/"
		musicUi.statusLabel.TextColor3 = Palette.Soft
		musicUi.playButton.Text = "PLAY"
		styleMusicButton(musicUi.playButton, false)
		styleMusicButton(musicUi.shuffleButton, false)
		styleMusicButton(musicUi.loopButton, false)
		musicUi.seekFill.Size = UDim2.new(0, 0, 1, 0)
		musicUi.seekKnob.Position = UDim2.new(0, 0, 0.5, 0)
		if force or musicListSignature ~= "unavailable" then
			musicListSignature = "unavailable"
			clearMusicList()
			addMusicEmptyLabel("Music engine unavailable")
		end
		return
	end

	local stateOk, state = pcall(engine.GetState)
	if not stateOk or type(state) ~= "table" then
		return
	end

	local title = tostring(state.title or "")
	if title == "" then
		musicUi.nowTitle.Text = "No track loaded"
		musicUi.nowSub.Text = "Pick a track or search below"
	else
		musicUi.nowTitle.Text = title
		local sub = tostring(state.creator or "Unknown Creator") .. "  |  " .. tostring(state.source or "LOCAL")
		if type(state.lyricLabel) == "string" and state.lyricLabel ~= "" then
			sub = sub .. "  |  " .. state.lyricLabel
		end
		musicUi.nowSub.Text = sub
	end

	local statusText = tostring(state.status or "Idle")
	if state.downloading then
		musicUi.statusTag.Text = "DL"
	elseif state.searching then
		musicUi.statusTag.Text = "SRC"
	else
		musicUi.statusTag.Text = string.upper(statusText)
	end

	local duration = tonumber(state.timeLength) or 0
	local position = math.clamp(tonumber(state.timePosition) or 0, 0, math.max(duration, 0))
	local ratio = duration > 0 and math.clamp(position / duration, 0, 1) or 0
	if not activeMusicSeek then
		musicUi.seekFill.Size = UDim2.new(ratio, 0, 1, 0)
		musicUi.seekKnob.Position = UDim2.new(ratio, 0, 0.5, 0)
	end
	musicUi.seekTime.Text = musicFormatTime(position) .. " / " .. musicFormatTime(duration)

	local playing = statusText == "Playing"
	musicUi.playButton.Text = playing and "PAUSE" or "PLAY"
	styleMusicButton(musicUi.playButton, playing)
	styleMusicButton(musicUi.shuffleButton, state.shuffle == true)
	styleMusicButton(musicUi.loopButton, state.loopOne == true)

	local message = tostring(state.statusText or "")
	if message == "" then
		message = statusText .. "  |  " .. tostring(#musicSongsCache) .. " tracks"
	end
	musicUi.statusLabel.Text = message
	if state.statusKind == "err" then
		musicUi.statusLabel.TextColor3 = Palette.Danger
	elseif state.statusKind == "ok" or state.statusKind == "warn" then
		musicUi.statusLabel.TextColor3 = Palette.Highlight
	else
		musicUi.statusLabel.TextColor3 = Palette.Soft
	end

	for tabId, tabButton in pairs(musicUi.tabButtons) do
		styleMusicButton(tabButton, tabId == musicTab)
	end

	local songsOk, songs = pcall(engine.GetSongs)
	if songsOk and type(songs) == "table" then
		musicSongsCache = songs
	end
	local resultsOk, results = pcall(engine.GetSearchResults)
	if resultsOk and type(results) == "table" then
		musicSearchResults = results
	end
	local signature = musicListSignatureFor()
	if force or signature ~= musicListSignature then
		musicListSignature = signature
		rebuildMusicList()
	end
end

local function updateMusicSeek(input)
	if not activeMusicSeek then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	local engine = musicEngine or currentMusicEngine()
	if not engine then
		return
	end
	local bar = musicUi.seekBar
	local ratio = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
	pcall(function()
		engine.Transport.Seek(ratio)
	end)
	musicUi.seekFill.Size = UDim2.new(ratio, 0, 1, 0)
	musicUi.seekKnob.Position = UDim2.new(ratio, 0, 0.5, 0)
end

track(musicUi.seekHit.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	activeMusicSeek = true
	updateMusicSeek(input)
end))

local function submitMusicSearch()
	local engine = musicEngine or currentMusicEngine()
	if not engine then
		pcall(function()
			showToast(musicEngineError or "Music unavailable.")
		end)
		return
	end
	local query = tostring(musicUi.searchInput.Text or "")
	query = query:gsub("^%s+", ""):gsub("%s+$", "")
	if #query < 2 then
		return
	end
	playSfx("click")
	musicSearchResults = {}
	musicListSignature = nil
	musicUi.searchInput.Text = ""
	pcall(function()
		engine.Search(query)
	end)
	musicPollElapsed = 1
end

track(searchButton.MouseButton1Click:Connect(submitMusicSearch))
track(searchButton.MouseEnter:Connect(function()
	tweenColor(searchButton, "BackgroundColor3", Palette.Highlight)
	tweenColor(searchButton, "TextColor3", Palette.Ink)
end))
track(searchButton.MouseLeave:Connect(function()
	tweenColor(searchButton, "BackgroundColor3", Palette.Header)
	tweenColor(searchButton, "TextColor3", Palette.Text)
end))
track(searchInput.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		submitMusicSearch()
	end
end))

toggleMusicWindow = function()
	if isPanelOpen(musicWin) then
		hidePanel(musicWin, true)
		return
	end
	local engine = musicEngine or currentMusicEngine()
	if not engine then
		engine = ensureMusicEngine()
	end
	if engine then
		pcall(function()
			engine.HideGui()
		end)
		if musicGain <= 0 then
			musicGain = getMusicContextGain()
		end
		applyMusicVolume()
	end
	openPanel(musicWin, true)
	musicPollElapsed = 1
	refreshSetting(MusicPlayerMaster)
	refreshSetting(MusicPlayerVolume)
	refreshSetting(MusicBackgroundVolume)
	refreshMusicWindow(true)
end

local function musicTick(dt)
	if Unloaded then
		return
	end
	local stepDt = type(dt) == "number" and dt > 0 and dt or 0.016
	local engine = musicEngine or currentMusicEngine()
	local state = nil
	if engine then
		musicEngine = engine
		local targetGain = 0
		if MusicSettings.enabled.value then
			targetGain = getMusicContextGain()
		end
		local alpha = 1 - math.exp(-stepDt / 0.12)
		musicGain += (targetGain - musicGain) * alpha
		if math.abs(targetGain - musicGain) < 0.002 then
			musicGain = targetGain
		end
		local stateOk, fetched = pcall(engine.GetState)
		if stateOk and type(fetched) == "table" then
			state = fetched
			if engine.Sound then
				pcall(function()
					engine.Sound.Volume = fetched.volume * musicGain
				end)
			end
			if not activeSliderDrag and not activeMusicSeek then
				local enginePercent = math.clamp(math.floor((tonumber(fetched.volume) or 1) * 100 + 0.5), 0, 100)
				if math.abs(enginePercent - MusicSettings.master.value) >= 2 and math.abs(enginePercent - MusicPlayerMaster.value) >= 2 then
					MusicSettings.master.value = enginePercent
					MusicPlayerMaster.value = enginePercent
					refreshSetting(MusicSettings.master)
					refreshSetting(MusicPlayerMaster)
				end
			end
		end
		pcall(function()
			engine.HideGui()
		end)
	end
	if musicWin and musicWin.frame.Visible and not musicWin.hiding then
		if state and not activeMusicSeek and not musicWin.collapsed then
			local duration = tonumber(state.timeLength) or 0
			local position = math.clamp(tonumber(state.timePosition) or 0, 0, math.max(duration, 0))
			local ratio = duration > 0 and math.clamp(position / duration, 0, 1) or 0
			musicUi.seekFill.Size = UDim2.new(ratio, 0, 1, 0)
			musicUi.seekKnob.Position = UDim2.new(ratio, 0, 0.5, 0)
			musicUi.seekTime.Text = musicFormatTime(position) .. " / " .. musicFormatTime(duration)
		end
		musicPollElapsed += stepDt
		if musicPollElapsed >= 0.12 then
			musicPollElapsed = 0
			refreshMusicWindow(false)
		end
	end
end

-- Active Modules HUD: small always-on HUD panel, independent from the overlay root.
do
	local function initActiveModulesHud()
	local HudWidth = 176
	local HudHeaderHeight = 24
	local HudRowHeight = 20
	local HudEmptyHeight = 26
	local HudMinFactor = 0.6
	local HudMaxFactor = 1.8
	local function hudFactor()
		local value = ActiveModulesHudState.scale
		if type(value) ~= "number" then
			return 1
		end
		return math.clamp(value, HudMinFactor, HudMaxFactor)
	end
	local hudRoot = make("Frame", {
		Name = "ActiveModulesHudRoot",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1 / Scale, 1 / Scale),
		Visible = true,
		ZIndex = 50,
		Parent = screenGui,
	})
	local hudScale = make("UIScale", { Scale = Scale, Parent = hudRoot })
	local hudFrame = make("Frame", {
		Name = "ActiveModulesHud",
		BackgroundColor3 = Palette.Base,
		BorderSizePixel = 0,
		Size = UDim2.new(0, HudWidth, 0, HudHeaderHeight + HudEmptyHeight),
		Visible = false,
		ZIndex = 51,
		Parent = hudRoot,
	})
	addCorner(hudFrame, 6)
	addStroke(hudFrame, Palette.Line, 1, 0)
	make("UIListLayout", {
		Parent = hudFrame,
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 0),
	})
	local hudHeader = make("TextButton", {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, HudHeaderHeight),
		BackgroundColor3 = Palette.Header,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 52,
		Parent = hudFrame,
	})
	make("Frame", {
		Name = "Stripe",
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = Palette.Active,
		BorderSizePixel = 0,
		ZIndex = 53,
		Parent = hudHeader,
	})
	make("Frame", {
		Name = "Divider",
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Palette.Line,
		BorderSizePixel = 0,
		ZIndex = 52,
		Parent = hudHeader,
	})
	make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(1, -16, 1, 0),
		Text = "ACTIVE MODULES",
		Font = FontHeader,
		TextSize = 11,
		TextColor3 = Palette.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = hudHeader,
	})
	local hudBody = make("Frame", {
		Name = "Body",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, HudEmptyHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = hudFrame,
	})
	make("UIListLayout", {
		Parent = hudBody,
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 2),
	})
	local hudResizeHandle = make("TextButton", {
		Name = "ResizeHandle",
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Palette.Header,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "◢",
		Font = FontBody,
		TextSize = 9,
		TextColor3 = Palette.Soft,
		Visible = false,
		ZIndex = 60,
		Parent = hudRoot,
	})
	addCorner(hudResizeHandle, 3)

	local activeHudDrag = nil
	local activeHudResize = nil
	local hudSignature = nil
	local function updateHudResizeHandle()
		if not hudFrame.Visible then
			hudResizeHandle.Visible = false
			return
		end
		hudResizeHandle.Visible = true
		local x = type(ActiveModulesHudState.x) == "number" and ActiveModulesHudState.x or 0
		local y = type(ActiveModulesHudState.y) == "number" and ActiveModulesHudState.y or 0
		local h = hudFrame.Size.Y.Offset
		if type(h) ~= "number" or h <= 0 then
			h = HudHeaderHeight
		end
		hudResizeHandle.Position = UDim2.fromOffset(x + HudWidth - 16, y + h - 16)
	end

	local function defaultHudPosition()
		local width = HudWidth * hudFactor()
		local maxX = math.max(0, BaseViewport.X - width)
		local defaultX = math.clamp(BaseViewport.X - width - SideMargin, 0, maxX)
		local defaultY = math.clamp(TopMargin, 0, math.max(0, BaseViewport.Y - HudHeaderHeight))
		return defaultX, defaultY
	end

	local function hudHeight()
		local height = hudFrame.Size.Y.Offset
		if type(height) ~= "number" or height <= 0 then
			return HudHeaderHeight
		end
		return height
	end

	local function clampActiveHudPosition()
		local defaultX, defaultY = defaultHudPosition()
		local x = ActiveModulesHudState.x
		local y = ActiveModulesHudState.y
		if type(x) ~= "number" then
			x = defaultX
		end
		if type(y) ~= "number" then
			y = defaultY
		end
		local factor = hudFactor()
		local maxX = math.max(0, BaseViewport.X - HudWidth * factor)
		local maxY = math.max(0, BaseViewport.Y - hudHeight() * factor)
		ActiveModulesHudState.x = math.clamp(x, 0, maxX)
		ActiveModulesHudState.y = math.clamp(y, 0, maxY)
		hudFrame.Position = UDim2.fromOffset(ActiveModulesHudState.x, ActiveModulesHudState.y)
		updateHudResizeHandle()
	end

	local function clearHudBody()
		for _, child in ipairs(hudBody:GetChildren()) do
			if child.ClassName ~= "UIListLayout" then
				child:Destroy()
			end
		end
	end

	local function moduleKeybindValue(module)
		local setting = module.settingById and module.settingById.keybind
		if setting and type(setting.value) == "string" then
			local value = setting.value
			if value ~= "" and value ~= "None" then
				return value
			end
		end
		return nil
	end

	refreshActiveModulesHud = function(force)
		local active = {}
		local parts = {}
		local totalBlocks = 0
		local activeBlocks = 0
		for _, module in ipairs(OrderedModules) do
			if string.sub(module.name, 1, 6) == "Block " then
				totalBlocks += 1
				if module.active then
					activeBlocks += 1
				end
			elseif module.active then
				local keybindValue = moduleKeybindValue(module) or ""
				table.insert(active, { name = module.name, keybind = keybindValue })
				table.insert(parts, module.name .. "|" .. keybindValue)
			end
		end
		if activeBlocks > 0 then
			local blockLabel = string.format("Blocks: %d/%d", activeBlocks, totalBlocks)
			table.insert(active, 1, { name = blockLabel, keybind = "" })
			table.insert(parts, 1, blockLabel .. "|")
		end
		local signature = table.concat(parts, ";")
		if not force and signature == hudSignature then
			hudFrame.Visible = ActiveModulesHudState.enabled == true
			clampActiveHudPosition()
			return
		end
		hudSignature = signature
		clearHudBody()
		local bodyHeight = HudEmptyHeight
		if #active == 0 then
			make("TextLabel", {
				Name = "EmptyState",
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
				Text = "No active modules",
				Font = FontBody,
				TextSize = 10,
				TextColor3 = Palette.Soft,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Parent = hudBody,
			})
		else
			bodyHeight = 8 + #active * HudRowHeight + (#active - 1) * 2
			addSpacer(hudBody, 4, 1)
			local order = 2
			for _, entry in ipairs(active) do
				local row = make("Frame", {
					Name = "ActiveModuleRow",
					LayoutOrder = order,
					Size = UDim2.new(1, -8, 0, HudRowHeight),
					BackgroundColor3 = Palette.Row,
					BorderSizePixel = 0,
					Parent = hudBody,
				})
				addCorner(row, 3)
				make("Frame", {
					Name = "Accent",
					Size = UDim2.new(0, 2, 1, 0),
					BackgroundColor3 = Palette.Active,
					BorderSizePixel = 0,
					Parent = row,
				})
				local hasKeybind = entry.keybind ~= ""
				make("TextLabel", {
					Name = "ModuleName",
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 8, 0, 0),
					Size = UDim2.new(1, hasKeybind and -60 or -12, 1, 0),
					Text = entry.name,
					Font = FontBody,
					TextSize = 11,
					TextColor3 = Palette.Text,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = row,
				})
				if hasKeybind then
					local badge = make("Frame", {
						Name = "KeybindBadge",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -5, 0.5, 0),
						Size = UDim2.new(0, 44, 0, 14),
						BackgroundColor3 = Palette.Header,
						BorderSizePixel = 0,
						Parent = row,
					})
					addCorner(badge, 3)
					make("TextLabel", {
						Name = "Label",
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 1, 0),
						Text = entry.keybind,
						Font = FontMono,
						TextSize = 9,
						TextColor3 = Palette.Highlight,
						TextXAlignment = Enum.TextXAlignment.Center,
						TextYAlignment = Enum.TextYAlignment.Center,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Parent = badge,
					})
				end
				order += 1
			end
			addSpacer(hudBody, 4, order)
		end
		hudBody.Size = UDim2.new(1, 0, 0, bodyHeight)
		hudFrame.Size = UDim2.new(0, HudWidth, 0, HudHeaderHeight + bodyHeight)
		hudFrame.Visible = ActiveModulesHudState.enabled == true
		hudScale.Scale = Scale * hudFactor()
		clampActiveHudPosition()
		updateHudResizeHandle()
	end

	updateActiveModulesHudLayout = function()
		hudRoot.Size = UDim2.fromScale(1 / Scale, 1 / Scale)
		hudScale.Scale = Scale * hudFactor()
		clampActiveHudPosition()
		updateHudResizeHandle()
	end

	resetActiveModulesHud = function()
		ActiveModulesHudState.scale = nil
		local defaultX, defaultY = defaultHudPosition()
		ActiveModulesHudState.x = defaultX
		ActiveModulesHudState.y = defaultY
		updateActiveModulesHudLayout()
	end

	toggleActiveModulesHud = function()
		ActiveModulesHudState.enabled = not ActiveModulesHudState.enabled
		if ActiveModulesHudState.enabled then
			clampActiveHudPosition()
		end
		refreshActiveModulesHud(true)
		if refreshPanelToggles then
			refreshPanelToggles()
		end
		saveState()
	end

	local function updateHudDrag(input)
		if not activeHudDrag or input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local mouse = Vector2.new(input.Position.X, input.Position.Y)
		local rawDelta = mouse - activeHudDrag.startMouse
		local delta = Vector2.new(rawDelta.X / Scale, rawDelta.Y / Scale)
		if not activeHudDrag.moved then
			if math.abs(delta.X) < DragThreshold and math.abs(delta.Y) < DragThreshold then
				return
			end
			activeHudDrag.moved = true
		end
		local factor = hudFactor()
		local maxX = math.max(0, BaseViewport.X - HudWidth * factor)
		local maxY = math.max(0, BaseViewport.Y - hudHeight() * factor)
		activeHudDrag.pendingX = math.clamp(activeHudDrag.startX + delta.X, 0, maxX)
		activeHudDrag.pendingY = math.clamp(activeHudDrag.startY + delta.Y, 0, maxY)
	end

	local function finishHudDrag()
		if not activeHudDrag then
			return
		end
		local drag = activeHudDrag
		activeHudDrag = nil
		if drag.moved then
			ActiveModulesHudState.x = drag.pendingX
			ActiveModulesHudState.y = drag.pendingY
			hudFrame.Position = UDim2.fromOffset(drag.pendingX, drag.pendingY)
			saveState()
		end
	end

	cancelActiveModulesHudDrag = function()
		activeHudDrag = nil
	end

	track(hudHeader.MouseEnter:Connect(function()
		tweenColor(hudHeader, "BackgroundColor3", Palette.Surface)
	end))
	track(hudHeader.MouseLeave:Connect(function()
		tweenColor(hudHeader, "BackgroundColor3", Palette.Header)
	end))
	track(hudHeader.InputBegan:Connect(function(input)
		if not overlayVisible or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if activeWindowDrag or activeSliderDrag or activeResizeDrag then
			return
		end
		if type(ActiveModulesHudState.x) ~= "number" or type(ActiveModulesHudState.y) ~= "number" then
			clampActiveHudPosition()
		end
		activeHudDrag = {
			startMouse = Vector2.new(input.Position.X, input.Position.Y),
			startX = ActiveModulesHudState.x,
			startY = ActiveModulesHudState.y,
			pendingX = ActiveModulesHudState.x,
			pendingY = ActiveModulesHudState.y,
			moved = false,
		}
	end))
	track(UserInputService.InputChanged:Connect(function(input)
		if activeHudDrag then
			updateHudDrag(input)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and activeHudDrag then
			finishHudDrag()
		end
	end))
	track(RunService.RenderStepped:Connect(function()
		if Unloaded or not overlayVisible then
			return
		end
		if activeHudDrag and activeHudDrag.moved then
			ActiveModulesHudState.x = activeHudDrag.pendingX
			ActiveModulesHudState.y = activeHudDrag.pendingY
			hudFrame.Position = UDim2.fromOffset(activeHudDrag.pendingX, activeHudDrag.pendingY)
			updateHudResizeHandle()
		end
	end))
	track(hudResizeHandle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		activeHudResize = {
			startMouse = Vector2.new(input.Position.X, input.Position.Y),
			startFactor = hudFactor(),
		}
	end))
	track(UserInputService.InputChanged:Connect(function(input)
		if not activeHudResize or input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local dx = input.Position.X - activeHudResize.startMouse.X
		local dy = input.Position.Y - activeHudResize.startMouse.Y
		local factor = math.clamp(activeHudResize.startFactor + (dx + dy) / 260, HudMinFactor, HudMaxFactor)
		ActiveModulesHudState.scale = factor
		updateActiveModulesHudLayout()
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if activeHudResize and input.UserInputType == Enum.UserInputType.MouseButton1 then
			activeHudResize = nil
			saveState()
		end
	end))
	end
	initActiveModulesHud()
end


local toast = make("Frame", {
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -8),
	Size = UDim2.new(0, 360, 0, ToastHeight),
	BackgroundColor3 = Palette.Surface,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 5000,
	Parent = root,
})
addCorner(toast, 6)
addStroke(toast, Palette.Line, 1, 0)
local toastLabel = make("TextLabel", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -24, 1, 0),
	Position = UDim2.new(0, 12, 0, 0),
	Text = "",
	Font = FontBody,
	TextSize = 12,
	TextColor3 = Palette.Text,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Parent = toast,
})

local gameToast = make("Frame", {
	Name = "GameToast",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, 16, 1, -16),
	Size = UDim2.new(0, 300, 0, ToastHeight),
	BackgroundColor3 = Palette.Surface,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 6000,
	Parent = screenGui,
})
addCorner(gameToast, 6)
addStroke(gameToast, Palette.Line, 1, 0)
local gameToastStripe = make("Frame", {
	Name = "Stripe",
	Position = UDim2.new(0, 4, 0, 4),
	Size = UDim2.new(0, 2, 1, -8),
	BackgroundColor3 = Palette.Highlight,
	BorderSizePixel = 0,
	ZIndex = 6001,
	Parent = gameToast,
})
addCorner(gameToastStripe, 1)
local gameToastLabel = make("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 14, 0, 0),
	Size = UDim2.new(1, -24, 1, 0),
	Text = "",
	Font = FontBody,
	TextSize = 12,
	TextColor3 = Palette.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 6001,
	Parent = gameToast,
})

local function hideToastInstant()
	toastToken += 1
	cancelTween(toast, "toastIn")
	cancelTween(toast, "toastOut")
	toast.Visible = false
	toast.Position = UDim2.new(0.5, 0, 1, -8)
	cancelTween(gameToast, "gameToastIn")
	cancelTween(gameToast, "gameToastOut")
	gameToast.Visible = false
	gameToast.Position = UDim2.new(1, 16, 1, -16)
end

showToast = function(message)
	toastToken += 1
	local token = toastToken
	if overlayVisible then
		toastLabel.Text = message
		if not toast.Visible then
			cancelTween(toast, "toastIn")
			cancelTween(toast, "toastOut")
			toast.Position = UDim2.new(0.5, 0, 1, -8)
			toast.Visible = true
		end
		tweenProps(toast, "toastIn", ToastInTweenInfo, { Position = UDim2.new(0.5, 0, 1, -18) })
		playSfx("toast")
		task.delay(2.2, function()
			if Unloaded or token ~= toastToken then
				return
			end
			tweenProps(toast, "toastOut", ToastOutTweenInfo, { Position = UDim2.new(0.5, 0, 1, -8) })
			task.delay(ToastOutTime + 0.02, function()
				if not Unloaded and token == toastToken then
					toast.Visible = false
				end
			end)
		end)
	else
		gameToastLabel.Text = message
		cancelTween(gameToast, "gameToastIn")
		cancelTween(gameToast, "gameToastOut")
		gameToast.Position = UDim2.new(1, 16, 1, -16)
		gameToast.Visible = true
		tweenProps(gameToast, "gameToastIn", ToastInTweenInfo, { Position = UDim2.new(1, -16, 1, -16) })
		playSfx("toast")
		task.delay(2.2, function()
			if Unloaded or token ~= toastToken then
				return
			end
			tweenProps(gameToast, "gameToastOut", ToastOutTweenInfo, { Position = UDim2.new(1, 16, 1, -16) })
			task.delay(ToastOutTime + 0.02, function()
				if not Unloaded and token == toastToken then
					gameToast.Visible = false
				end
			end)
		end)
	end
end

-- Apply saved module state.
local function applySavedModules()
	if type(savedState) ~= "table" then
		return
	end

	local options = savedState.options
	if type(options) == "table" then
		if type(options.sfxEnabled) == "boolean" then
			SfxSettings.enabled.value = options.sfxEnabled
		end
		if type(options.sfxVolume) == "number" then
			SfxSettings.volume.value = math.clamp(options.sfxVolume, SfxSettings.volume.min, SfxSettings.volume.max)
		end
		if type(options.uiScale) == "number" then
			UiScaleSettings.scale.value = math.clamp(options.uiScale, MinUiScalePercent, MaxUiScalePercent)
		end
		if type(options.musicEnabled) == "boolean" then
			MusicSettings.enabled.value = options.musicEnabled
		end
		if type(options.masterVolume) == "number" then
			MusicSettings.master.value = math.clamp(options.masterVolume, 0, 100)
		end
		if type(options.uiMusicVolume) == "number" then
			MusicSettings.volume.value = math.clamp(options.uiMusicVolume, 0, 100)
		elseif type(options.musicVolume) == "number" then
			MusicSettings.volume.value = math.clamp(math.floor(options.musicVolume / 2 + 0.5), 0, 100)
		end
		if type(options.musicBackgroundVolume) == "number" then
			MusicSettings.background.value = math.clamp(options.musicBackgroundVolume, MusicSettings.background.min, MusicSettings.background.max)
		end
		MusicPlayerMaster.value = MusicSettings.master.value
		MusicPlayerVolume.value = MusicSettings.volume.value
		MusicBackgroundVolume.value = MusicSettings.background.value
		local triggers = options.sfxTriggers
		if type(triggers) == "table" then
			for _, category in ipairs(SfxTriggerOrder) do
				if type(triggers[category]) == "boolean" then
					SfxTriggerSettings[category].value = triggers[category]
				end
			end
		end
		refreshSetting(SfxSettings.enabled)
		refreshSetting(SfxSettings.volume)
		refreshSetting(UiScaleSettings.scale)
		refreshSetting(MusicSettings.enabled)
		refreshSetting(MusicSettings.master)
		refreshSetting(MusicSettings.volume)
		refreshSetting(MusicSettings.background)
		refreshSetting(MusicPlayerMaster)
		refreshSetting(MusicPlayerVolume)
		refreshSetting(MusicBackgroundVolume)
		for _, category in ipairs(SfxTriggerOrder) do
			refreshSetting(SfxTriggerSettings[category])
		end
	end

	if type(savedState.modules) ~= "table" then
		return
	end
	for _, module in ipairs(OrderedModules) do
		local saved = savedState.modules[module.key]
		if type(saved) == "table" then
			if type(saved.active) == "boolean" then
				module.active = saved.active
			end
			if type(saved.settingsOpen) == "boolean" and #module.settings > 0 then
				module.settingsOpen = saved.settingsOpen
			end
			if type(saved.values) == "table" then
				for _, setting in ipairs(module.settings) do
					local value = saved.values[setting.id]
					if setting.kind == "toggle" and type(value) == "boolean" then
						setting.value = value
					elseif setting.kind == "slider" and type(value) == "number" then
						setting.value = math.clamp(value, setting.min, setting.max)
					elseif setting.kind == "dropdown" and type(value) == "string" then
						for _, option in ipairs(setting.options) do
							if option == value then
								setting.value = value
								break
							end
						end
					elseif setting.kind == "keybind" and type(value) == "string" then
						setting.value = value
					elseif setting.kind == "text" and type(value) == "string" then
						setting.value = value
					end
				end
			end
		end
	end
end


-- Censor modules (MISC): Avatar Censor, Name Censor, Leaderboard Censor.
do
	local function initCensorSystem()
		local CensoredText = "Censored"
		local GraySkinColor = Color3.fromRGB(163, 162, 165)
		local DefaultFaceTexture = "rbxasset://textures/face.png"
		local AvatarTickInterval = 0.1
		local LeaderboardTickInterval = 0.25
		local censorTickElapsed = 0
		local leaderboardTickElapsed = 0
		local hudRefreshElapsed = 0
		local avatarCensorState = {}
		local nameCensorState = {}
		local leaderboardTouched = {}

		local BodyPartNames = {
			Head = true,
			Torso = true,
			["Left Arm"] = true,
			["Right Arm"] = true,
			["Left Leg"] = true,
			["Right Leg"] = true,
			UpperTorso = true,
			LowerTorso = true,
			LeftUpperArm = true,
			LeftLowerArm = true,
			LeftHand = true,
			RightUpperArm = true,
			RightLowerArm = true,
			RightHand = true,
			LeftUpperLeg = true,
			LeftLowerLeg = true,
			LeftFoot = true,
			RightUpperLeg = true,
			RightLowerLeg = true,
			RightFoot = true,
		}
		-- Highlight is intentionally NOT here: chams use Highlights and must keep working.
		local HiddenEffectClasses = {
			ParticleEmitter = true,
			Trail = true,
			Beam = true,
			Fire = true,
			Smoke = true,
			Sparkles = true,
		}
		local HiddenClothingClasses = {
			Shirt = true,
			Pants = true,
			TShirt = true,
		}
		local TorsoMeshClasses = {
			SpecialMesh = true,
			Mesh = true,
			FileMesh = true,
		}

		local function splitTargetList(raw)
			local set = {}
			if type(raw) ~= "string" then
				return set
			end
			for token in string.gmatch(raw, "[^,;\r\n]+") do
				local trimmed = string.match(token, "^%s*(.-)%s*$")
				if string.sub(trimmed, 1, 1) == "@" then
					trimmed = string.sub(trimmed, 2)
				end
				if #trimmed > 0 then
					set[string.lower(trimmed)] = true
				end
			end
			return set
		end

		local function cachedTargetList(module, id, rawKey, cacheKey)
			local setting = module.settingById and module.settingById[id]
			local raw = setting and tostring(setting.value or "") or ""
			if module[rawKey] ~= raw then
				module[rawKey] = raw
				module[cacheKey] = splitTargetList(raw)
			end
			return module[cacheKey]
		end

		local function getPlayerCharacter(player)
			local char = player and player.Character
			if char ~= nil and char.FindFirstChild ~= nil then
				return char
			end
			return nil
		end

		local function getRankFrame(player)
			local char = getPlayerCharacter(player)
			if not char then
				return nil
			end
			local head = char:FindFirstChild("Head")
			local rank = head and head:FindFirstChild("Rank")
			return rank and rank:FindFirstChild("Frame") or nil
		end

		local function modeIsExcept(module, settingId)
			local setting = module.settingById and module.settingById[settingId]
			return setting ~= nil and setting.value == "Except Listed"
		end

		local function playerMatchesCensor(module, player)
			if not module or not module.active then
				return false
			end
			local allSetting = module.settingById and module.settingById.all
			if allSetting and allSetting.value == true then
				return true
			end
			local teams = cachedTargetList(module, "teams", "_teamRawCache", "_teamCache")
			if next(teams) ~= nil then
				local team = player.Team
				local teamListed = team ~= nil and type(team.Name) == "string" and teams[string.lower(team.Name)] == true
				if not teamListed then
					local frame = getRankFrame(player)
					local role = frame and frame:FindFirstChild("TextLabel")
					if role and type(role.Text) == "string" then
						local roleText = role.Text
						local nameState = nameCensorState[player]
						if nameState and nameState.labels and nameState.labels[role] ~= nil then
							roleText = nameState.labels[role]
						end
						if teams[string.lower(roleText)] == true then
							teamListed = true
						end
					end
				end
				if modeIsExcept(module, "teamsMode") then
					if not teamListed then
						return true
					end
				elseif teamListed then
					return true
				end
			end
			local players = cachedTargetList(module, "players", "_playerRawCache", "_playerCache")
			if next(players) ~= nil then
				local username = string.lower(tostring(player.Name or ""))
				local displayName = string.lower(tostring(player.DisplayName or ""))
				local userId = tostring(player.UserId or "")
				local playerListed = players[username] == true or players[displayName] == true or players[userId] == true
				if modeIsExcept(module, "playersMode") then
					if not playerListed then
						return true
					end
				elseif playerListed then
					return true
				end
			end
			return false
		end

		local function isBodyPart(part, char)
			return part.Parent == char and BodyPartNames[part.Name] == true
		end

		local function restoreAvatarPlayer(player)
			local state = avatarCensorState[player]
			if not state then
				return
			end
			avatarCensorState[player] = nil
			if state.scanConnection then
				pcall(function()
					state.scanConnection:Disconnect()
				end)
			end
			for part, originalColor in pairs(state.bodyColors) do
				if part.Parent ~= nil then
					pcall(function()
						part.Color = originalColor
					end)
				end
			end
			for part, originalModifier in pairs(state.hiddenParts) do
				if part.Parent ~= nil then
					pcall(function()
						part.LocalTransparencyModifier = originalModifier
					end)
				end
			end
			for decal, originalTransparency in pairs(state.hiddenDecals) do
				if decal.Parent ~= nil then
					pcall(function()
						decal.Transparency = originalTransparency
					end)
				end
			end
			for faceDecal, faceInfo in pairs(state.faces) do
				if faceDecal.Parent ~= nil then
					pcall(function()
						faceDecal.Texture = faceInfo.texture
						faceDecal.Transparency = faceInfo.transparency
					end)
				end
			end
			for effect, originalEnabled in pairs(state.hiddenEffects) do
				if effect.Parent ~= nil then
					pcall(function()
						effect.Enabled = originalEnabled
					end)
				end
			end
			for object, originalParent in pairs(state.hiddenObjects) do
				if object.Parent == nil and originalParent ~= nil then
					pcall(function()
						object.Parent = originalParent
					end)
				end
			end
		end

		local function scanAvatarCharacter(player, state, char)
			state.scanDirty = false
			for _, desc in ipairs(char:GetDescendants()) do
				local className = desc.ClassName
				if desc:IsA("BasePart") then
					if isBodyPart(desc, char) then
						if state.bodyColors[desc] == nil then
							state.bodyColors[desc] = desc.Color
							desc.Color = GraySkinColor
						elseif desc.Color == state.bodyColors[desc] then
							desc.Color = GraySkinColor
						end
					elseif desc.Name ~= "HumanoidRootPart" and state.hiddenParts[desc] == nil then
						local originalModifier = desc.LocalTransparencyModifier
						if type(originalModifier) == "number" and originalModifier < 1 then
							state.hiddenParts[desc] = originalModifier
							desc.LocalTransparencyModifier = 1
						end
					end
				elseif desc:IsA("Decal") or desc:IsA("Texture") then
					local parent = desc.Parent
					if parent ~= nil and (parent == char or BodyPartNames[parent.Name] == true) then
						local isFace = parent.Name == "Head" and string.lower(tostring(desc.Name or "")) == "face"
						if isFace then
							if state.faces[desc] == nil then
								state.faces[desc] = { texture = desc.Texture, transparency = desc.Transparency }
							end
							desc.Texture = DefaultFaceTexture
							desc.Transparency = 0
						elseif state.hiddenDecals[desc] == nil then
							local originalTransparency = desc.Transparency
							if type(originalTransparency) == "number" then
								state.hiddenDecals[desc] = originalTransparency
								desc.Transparency = 1
							end
						end
					end
				elseif HiddenEffectClasses[className] == true then
					if state.hiddenEffects[desc] == nil then
						state.hiddenEffects[desc] = desc.Enabled ~= false
						if desc.Enabled ~= false then
							desc.Enabled = false
						end
					end
				elseif HiddenClothingClasses[className] == true and desc.Parent == char then
					if state.hiddenObjects[desc] == nil then
						state.hiddenObjects[desc] = char
						desc.Parent = nil
					end
				elseif TorsoMeshClasses[className] == true and desc.Parent ~= nil and desc.Parent.Name == "Torso" and desc.Parent.Parent == char then
					if state.hiddenObjects[desc] == nil then
						state.hiddenObjects[desc] = desc.Parent
						desc.Parent = nil
					end
				end
			end
		end

		local function applyAvatarCensor(module)
			local active = module ~= nil and module.active == true
			if not active and next(avatarCensorState) == nil then
				return
			end
			local seen = {}
			for _, player in ipairs(Players:GetPlayers()) do
				seen[player] = true
				local char = getPlayerCharacter(player)
				local state = avatarCensorState[player]
				if state and state.char ~= char then
					restoreAvatarPlayer(player)
					state = nil
				end
				if not (active and char ~= nil and playerMatchesCensor(module, player)) then
					if state then
						restoreAvatarPlayer(player)
					end
				else
					if not state then
						state = {
							char = char,
							bodyColors = {},
							hiddenParts = {},
							hiddenDecals = {},
							faces = {},
							hiddenEffects = {},
							hiddenObjects = {},
							scanDirty = true,
						}
						avatarCensorState[player] = state
						state.scanConnection = char.DescendantAdded:Connect(function()
							if avatarCensorState[player] == state then
								state.scanDirty = true
							end
						end)
					end
					-- Only restore gray when the game reset a part to its original color; never overwrite chams colors.
					for part, originalColor in pairs(state.bodyColors) do
						if part.Parent ~= nil and part.Color == originalColor then
							part.Color = GraySkinColor
						end
					end
					for faceDecal in pairs(state.faces) do
						if faceDecal.Parent ~= nil then
							if faceDecal.Texture ~= DefaultFaceTexture then
								faceDecal.Texture = DefaultFaceTexture
							end
							if faceDecal.Transparency ~= 0 then
								faceDecal.Transparency = 0
							end
						end
					end
					if state.scanDirty then
						pcall(scanAvatarCharacter, player, state, char)
					end
				end
			end
			if next(avatarCensorState) ~= nil then
				for player in pairs(avatarCensorState) do
					if not seen[player] then
						restoreAvatarPlayer(player)
					end
				end
			end
		end

		local function collectOverheadNameLabels(player, char)
			local labels = {}
			local displayName = player.DisplayName or ""
			local username = player.Name or ""
			for _, desc in ipairs(char:GetDescendants()) do
				if desc:IsA("TextLabel") then
					local parent = desc.Parent
					local billboard = parent and parent.Parent
					if billboard and billboard:IsA("BillboardGui") then
						local text = desc.Text
						local billboardName = string.lower(tostring(billboard.Name or ""))
						if billboardName == "rank" or billboardName == "rank2" or desc.Name == "Name1" or desc.Name == "Name" or text == displayName or text == username then
							table.insert(labels, desc)
						end
					end
				end
			end
			return labels
		end

		local function restoreNamePlayer(player)
			local state = nameCensorState[player]
			if not state then
				return
			end
			nameCensorState[player] = nil
			if state.scanConnection then
				pcall(function()
					state.scanConnection:Disconnect()
				end)
			end
			for label, original in pairs(state.labels) do
				if label.Parent ~= nil then
					pcall(function()
						label.Text = original
					end)
				end
			end
			local humanoid = state.humanoid
			if humanoid and humanoid.Parent ~= nil then
				pcall(function()
					humanoid.DisplayName = state.humanoidDisplayName or ""
				end)
			end
		end

		local function scanNameCharacter(player, state, char)
			state.scanDirty = false
			local labels = collectOverheadNameLabels(player, char)
			local seen = {}
			for _, label in ipairs(labels) do
				seen[label] = true
				if state.labels[label] == nil then
					state.labels[label] = label.Text
				end
				if label.Text ~= CensoredText then
					label.Text = CensoredText
				end
			end
			for label, original in pairs(state.labels) do
				if label.Parent == nil then
					state.labels[label] = nil
				elseif not seen[label] then
					if label.Text == CensoredText then
						label.Text = original
					end
					state.labels[label] = nil
				end
			end
			local humanoid = char:FindFirstChild("Humanoid")
			if humanoid then
				if state.humanoid ~= humanoid then
					if state.humanoid and state.humanoid.Parent ~= nil then
						state.humanoid.DisplayName = state.humanoidDisplayName or ""
					end
					state.humanoid = humanoid
					state.humanoidDisplayName = humanoid.DisplayName or ""
				end
				if humanoid.DisplayName ~= CensoredText then
					humanoid.DisplayName = CensoredText
				end
			end
		end

		local function applyNameCensor(module)
			local active = module ~= nil and module.active == true
			if not active and next(nameCensorState) == nil then
				return
			end
			local seen = {}
			for _, player in ipairs(Players:GetPlayers()) do
				seen[player] = true
				local char = getPlayerCharacter(player)
				local state = nameCensorState[player]
				if state and state.char ~= char then
					restoreNamePlayer(player)
					state = nil
				end
				if not (active and char ~= nil and playerMatchesCensor(module, player)) then
					if state then
						restoreNamePlayer(player)
					end
				else
					if not state then
						state = { char = char, labels = {}, humanoid = nil, humanoidDisplayName = "", scanDirty = true }
						nameCensorState[player] = state
						state.scanConnection = char.DescendantAdded:Connect(function()
							if nameCensorState[player] == state then
								state.scanDirty = true
							end
						end)
					end
					if state.scanDirty then
						pcall(scanNameCharacter, player, state, char)
					end
					for label in pairs(state.labels) do
						if label.Parent ~= nil and label.Text ~= CensoredText then
							label.Text = CensoredText
						end
					end
					if state.humanoid and state.humanoid.Parent ~= nil and state.humanoid.DisplayName ~= CensoredText then
						state.humanoid.DisplayName = CensoredText
					end
				end
			end
			if next(nameCensorState) ~= nil then
				for player in pairs(nameCensorState) do
					if not seen[player] then
						restoreNamePlayer(player)
					end
				end
			end
		end

		local function getLeaderboardGui()
			local ok, coreGui = pcall(function()
				return game:GetService("CoreGui")
			end)
			if ok and coreGui then
				local gui = coreGui:FindFirstChild("PlayerList")
				if gui then
					return gui
				end
			end
			if typeof(gethui) == "function" then
				local huiOk, container = pcall(gethui)
				if huiOk and container then
					local gui = container:FindFirstChild("PlayerList")
					if gui then
						return gui
					end
				end
			end
			return nil
		end

		local function collectPlayerNameOwners()
			local ownerByLower = {}
			for _, player in ipairs(Players:GetPlayers()) do
				local displayName = player.DisplayName or ""
				if displayName ~= "" then
					local key = string.lower(displayName)
					if ownerByLower[key] == nil then
						ownerByLower[key] = player
					end
				end
				local username = player.Name or ""
				if username ~= "" then
					local key = string.lower(username)
					if ownerByLower[key] == nil then
						ownerByLower[key] = player
					end
				end
			end
			return ownerByLower
		end

		local function applyLeaderboardCensor(module)
			local active = module ~= nil and module.active == true
			if not active and next(leaderboardTouched) == nil then
				return
			end
			local targets = nil
			if active then
				targets = {}
				for _, player in ipairs(Players:GetPlayers()) do
					if playerMatchesCensor(module, player) then
						local displayName = player.DisplayName or ""
						local username = player.Name or ""
						if displayName ~= "" then
							targets[string.lower(displayName)] = true
						end
						if username ~= "" then
							targets[string.lower(username)] = true
						end
					end
				end
			end
			local gui = getLeaderboardGui()
			if not gui then
				if not targets then
					table.clear(leaderboardTouched)
				end
				return
			end
			local wanted = {}
			if targets and next(targets) ~= nil then
				local ownerByLower = collectPlayerNameOwners()
				local labelInfo = {}
				local labelList = {}
				for _, desc in ipairs(gui:GetDescendants()) do
					if desc:IsA("TextLabel") then
						local text = desc.Text
						if type(text) == "string" then
							local original = text
							if text == CensoredText and leaderboardTouched[desc] ~= nil then
								original = leaderboardTouched[desc]
							end
							local key = string.lower(original)
							local owner = ownerByLower[key]
							local isName = owner ~= nil and original ~= ""
							labelInfo[desc] = { original = original, owner = owner, isName = isName, key = key }
							table.insert(labelList, desc)
						end
					end
				end
				for _, label in ipairs(labelList) do
					local info = labelInfo[label]
					local targeted = info.isName and (targets[info.key] == true or (info.owner ~= nil and playerMatchesCensor(module, info.owner)))
					if targeted then
						wanted[label] = info.original
						local ancestor = label.Parent
						local depth = 0
						local chosen = nil
						while ancestor ~= nil and ancestor ~= gui and depth < 5 do
							depth += 1
							local otherPlayer = false
							local nonNameLabels = {}
							for _, desc in ipairs(ancestor:GetDescendants()) do
								if desc:IsA("TextLabel") then
									local dInfo = labelInfo[desc]
									if dInfo then
										if dInfo.isName then
											if info.owner ~= nil then
												if dInfo.owner ~= info.owner then
													otherPlayer = true
													break
												end
											elseif dInfo.key ~= info.key then
												otherPlayer = true
												break
											end
										else
											table.insert(nonNameLabels, desc)
										end
									end
								end
							end
							if otherPlayer then
								break
							end
							if #nonNameLabels > 0 then
								chosen = nonNameLabels
							end
							ancestor = ancestor.Parent
						end
						if chosen then
							for _, statLabel in ipairs(chosen) do
								local sInfo = labelInfo[statLabel]
								if sInfo and sInfo.original ~= "" then
									wanted[statLabel] = sInfo.original
								end
							end
						end
					end
				end
			end
			for label, original in pairs(leaderboardTouched) do
				if label.Parent == nil then
					leaderboardTouched[label] = nil
				elseif not wanted[label] then
					if label.Text == CensoredText then
						pcall(function()
							label.Text = original
						end)
					end
					leaderboardTouched[label] = nil
				end
			end
			for label, original in pairs(wanted) do
				local current = label.Text
				if current ~= CensoredText then
					leaderboardTouched[label] = current
					pcall(function()
						label.Text = CensoredText
					end)
				elseif leaderboardTouched[label] == nil then
					leaderboardTouched[label] = original
				end
			end
		end

		RuntimeCleanups.censor = function()
			local players = {}
			for player in pairs(avatarCensorState) do
				table.insert(players, player)
			end
			for _, player in ipairs(players) do
				restoreAvatarPlayer(player)
			end
			table.clear(players)
			for player in pairs(nameCensorState) do
				table.insert(players, player)
			end
			for _, player in ipairs(players) do
				restoreNamePlayer(player)
			end
			for label, original in pairs(leaderboardTouched) do
				if label.Parent ~= nil then
					pcall(function()
						label.Text = original
					end)
				end
			end
			table.clear(leaderboardTouched)
		end

		moduleTick = function(dt)
			if Unloaded then
				return
			end
			local stepDt = type(dt) == "number" and dt > 0 and dt or 0.016
			censorTickElapsed += stepDt
			if censorTickElapsed >= AvatarTickInterval then
				censorTickElapsed = 0
				applyAvatarCensor(ModuleByName["Avatar Censor"])
				applyNameCensor(ModuleByName["Name Censor"])
			end
			leaderboardTickElapsed += stepDt
			if leaderboardTickElapsed >= LeaderboardTickInterval then
				leaderboardTickElapsed = 0
				applyLeaderboardCensor(ModuleByName["Leaderboard Censor"])
			end
			hudRefreshElapsed += stepDt
			if hudRefreshElapsed >= 0.3 then
				hudRefreshElapsed = 0
				if refreshActiveModulesHud then
					refreshActiveModulesHud(false)
				end
			end
		end
	end
	initCensorSystem()
end


-- Movement modules: Fly Bypass (V2 + V1) and Noclip, ported 1:1 from WASOR.
do
	local function initMovementRuntime()
		local FlyModule = ModuleByName["Fly Bypass"]
		local NoclipModule = ModuleByName["Noclip"]
		local camera = workspace.CurrentCamera
		local flyMode = "off"
		local flyChar = nil
		local virtualPos = nil
		local animConn = nil
		local noclipOrigCanCollide = setmetatable({}, { __mode = "k" })
		local collisionsApplied = false
		local lastNoclipChar = nil

		local function getCharacterParts()
			local char = LocalPlayer and LocalPlayer.Character
			if char == nil or char.FindFirstChild == nil then
				return nil, nil, nil
			end
			local hum = char:FindFirstChild("Humanoid")
			local hrp = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso")
			return char, hum, hrp
		end

		local function flyEnabled()
			return FlyModule ~= nil and FlyModule.active == true
		end

		local function noclipEnabled()
			return NoclipModule ~= nil and NoclipModule.active == true
		end

		local function flySetting(id)
			local setting = FlyModule and FlyModule.settingById and FlyModule.settingById[id]
			return setting and setting.value
		end

		local function flyVersion()
			return flySetting("version") == "V1" and "V1" or "V2"
		end

		local function flySpeed()
			local speed = tonumber(flySetting("speed"))
			return speed or 60
		end

		local function autoNoclipEnabled()
			return flySetting("autoNoclip") ~= false
		end

		local function shiftBoostEnabled()
			return flySetting("shiftBoost") ~= false
		end

		local function isTextInputFocused()
			if typeof(UserInputService.GetFocusedTextBox) ~= "function" then
				return false
			end
			local ok, box = pcall(UserInputService.GetFocusedTextBox, UserInputService)
			return ok and box ~= nil
		end

		local function getCameraLook()
			local cam = workspace.CurrentCamera or camera
			local camCF = cam and cam.CFrame
			if camCF ~= nil and camCF.LookVector ~= nil then
				return camCF.LookVector, camCF.RightVector or Vector3.new(1, 0, 0)
			end
			return Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)
		end

		local function cleanLegacyMovers(hrp)
			if not hrp then
				return
			end
			for _, name in ipairs({ "VoidBypassFly", "VoidBypassBG", "VoidFlyBV", "VoidFlyBG", "MizuAntiFallBV", "MizuLinearVel", "MizuAlignOri", "MizuFlyAttachment" }) do
				local obj = hrp:FindFirstChild(name)
				if obj then
					pcall(function()
						obj:Destroy()
					end)
				end
			end
		end

		local function getFallAnimationIds(char)
			local fallIds = {}
			if not char then
				return fallIds
			end
			local animateScript = char:FindFirstChild("Animate")
			if animateScript then
				for _, folderName in ipairs({ "fall", "freefall" }) do
					local folder = animateScript:FindFirstChild(folderName)
					if folder then
						for _, anim in ipairs(folder:GetDescendants()) do
							if anim:IsA("Animation") and anim.AnimationId ~= "" then
								fallIds[anim.AnimationId] = true
							end
						end
					end
				end
			end
			return fallIds
		end

		local function isFallTrack(track, fallIds)
			if not track then
				return false
			end
			local lowerName = string.lower(track.Name or "")
			if string.find(lowerName, "fall", 1, true) or string.find(lowerName, "freefall", 1, true) then
				return true
			end
			local anim = track.Animation
			if anim and anim.AnimationId and fallIds[anim.AnimationId] then
				return true
			end
			return false
		end

		local function stopFallAnimationsNow(char, hum)
			if not (char and hum) then
				return
			end
			local fallIds = getFallAnimationIds(char)
			local animator = hum:FindFirstChild("Animator")
			pcall(function()
				local tracks = animator and animator:GetPlayingAnimationTracks() or hum:GetPlayingAnimationTracks()
				for _, track in ipairs(tracks) do
					if isFallTrack(track, fallIds) then
						track:Stop(0)
					end
				end
			end)
		end

		local function bindAntiFallAnimation(char, hum)
			if animConn then
				pcall(function()
					animConn:Disconnect()
				end)
				animConn = nil
			end
			if not (char and hum) then
				return
			end
			stopFallAnimationsNow(char, hum)
			local animator = hum:FindFirstChild("Animator")
			if animator and animator.AnimationPlayed then
				local fallIds = getFallAnimationIds(char)
				animConn = animator.AnimationPlayed:Connect(function(track)
					if flyEnabled() and flyVersion() ~= "V1" and isFallTrack(track, fallIds) then
						track:Stop(0)
					end
				end)
			end
		end

		local function setHumanoidFlightStates(hum, active)
			if not hum then
				return
			end
			pcall(function()
				hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, not active)
				hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not active)
				hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, not active)
			end)
			if active then
				pcall(function()
					local currentState = hum:GetState()
					if currentState == Enum.HumanoidStateType.Freefall or currentState == Enum.HumanoidStateType.FallingDown then
						hum:ChangeState(Enum.HumanoidStateType.Running)
					end
				end)
				hum.PlatformStand = true
			else
				hum.PlatformStand = false
				pcall(function()
					hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
					hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
					hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
					hum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
					hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
					hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
				end)
			end
		end

		local function releaseCollisions()
			for part, original in pairs(noclipOrigCanCollide) do
				if part.Parent ~= nil then
					pcall(function()
						if part.CanCollide ~= original then
							part.CanCollide = original
						end
					end)
				end
			end
			table.clear(noclipOrigCanCollide)
			collisionsApplied = false
		end

		local function updateNoclipCollisions()
			local wantNoclip = noclipEnabled() or (flyEnabled() and flyVersion() ~= "V1" and autoNoclipEnabled())
			local char = getCharacterParts()
			if char ~= lastNoclipChar then
				if collisionsApplied then
					releaseCollisions()
				end
				lastNoclipChar = char
			end
			if not wantNoclip then
				if collisionsApplied then
					releaseCollisions()
				end
				return
			end
			if not char then
				return
			end
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") then
					if noclipOrigCanCollide[part] == nil then
						noclipOrigCanCollide[part] = part.CanCollide
					end
					if part.CanCollide ~= false then
						part.CanCollide = false
					end
				end
			end
			collisionsApplied = true
		end

		local function getMoveDirectionV2(hum)
			local lookVec, rightVec = getCameraLook()
			if isTextInputFocused() then
				return Vector3.new(0, 0, 0), lookVec
			end
			local moveDir = Vector3.new(0, 0, 0)
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then
				moveDir = moveDir + lookVec
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then
				moveDir = moveDir - lookVec
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then
				moveDir = moveDir - rightVec
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then
				moveDir = moveDir + rightVec
			end
			if moveDir.Magnitude == 0 and hum and hum.MoveDirection and hum.MoveDirection.Magnitude > 0 then
				local flatLook = Vector3.new(lookVec.X, 0, lookVec.Z)
				local flatRight = Vector3.new(rightVec.X, 0, rightVec.Z)
				if flatLook.Magnitude > 0.01 and flatRight.Magnitude > 0.01 then
					local fwd = hum.MoveDirection:Dot(flatLook.Unit)
					local side = hum.MoveDirection:Dot(flatRight.Unit)
					moveDir = (lookVec * fwd) + (rightVec * side)
				end
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
				moveDir = moveDir + Vector3.new(0, 1, 0)
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.C) then
				moveDir = moveDir - Vector3.new(0, 1, 0)
			end
			if moveDir.Magnitude > 0 then
				return moveDir.Unit, lookVec
			end
			return Vector3.new(0, 0, 0), lookVec
		end

		local function stopFlightV2()
			if animConn then
				pcall(function()
					animConn:Disconnect()
				end)
				animConn = nil
			end
			virtualPos = nil
			flyChar = nil
			local char, hum, hrp = getCharacterParts()
			if hrp then
				cleanLegacyMovers(hrp)
			end
			if hum then
				setHumanoidFlightStates(hum, false)
				pcall(function()
					local isGrounded = false
					if hrp and workspace.Raycast then
						local rayParams = RaycastParams.new()
						rayParams.FilterType = Enum.RaycastFilterType.Exclude
						if char then
							rayParams.FilterDescendantsInstances = { char }
						end
						local ray = workspace:Raycast(hrp.CFrame.Position, Vector3.new(0, -5, 0), rayParams)
						if ray and ray.Instance then
							isGrounded = true
						end
					end
					if isGrounded then
						if hrp then
							hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
							hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
						end
						hum:ChangeState(Enum.HumanoidStateType.Running)
					else
						if hrp and hrp.AssemblyLinearVelocity and hrp.AssemblyLinearVelocity.Magnitude and hrp.AssemblyLinearVelocity.Magnitude > 100 then
							hrp.AssemblyLinearVelocity = Vector3.new(0, -1, 0)
						end
						hum:ChangeState(Enum.HumanoidStateType.Freefall)
					end
				end)
			end
		end

		local function startFlightV2()
			if flyMode == "V2" then
				stopFlightV2()
			end
			local char, hum, hrp = getCharacterParts()
			if hrp then
				cleanLegacyMovers(hrp)
				virtualPos = hrp.CFrame.Position
				pcall(function()
					hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
					hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
				end)
			end
			if char and hum then
				setHumanoidFlightStates(hum, true)
				bindAntiFallAnimation(char, hum)
			end
			flyChar = char
		end

		local function cleanupV1()
			if animConn then
				pcall(function()
					animConn:Disconnect()
				end)
				animConn = nil
			end
			local _, hum, hrp = getCharacterParts()
			if hum then
				setHumanoidFlightStates(hum, false)
			end
			if hrp then
				cleanLegacyMovers(hrp)
			end
			virtualPos = nil
			flyChar = nil
		end

		local function syncFlyMode()
			local desired = "off"
			if flyEnabled() then
				desired = flyVersion()
			end
			if desired == flyMode then
				return
			end
			if flyMode == "V2" then
				stopFlightV2()
			elseif flyMode == "V1" then
				cleanupV1()
			end
			flyMode = desired
			if flyMode == "V2" then
				startFlightV2()
			end
		end

		local function stepFlightV2()
			if flyMode ~= "V2" or not flyEnabled() then
				return
			end
			local c, h, r = getCharacterParts()
			if not (c and h and r) then
				return
			end
			if flyChar ~= c then
				virtualPos = r.CFrame.Position
				bindAntiFallAnimation(c, h)
				flyChar = c
			end
			setHumanoidFlightStates(h, true)
			stopFallAnimationsNow(c, h)
			if not virtualPos then
				virtualPos = r.CFrame.Position
			end
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.new(0, 0.01, 0)
				r.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end)
			local lookVec = getCameraLook()
			r.CFrame = CFrame.new(virtualPos, virtualPos + lookVec)
		end

		local function heartbeatFlightV2(dt)
			if flyMode ~= "V2" or not flyEnabled() then
				return
			end
			local c, h, r = getCharacterParts()
			if not (c and h and r) then
				return
			end
			setHumanoidFlightStates(h, true)
			cleanLegacyMovers(r)
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				r.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end)
			if not virtualPos then
				virtualPos = r.CFrame.Position
			end
			local activeSpeed = flySpeed()
			if shiftBoostEnabled() and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
				activeSpeed = activeSpeed * 2
			end
			local frameDelta = math.min(dt or 0.016, 0.1)
			local moveDir, lookVec = getMoveDirectionV2(h)
			if moveDir.Magnitude > 0 then
				virtualPos = virtualPos + (moveDir * (activeSpeed * frameDelta))
			end
			r.CFrame = CFrame.new(virtualPos, virtualPos + lookVec)
		end

		local function heartbeatFlightV1(dt)
			if flyMode ~= "V1" or not flyEnabled() then
				return
			end
			local _, h, r = getCharacterParts()
			if not (h and r) then
				return
			end
			h.PlatformStand = true
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				r.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end)
			cleanLegacyMovers(r)
			local speed = flySpeed()
			local lookVec, rightVec = getCameraLook()
			local moveDir = Vector3.new(0, 0, 0)
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then
				moveDir = moveDir + lookVec
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then
				moveDir = moveDir - lookVec
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then
				moveDir = moveDir - rightVec
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then
				moveDir = moveDir + rightVec
			end
			if moveDir.Magnitude == 0 and h.MoveDirection and h.MoveDirection.Magnitude > 0.05 then
				local flatLook = Vector3.new(lookVec.X, 0, lookVec.Z)
				local flatRight = Vector3.new(rightVec.X, 0, rightVec.Z)
				if flatLook.Magnitude > 0.01 and flatRight.Magnitude > 0.01 then
					moveDir = (lookVec * h.MoveDirection:Dot(flatLook.Unit)) + (rightVec * h.MoveDirection:Dot(flatRight.Unit))
				end
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
				moveDir = moveDir + Vector3.new(0, 1, 0)
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
				moveDir = moveDir - Vector3.new(0, 1, 0)
			end
			local frameDelta = dt or 0.016
			if moveDir.Magnitude > 0 then
				moveDir = moveDir.Unit
				local newPos = r.CFrame.Position + (moveDir * (speed * frameDelta))
				r.CFrame = CFrame.new(newPos, newPos + lookVec)
			else
				r.CFrame = CFrame.new(r.CFrame.Position, r.CFrame.Position + lookVec)
			end
		end

		local function renderFlightV2()
			if flyMode ~= "V2" or not flyEnabled() or not virtualPos then
				return
			end
			local _, _, r = getCharacterParts()
			if r then
				local lookVec = getCameraLook()
				r.CFrame = CFrame.new(virtualPos, virtualPos + lookVec)
			end
		end

		local function movementStepped()
			syncFlyMode()
			updateNoclipCollisions()
			stepFlightV2()
		end

		local function movementHeartbeat(dt)
			syncFlyMode()
			if flyMode == "V2" then
				heartbeatFlightV2(dt)
			elseif flyMode == "V1" then
				heartbeatFlightV1(dt)
			end
		end

		local function movementRender()
			syncFlyMode()
			renderFlightV2()
		end

		track(RunService.Stepped:Connect(movementStepped))
		track(RunService.Heartbeat:Connect(movementHeartbeat))
		track(RunService.RenderStepped:Connect(movementRender))

		RuntimeCleanups.movement = function()
			if flyMode == "V2" then
				stopFlightV2()
			elseif flyMode == "V1" then
				cleanupV1()
			end
			flyMode = "off"
			local _, hum, hrp = getCharacterParts()
			if hum then
				hum.PlatformStand = false
			end
			if hrp then
				cleanLegacyMovers(hrp)
			end
			virtualPos = nil
			flyChar = nil
			if animConn then
				pcall(function()
					animConn:Disconnect()
				end)
				animConn = nil
			end
			releaseCollisions()
		end
	end
	initMovementRuntime()
end


-- Shared Mod Detector detection table (used by Chams/ESP to skip detected mods).
RuntimeCleanups.modDetected = RuntimeCleanups.modDetected or {}
function RuntimeCleanups.isModDetected(player)
	return RuntimeCleanups.modDetected[player] == true
end

function RuntimeCleanups.settingProxy(module, defaults)
	return setmetatable({}, {
		__index = function(_, key)
			local setting = module and module.settingById and module.settingById[key]
			if setting ~= nil then
				return setting.value
			end
			return defaults and defaults[key]
		end,
	})
end

function RuntimeCleanups.moduleActive(module)
	return module ~= nil and module.active == true
end

-- Shared Friends List helper for harmful modules. Visuals keep their own filters.
local friendTokenCache = { raw = nil, tokens = {} }
local robloxFriendCache = {}
function RuntimeCleanups.parseFriendTokens()
	local module = ModuleByName["Friends List"]
	local raw = ""
	if module and module.settingById and module.settingById.friends then
		raw = tostring(module.settingById.friends.value or "")
	end
	if friendTokenCache.raw == raw then
		return friendTokenCache.tokens
	end
	local tokens = {}
	for piece in string.gmatch(raw, "[^,;\n]+") do
		local token = string.match(piece, "^%s*(.-)%s*$")
		token = string.lower(token)
		if string.sub(token, 1, 1) == "@" then
			token = string.sub(token, 2)
		end
		if token ~= "" then
			tokens[#tokens + 1] = token
		end
	end
	friendTokenCache.raw = raw
	friendTokenCache.tokens = tokens
	return tokens
end
function RuntimeCleanups.isFriendPlayer(player)
	if not player then
		return false
	end
	if player == LocalPlayer then
		return true
	end
	local module = ModuleByName["Friends List"]
	if module and module.active ~= true then
		return false
	end
	local tokens = RuntimeCleanups.parseFriendTokens()
	if #tokens > 0 then
		local okValues, values = pcall(function()
			return {
				string.lower(tostring(player.Name or "")),
				string.lower(tostring(player.DisplayName or "")),
				tostring(player.UserId or ""),
			}
		end)
		if okValues and type(values) == "table" then
			for _, token in ipairs(tokens) do
				for _, value in ipairs(values) do
					if value ~= "" and value == token then
						return true
					end
				end
			end
		end
	end
	if module and module.settingById and module.settingById.ignoreRobloxFriends and module.settingById.ignoreRobloxFriends.value == true and LocalPlayer then
		local userId = player.UserId
		if userId ~= nil then
			local cached = robloxFriendCache[userId]
			if cached == nil then
				local ok, result = pcall(function()
					return LocalPlayer:IsFriendsWith(userId) == true
				end)
				cached = ok and result == true
				robloxFriendCache[userId] = cached
			end
			if cached then
				return true
			end
		end
	end
	return false
end

function RuntimeCleanups.parseNameTokens(raw)
	local tokens = {}
	for piece in string.gmatch(tostring(raw or ""), "[^,;\n]+") do
		local token = string.match(piece, "^%s*(.-)%s*$")
		token = string.lower(token)
		if string.sub(token, 1, 1) == "@" then
			token = string.sub(token, 2)
		end
		if token ~= "" then
			tokens[#tokens + 1] = token
		end
	end
	return tokens
end
function RuntimeCleanups.matchesTokenList(mode, tokens, values)
	if #tokens == 0 then
		return true
	end
	local listed = false
	for _, token in ipairs(tokens) do
		for _, value in ipairs(values) do
			if value ~= "" and string.find(value, token, 1, true) then
				listed = true
				break
			end
		end
		if listed then
			break
		end
	end
	if mode == "Except Listed" then
		return not listed
	end
	return listed
end
function RuntimeCleanups.isSameTeam(player)
	if player == nil or player == LocalPlayer then
		return false
	end
	local ok, same = pcall(function()
		local myTeam = LocalPlayer and LocalPlayer.Team
		local theirTeam = player.Team
		return myTeam ~= nil and theirTeam ~= nil and myTeam == theirTeam
	end)
	return ok and same
end
function RuntimeCleanups.teamFilterPasses(mode, raw, player)
	local tokens = RuntimeCleanups.parseNameTokens(raw)
	if #tokens == 0 then
		return true
	end
	local values = {}
	local okTeam, team = pcall(function()
		return player.Team
	end)
	if okTeam and team then
		values[#values + 1] = string.lower(tostring(team.Name or ""))
		local okColor, teamColor = pcall(function()
			return player.TeamColor
		end)
		if okColor and teamColor then
			values[#values + 1] = string.lower(tostring(teamColor.Name or ""))
		end
	end
	return RuntimeCleanups.matchesTokenList(mode, tokens, values)
end

function RuntimeCleanups.notify(text, kind)
	if showToast then
		pcall(showToast, text)
	end
	if playSfx then
		pcall(playSfx, kind or "toast")
	end
end

function RuntimeCleanups.setModuleActive(module, active)
	if not module then
		return
	end
	module.active = active == true
	if refreshRow then
		pcall(refreshRow, module)
	end
	if refreshActiveModulesHud then
		pcall(refreshActiveModulesHud, true)
	end
	if saveState then
		pcall(saveState)
	end
end

-- RENDER: Knife & Crowbar ESP (PropESP), ported 1:1 from rose.lua.
do
	local function initPropEsp()
		local PropModule = ModuleByName["Knife & Crowbar ESP"]
		local propColors = {
			knife = Palette.Highlight,
			crowbar = Palette.Danger,
			IED = Palette.Lavender,
		}
		local active = false
		local folder = nil
		local highlights = {}
		local connections = {}
		local propsFolder = nil

		local function removeHighlight(part)
			local hl = highlights[part]
			if not hl then
				return
			end
			highlights[part] = nil
			pcall(function()
				hl:Destroy()
			end)
		end

		local function clearHighlights()
			local parts = {}
			for part in pairs(highlights) do
				parts[#parts + 1] = part
			end
			for _, part in ipairs(parts) do
				removeHighlight(part)
			end
		end

		local function addHighlight(part)
			if not active or not part or not folder then
				return
			end
			local partOk = false
			pcall(function()
				partOk = part:IsA("BasePart") or part:IsA("MeshPart")
			end)
			if not partOk then
				return
			end
			local color = propColors[part.Name]
			if not color then
				return
			end
			local existing = highlights[part]
			if existing and existing.Parent then
				return
			end
			local highlight = Instance.new("Highlight")
			highlight.Name = "Banana_PropHighlight"
			highlight.Adornee = part
			highlight.FillColor = color
			highlight.OutlineColor = color
			highlight.FillTransparency = 0.5
			highlight.OutlineTransparency = 0
			if Enum.HighlightDepthMode then
				highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			end
			highlight.Parent = folder
			highlights[part] = highlight
		end

		local function disconnectAll()
			for _, conn in ipairs(connections) do
				pcall(function()
					conn:Disconnect()
				end)
			end
			connections = {}
		end

		local function hookFolder(f)
			if not active or not f then
				return
			end
			propsFolder = f
			for _, child in ipairs(f:GetChildren()) do
				addHighlight(child)
			end
			local added = f.ChildAdded:Connect(function(child)
				if active then
					addHighlight(child)
				end
			end)
			table.insert(connections, added)
			if f.ChildRemoved then
				local removed = f.ChildRemoved:Connect(function(child)
					removeHighlight(child)
				end)
				table.insert(connections, removed)
			end
		end

		local function stop()
			if not active then
				return
			end
			active = false
			disconnectAll()
			clearHighlights()
			if folder then
				pcall(function()
					folder:Destroy()
				end)
				folder = nil
			end
			propsFolder = nil
		end

		local function start()
			if active then
				return
			end
			active = true
			local f = Instance.new("Folder")
			f.Name = "Banana_PropESP"
			f.Parent = screenGui
			folder = f
			local props = workspace:FindFirstChild("props")
			if props then
				hookFolder(props)
			else
				local conn = workspace.ChildAdded:Connect(function(child)
					if active and child and child.Name == "props" and not propsFolder then
						hookFolder(child)
					end
				end)
				table.insert(connections, conn)
			end
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(PropModule)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
		end)
		track(conn)

		RuntimeCleanups.propEsp = stop
	end
	initPropEsp()
end


-- RENDER: Fullbright + Block Wall Blur, ported from rose.lua.
do
	local function initLightingModules()
		local Lighting = game:GetService("Lighting")
		local FullModule = ModuleByName["Fullbright"]
		local WallBlurModule = ModuleByName["Block Wall Blur"]
		local S = RuntimeCleanups.settingProxy(FullModule, { FullbrightBrightness = 2 })
		local fullActive = false
		local originals = nil
		local appliedFullbright = nil
		local lastBrightness = nil

		local function capture()
			local values = {}
			for _, prop in ipairs({ "Brightness", "Ambient", "OutdoorAmbient", "ClockTime", "FogStart", "FogEnd", "GlobalShadows", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" }) do
				local ok, value = pcall(function()
					return Lighting[prop]
				end)
				if ok and value ~= nil then
					values[prop] = value
				end
			end
			return values
		end

		local function setProp(prop, value)
			if value == nil then
				return
			end
			pcall(function()
				Lighting[prop] = value
			end)
		end

		local function brightness()
			local value = tonumber(S.FullbrightBrightness) or 2
			return math.clamp(value, 1, 10)
		end

		local function setFullbright(on)
			if on then
				if not fullActive then
					originals = capture()
					fullActive = true
					local b = brightness()
					appliedFullbright = {
						Brightness = b,
						Ambient = Color3.fromRGB(255, 255, 255),
						OutdoorAmbient = Color3.fromRGB(255, 255, 255),
						ClockTime = 12,
						FogEnd = 100000,
						GlobalShadows = false,
						EnvironmentDiffuseScale = 1,
						EnvironmentSpecularScale = 1,
					}
					for prop, value in pairs(appliedFullbright) do
						setProp(prop, value)
					end
					lastBrightness = b
				end
				local b = brightness()
				if b ~= lastBrightness then
					lastBrightness = b
					if appliedFullbright then
						appliedFullbright.Brightness = b
					end
					setProp("Brightness", b)
				end
			elseif fullActive then
				fullActive = false
				lastBrightness = nil
				if originals then
					for prop, original in pairs(originals) do
						local ok, current = pcall(function()
							return Lighting[prop]
						end)
						local appliedValue = appliedFullbright and appliedFullbright[prop]
						if ok and (appliedValue == nil or current == appliedValue) then
							setProp(prop, original)
						end
					end
					originals = nil
					appliedFullbright = nil
				end
			end
		end

		local function forceWallBlurOff()
			local clipblur = Lighting:FindFirstChild("clipblur")
			if clipblur == nil then
				return
			end
			pcall(function()
				if clipblur.Enabled ~= false then
					clipblur.Enabled = false
				end
			end)
			pcall(function()
				if clipblur.Size ~= 0 then
					clipblur.Size = 0
				end
			end)
		end

		local conn = RunService.Heartbeat:Connect(function()
			setFullbright(RuntimeCleanups.moduleActive(FullModule))
			if RuntimeCleanups.moduleActive(WallBlurModule) then
				forceWallBlurOff()
			end
		end)
		track(conn)

		RuntimeCleanups.lighting = function()
			setFullbright(false)
		end
	end
	initLightingModules()
end



-- RENDER: overlay blockers, reversible toggle implementation.
do
	local function initOverlayBlockers()
		local Lighting = game:GetService("Lighting")
		local overlayDefs = {
			{ id = "flash", moduleName = "Block Flashbang", guiName = "flash" },
			{ id = "smoke", moduleName = "Block Smoke / Gas / CS", guiName = "smoke" },
			{ id = "ScreenEffects", moduleName = "Block Screen Effects (Static)", guiName = "ScreenEffects" },
			{ id = "ill", moduleName = "Block Illnesses", guiName = "ill" },
			{ id = "low", moduleName = "Block Low Health Overlay", guiName = "low" },
			{ id = "sudden", moduleName = "Block Sudden Death Overlay", guiName = "sudden" },
			{ id = "PGgun", moduleName = "Block PG Gun Overlay", guiName = "PGgun" },
			{ id = "nvgaway", moduleName = "Block NVG Fade", guiName = "nvgaway" },
			{ id = "adrenaline", moduleName = "Block Adrenaline Overlay", guiName = "adrenaline" },
			{ id = "hunger", moduleName = "Block Hunger Overlay", guiName = "hunger" },
		}
		local defById = {}
		for _, def in ipairs(overlayDefs) do
			defById[def.id] = def
		end
		local activeBlockers = {}
		local function getPlayerGui()
			local lp = LocalPlayer
			if not lp then
				return nil
			end
			return lp:FindFirstChild("PlayerGui") or lp.PlayerGui
		end
		local function captureLightingEffect(blocker, name)
			local effect = Lighting:FindFirstChild(name)
			if effect == nil then
				return nil
			end
			if blocker.effectOriginals[name] == nil then
				local original = {}
				local okE, enabled = pcall(function()
					return effect.Enabled
				end)
				if okE then
					original.enabled = enabled
				end
				local okS, size = pcall(function()
					return effect.Size
				end)
				if okS then
					original.size = size
				end
				blocker.effectOriginals[name] = original
			end
			return effect
		end
		local function clearBlurEffect(blocker, name)
			local blur = captureLightingEffect(blocker, name)
			if blur == nil then
				return
			end
			pcall(function()
				blur.Size = 0
			end)
		end
		local function restoreLightingEffects(blocker)
			-- Leave game lighting effects cleared; the game re-applies its own values.
			blocker.effectOriginals = {}
		end
		local function captureIllnessEffects(blocker)
			local names = { "cl", "bl", "mental" }
			for _, name in ipairs(names) do
				local effect = Lighting:FindFirstChild(name)
				if effect ~= nil and blocker.illOriginals[name] == nil then
					local orig = {}
					for _, prop in ipairs({ "Saturation", "Contrast", "Brightness", "TintColor", "Intensity", "Size" }) do
						local ok, value = pcall(function()
							return effect[prop]
						end)
						if ok and value ~= nil then
							orig[prop] = value
						end
					end
					blocker.illOriginals[name] = orig
				end
			end
		end
		local function neutralizeIllness(blocker)
			captureIllnessEffects(blocker)
			local cl = Lighting:FindFirstChild("cl")
			if cl ~= nil then
				pcall(function()
					cl.Saturation = 0
					cl.Contrast = 0
					cl.Brightness = 0
					cl.TintColor = Color3.fromRGB(255, 255, 255)
				end)
			end
			local bl = Lighting:FindFirstChild("bl")
			if bl ~= nil then
				pcall(function()
					bl.Intensity = 0
					bl.Size = 0
				end)
			end
			local mental = Lighting:FindFirstChild("mental")
			if mental ~= nil then
				pcall(function()
					mental.Size = 0
				end)
			end
		end
		local function restoreIllnessEffects(blocker)
			-- Do not write stale illness values back; keep lighting neutral.
			blocker.illOriginals = {}
		end
		local function neutralizeSmokeGui(blocker, gui)
			if blocker.guis[gui] == nil then
				local okEn, enabled = pcall(function()
					return gui.Enabled
				end)
				blocker.guis[gui] = { enabled = okEn and enabled == true }
			end
			local descendants = {}
			pcall(function()
				descendants = gui:GetDescendants()
			end)
			for _, desc in ipairs(descendants) do
				local okClass, className = pcall(function()
					return desc.ClassName
				end)
				if okClass and className == "LocalScript" then
					if blocker.smokeScripts[desc] == nil then
						local okDis, wasDisabled = pcall(function()
							return desc.Disabled
						end)
						blocker.smokeScripts[desc] = okDis and wasDisabled == true or false
					end
					pcall(function()
						desc.Disabled = true
					end)
				end
				local okGui, isGui = pcall(function()
					return desc:IsA("GuiObject")
				end)
				if okGui and isGui then
					if blocker.smokeGuis[desc] == nil then
						local okVis, vis = pcall(function()
							return desc.Visible
						end)
						local okTr, tr = pcall(function()
							return desc.Transparency
						end)
						blocker.smokeGuis[desc] = {
							visible = okVis and vis or true,
							transparency = okTr and tr or nil,
						}
					end
					pcall(function()
						desc.Visible = false
					end)
					local okName, descName = pcall(function()
						return desc.Name
					end)
					if okName and descName == "Frame" then
						pcall(function()
							desc.Transparency = 1
						end)
					end
				end
			end
			pcall(function()
				gui.Enabled = false
			end)
		end
		local function restoreBlockedGui(blocker, gui)
			local entry = blocker.guis[gui]
			if not (entry and type(entry) == "table" and entry.enabled ~= nil) then
				return
			end
			if gui.Name == "ill" then
				local char = LocalPlayer and LocalPlayer.Character
				local illness = char and char:FindFirstChild("illness")
				local value = illness and tostring(illness.Value or "") or ""
				if value == "" then
					pcall(function()
						gui.Enabled = false
					end)
					return
				end
			end
			pcall(function()
				gui.Enabled = entry.enabled
			end)
		end
		local function restoreSmokeGui(blocker, gui)
			-- Re-enable the game scripts, but keep the old frames hidden so a stale gas overlay does not pop back instantly.
			for desc, wasDisabled in pairs(blocker.smokeScripts) do
				if desc then
					pcall(function()
						if desc.Parent ~= nil then
							desc.Disabled = wasDisabled
						end
					end)
				end
			end
			blocker.smokeScripts = {}
			blocker.smokeGuis = {}
			restoreBlockedGui(blocker, gui)
		end
		local function ensureSmokeShell(playerGui)
			if not playerGui then
				return
			end
			local shell = nil
			for _, child in ipairs(playerGui:GetChildren()) do
				if child and child.Name == "smoke" then
					shell = child
					break
				end
			end
			if shell ~= nil then
				if shell:FindFirstChild("Frame") then
					return
				end
				pcall(function()
					local frame = Instance.new("Frame")
					frame.Name = "Frame"
					frame.BackgroundTransparency = 1
					frame.Visible = false
					frame.Size = UDim2.new(1, 0, 1, 0)
					frame.Parent = shell
				end)
				return
			end
			pcall(function()
				local gui = Instance.new("ScreenGui")
				gui.Name = "smoke"
				gui.Enabled = false
				gui.ResetOnSpawn = true
				local frame = Instance.new("Frame")
				frame.Name = "Frame"
				frame.BackgroundTransparency = 1
				frame.Visible = false
				frame.Size = UDim2.new(1, 0, 1, 0)
				frame.Parent = gui
				gui.Parent = playerGui
			end)
		end
		local function handleOverlay(blocker, id, gui, guiName)
			if not gui or gui.Name ~= guiName then
				return
			end
			if id == "smoke" then
				neutralizeSmokeGui(blocker, gui)
				clearBlurEffect(blocker, "supblur")
				return
			end
			if blocker.guis[gui] == nil then
				local okEn, enabled = pcall(function()
					return gui.Enabled
				end)
				blocker.guis[gui] = { enabled = okEn and enabled == true }
			end
			pcall(function()
				gui.Enabled = false
			end)
			if id == "flash" then
				clearBlurEffect(blocker, "supblur")
			elseif id == "ill" then
				neutralizeIllness(blocker)
			end
		end
		local function blockOverlay(id)
			if activeBlockers[id] then
				return
			end
			local def = defById[id]
			if not def then
				return
			end
			local guiName = def.guiName
			local blocker = { connections = {}, guis = {}, smokeScripts = {}, smokeGuis = {}, effectOriginals = {}, illOriginals = {} }
			activeBlockers[id] = blocker
			local function scrubExisting()
				local playerGui = getPlayerGui()
				if not playerGui then
					return
				end
				local matches = {}
				for _, child in ipairs(playerGui:GetChildren()) do
					if child.Name == guiName then
						matches[#matches + 1] = child
					end
				end
				for _, child in ipairs(matches) do
					handleOverlay(blocker, id, child, guiName)
				end
			end
			local function hookPlayerGui(playerGui)
				if not playerGui then
					return
				end
				local conn = playerGui.ChildAdded:Connect(function(child)
					if child and child.Name == guiName then
						handleOverlay(blocker, id, child, guiName)
					end
				end)
				table.insert(blocker.connections, conn)
			end
			local playerGui = getPlayerGui()
			hookPlayerGui(playerGui)
			scrubExisting()
			if guiName == "smoke" and playerGui then
				ensureSmokeShell(playerGui)
			end
			if not playerGui and LocalPlayer and LocalPlayer.ChildAdded then
				local waitConn
				waitConn = LocalPlayer.ChildAdded:Connect(function(child)
					if child.Name == "PlayerGui" then
						hookPlayerGui(child)
						scrubExisting()
						if guiName == "smoke" then
							ensureSmokeShell(child)
						end
						if waitConn then
							waitConn:Disconnect()
							waitConn = nil
						end
					end
				end)
				table.insert(blocker.connections, waitConn)
			end
			blocker.hookPlayerGui = hookPlayerGui
		end
		local function unblockOverlay(id)
			local blocker = activeBlockers[id]
			if not blocker then
				return
			end
			activeBlockers[id] = nil
			for _, conn in ipairs(blocker.connections) do
				pcall(function()
					conn:Disconnect()
				end)
			end
			blocker.connections = {}
			if id == "smoke" then
				for gui in pairs(blocker.guis) do
					if gui and gui.Parent ~= nil then
						restoreSmokeGui(blocker, gui)
					end
				end
			else
				for gui in pairs(blocker.guis) do
					if gui and gui.Parent ~= nil then
						restoreBlockedGui(blocker, gui)
					end
				end
			end
			restoreLightingEffects(blocker)
			if id == "ill" then
				restoreIllnessEffects(blocker)
			end
		end
		local states = {}
		for _, def in ipairs(overlayDefs) do
			states[def.id] = false
		end
		local conn = RunService.Heartbeat:Connect(function()
			for _, def in ipairs(overlayDefs) do
				local module = ModuleByName[def.moduleName]
				local want = RuntimeCleanups.moduleActive(module)
				if want ~= states[def.id] then
					states[def.id] = want
					if want then
						blockOverlay(def.id)
					else
						unblockOverlay(def.id)
					end
				end
			end
		end)
		track(conn)
		RuntimeCleanups.overlayBlockers = function()
			local ids = {}
			for id in pairs(activeBlockers) do
				ids[#ids + 1] = id
			end
			for _, id in ipairs(ids) do
				unblockOverlay(id)
			end
		end
	end
	initOverlayBlockers()
end

-- MISC: Instant Prompts, ported 1:1 from rose.lua.
do
	local function initInstantPrompts()
		local module = ModuleByName["Instant Prompts"]
		local ProximityPromptService = nil
		pcall(function()
			ProximityPromptService = game:GetService("ProximityPromptService")
		end)
		local token = 0
		local conns = {}
		local origHold = setmetatable({}, { __mode = "k" })
		local recent = setmetatable({}, { __mode = "k" })
		local savedByPath = {}
		local active = false
		local pathSeparator = string.char(31)

		local function promptPath(prompt)
			local parts = {}
			local current = prompt
			local depth = 0
			while current ~= nil and current ~= game and depth < 32 do
				local okName, name = pcall(function()
					return current.Name
				end)
				if not okName or type(name) ~= "string" then
					break
				end
				table.insert(parts, 1, name)
				if current == workspace then
					break
				end
				current = current.Parent
				depth += 1
			end
			return table.concat(parts, pathSeparator)
		end

		local function applyPrompt(prompt)
			if not active or not prompt or not prompt.Parent or prompt.ClassName ~= "ProximityPrompt" then
				return
			end
			if origHold[prompt] == nil then
				local original = prompt.HoldDuration
				origHold[prompt] = original
				local path = promptPath(prompt)
				if path ~= "" and savedByPath[path] == nil and type(original) == "number" then
					savedByPath[path] = original
				end
			end
			if prompt.HoldDuration ~= 0 then
				prompt.HoldDuration = 0
			end
		end

		local function stop()
			if not active then
				return
			end
			active = false
			token += 1
			for _, conn in ipairs(conns) do
				pcall(function()
					conn:Disconnect()
				end)
			end
			conns = {}
			for prompt, original in pairs(origHold) do
				if prompt then
					pcall(function()
						prompt.HoldDuration = original
					end)
				end
			end
			local function restoreByPath()
				local stack = {}
				local okChildren, rootChildren = pcall(function()
					return workspace:GetChildren()
				end)
				if okChildren and type(rootChildren) == "table" then
					for _, child in ipairs(rootChildren) do
						stack[#stack + 1] = child
					end
				end
				local steps = 0
				while #stack > 0 and steps < 4000 do
					local node = stack[#stack]
					stack[#stack] = nil
					steps += 1
					if node then
						if node.ClassName == "ProximityPrompt" then
							local path = promptPath(node)
							local original = savedByPath[path]
							if type(original) == "number" and original ~= 0 and node.HoldDuration == 0 then
								pcall(function()
									node.HoldDuration = original
								end)
							end
						else
							local okNext, children = pcall(function()
								return node:GetChildren()
							end)
							if okNext and type(children) == "table" then
								for _, child in ipairs(children) do
									stack[#stack + 1] = child
								end
							end
						end
					end
				end
			end
			pcall(restoreByPath)
			task.delay(0.5, function()
				if not Unloaded and not active then
					pcall(restoreByPath)
				end
			end)
			task.delay(1.5, function()
				if not Unloaded and not active then
					pcall(restoreByPath)
				end
			end)
			recent = setmetatable({}, { __mode = "k" })
		end

		local function restoreTouched()
			for prompt, original in pairs(origHold) do
				if prompt and original ~= nil and prompt.Parent ~= nil and original ~= 0 then
					pcall(function()
						if prompt.HoldDuration == 0 then
							prompt.HoldDuration = original
						end
					end)
				end
			end
		end

		local function start()
			if active then
				return
			end
			stop()
			active = true
			local myToken = token + 1
			token = myToken
			if ProximityPromptService then
				pcall(function()
					table.insert(conns, ProximityPromptService.PromptShown:Connect(function(prompt)
						if active and token == myToken then
							applyPrompt(prompt)
						end
					end))
				end)
				pcall(function()
					table.insert(conns, ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
						if not (active and token == myToken) then
							return
						end
						applyPrompt(prompt)
						local fire = fireproximityprompt
						if type(fire) ~= "function" and typeof(getgenv) == "function" then
							local ok, env = pcall(getgenv)
							if ok and type(env) == "table" and type(env.fireproximityprompt) == "function" then
								fire = env.fireproximityprompt
							end
						end
						if type(fire) == "function" and prompt and prompt.Parent then
							local now = os.clock()
							local last = recent[prompt]
							if not last or (now - last) > 0.15 then
								recent[prompt] = now
								pcall(fire, prompt)
							end
						end
					end))
				end)
			end
			if workspace then
				table.insert(conns, workspace.DescendantAdded:Connect(function(desc)
					if desc.ClassName == "ProximityPrompt" and active and token == myToken then
						applyPrompt(desc)
					end
				end))
			end
			task.spawn(function()
				local stack = workspace:GetChildren()
				local sp = #stack
				local steps = 0
				local sliceStart = os.clock()
				while sp > 0 do
					if not active or token ~= myToken or Unloaded then
						return
					end
					local node = stack[sp]
					stack[sp] = nil
					sp = sp - 1
					if node and node.Parent and not node:IsA("Terrain") then
						if node.ClassName == "ProximityPrompt" then
							applyPrompt(node)
						else
							local children = node:GetChildren()
							for index = 1, #children do
								sp = sp + 1
								stack[sp] = children[index]
							end
						end
					end
					steps = steps + 1
					if steps % 128 == 0 and (os.clock() - sliceStart) >= 0.0015 then
						RunService.Heartbeat:Wait()
						sliceStart = os.clock()
					end
				end
			end)
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
			if not want and next(origHold) ~= nil then
				restoreTouched()
			end
		end)
		track(conn)
		local offDescConn = workspace.DescendantAdded:Connect(function(desc)
			if active then
				return
			end
			if desc.ClassName ~= "ProximityPrompt" then
				return
			end
			local path = promptPath(desc)
			local original = savedByPath[path]
			if type(original) == "number" and original ~= 0 then
				task.defer(function()
					if desc.Parent ~= nil and not active and desc.HoldDuration == 0 then
						pcall(function()
							desc.HoldDuration = original
						end)
					end
				end)
			end
		end)
		track(offDescConn)
		RuntimeCleanups.instantPrompts = function()
			stop()
			restoreTouched()
			origHold = setmetatable({}, { __mode = "k" })
		end
	end
	initInstantPrompts()
end

-- WORLD: Give BTools, ported 1:1 from rose.lua (client-side HopperBins).
do
	local function initGiveBTools()
		local module = ModuleByName["Give BTools"]
		local issued = {}
		local active = false
		local missingNotified = false

		local function getBackpack()
			local ok, backpack = pcall(function()
				return LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:FindFirstChild("Backpack")
			end)
			if ok then
				return backpack
			end
			return nil
		end

		local function removeIssued()
			for index = #issued, 1, -1 do
				local tool = issued[index]
				issued[index] = nil
				if tool then
					pcall(function()
						tool:Destroy()
					end)
				end
			end
		end

		local function pruneIssued(backpack, character)
			for index = #issued, 1, -1 do
				local tool = issued[index]
				local keep = false
				if tool ~= nil then
					local okParent, parent = pcall(function()
						return tool.Parent
					end)
					if okParent and parent ~= nil and (parent == backpack or (character ~= nil and parent == character)) then
						keep = true
					end
				end
				if not keep then
					if tool ~= nil then
						pcall(function()
							tool:Destroy()
						end)
					end
					table.remove(issued, index)
				end
			end
		end

		local function ensureBins()
			if not active or Unloaded then
				return
			end
			local backpack = getBackpack()
			if not backpack then
				if not missingNotified then
					missingNotified = true
					RuntimeCleanups.notify("Give BTools: Inventory unavailable.")
				end
				return
			end
			missingNotified = false
			local character = LocalPlayer.Character
			pruneIssued(backpack, character)
			local existingTypes = {}
			for _, tool in ipairs(issued) do
				local okType, binType = pcall(function()
					return tool.BinType
				end)
				if okType and type(binType) == "number" then
					existingTypes[binType] = true
				else
					local okNum, num = pcall(function()
						return tonumber(binType and binType.Value) or tonumber(tostring(binType):match("(%d+)$"))
					end)
					if okNum and num then
						existingTypes[num] = true
					end
				end
			end
			for binType = 1, 4 do
				if not existingTypes[binType] then
					local ok, tool = pcall(function()
						return Instance.new("HopperBin")
					end)
					if ok and tool ~= nil then
						pcall(function()
							tool.BinType = binType
						end)
						issued[#issued + 1] = tool
						pcall(function()
							tool.Parent = backpack
						end)
					end
				end
			end
		end

		local function stop()
			if not active then
				return
			end
			active = false
			removeIssued()
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want then
				active = true
				ensureBins()
			elseif active then
				stop()
			end
		end)
		track(conn)
		RuntimeCleanups.giveBTools = stop
	end
	initGiveBTools()
end


-- RENDER: Chams, ported 1:1 from rose.lua.
do
	local function initChams()
		local module = ModuleByName["Chams"]
		local S = RuntimeCleanups.settingProxy(module, { ChamsColor = "Team Color" })
		local chamsByPlayer = {}
		local chamsActive = false

		local function releaseChams(player)
			local highlight = chamsByPlayer[player]
			if highlight then
				chamsByPlayer[player] = nil
				pcall(function()
					highlight:Destroy()
				end)
			end
		end

		local function clearChams()
			for player in pairs(chamsByPlayer) do
				releaseChams(player)
			end
			chamsActive = false
		end

		local function chamsColorFor(player)
			local option = S.ChamsColor
			if option == "Red" then
				return Color3.fromRGB(218, 38, 38)
			elseif option == "Green" then
				return Color3.fromRGB(38, 218, 38)
			elseif option == "Blue" then
				return Color3.fromRGB(38, 38, 218)
			elseif option == "Yellow" then
				return Color3.fromRGB(244, 196, 48)
			elseif option == "Cyan" then
				return Color3.fromRGB(38, 218, 218)
			elseif option == "White" then
				return Color3.fromRGB(255, 255, 255)
			end
			local team = player.Team
			if team and team.TeamColor then
				return team.TeamColor.Color
			end
			return Color3.fromRGB(218, 38, 38)
		end

		local function updateChams()
			if Unloaded then
				return
			end
			if RuntimeCleanups.moduleActive(module) then
				chamsActive = true
				local activePlayers = Players:GetPlayers()
				local activeSet = {}
				local isModDetected = RuntimeCleanups.isModDetected or function()
					return false
				end
				for _, p in ipairs(activePlayers) do
					activeSet[p] = true
					local char = p.Character
					local highlight = chamsByPlayer[p]
					if highlight and (not char or highlight.Parent ~= char) then
						releaseChams(p)
						highlight = nil
					end
					if p ~= LocalPlayer then
						if isModDetected(p) then
							if highlight then
								releaseChams(p)
								highlight = nil
							end
						elseif char then
							local color = chamsColorFor(p)
							if not highlight then
								highlight = Instance.new("Highlight")
								highlight.Name = "BananaChams"
								highlight.FillTransparency = 0.5
								highlight.OutlineColor = Color3.new(1, 1, 1)
								highlight.Parent = char
								chamsByPlayer[p] = highlight
							end
							if highlight.FillColor ~= color then
								highlight.FillColor = color
							end
						end
					elseif highlight then
						releaseChams(p)
					end
				end
				for p in pairs(chamsByPlayer) do
					if not activeSet[p] then
						releaseChams(p)
					end
				end
			elseif chamsActive then
				clearChams()
			end
		end

		local conn = RunService.Heartbeat:Connect(updateChams)
		track(conn)
		RuntimeCleanups.chams = clearChams
	end
	initChams()
end


-- MISC: VC Booster, ported 1:1 from rose.lua (Banana text selection instead of multi dropdown).
do
	local function initVCBooster()
		local module = ModuleByName["VC Booster"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, { VCBoosterGainX10 = 30, VCPlayers = "" })
		local statusSetting = module.settingById.vcStatus
		local playersSetting = module.settingById.VCPlayers
		local boostAllSetting = module.settingById.vcBoostAll
		local clearSetting = module.settingById.vcClear
		local boostedPlayers = {}
		local selectedUserIds = {}
		local lastSelectionText = nil
		local active = false

		local function gain()
			return math.clamp((tonumber(S.VCBoosterGainX10) or 30) / 10, 0.1, 3.0)
		end

		local function cleanupPlayerBoost(uid)
			local entry = boostedPlayers[uid]
			if not entry then
				return
			end
			if entry.mode == "audio" then
				pcall(function()
					if entry.input and entry.input.Parent then
						entry.input.Volume = entry.origVol or 1
					end
				end)
				pcall(function()
					if entry.folder and entry.folder.Parent then
						entry.folder:Destroy()
					end
				end)
			elseif entry.mode == "playback" then
				pcall(function()
					if entry.plr and entry.plr.Parent then
						entry.plr.VoiceChatVolume = entry.origVol or 1
					end
				end)
			end
			boostedPlayers[uid] = nil
		end

		local function cleanupAll()
			local uids = {}
			for uid in pairs(boostedPlayers) do
				uids[#uids + 1] = uid
			end
			for _, uid in ipairs(uids) do
				cleanupPlayerBoost(uid)
			end
		end

		local function findAudioInput(plr)
			if not plr then
				return nil
			end
			local ok, found = pcall(function()
				return plr:FindFirstChildWhichIsA("AudioDeviceInput", true)
			end)
			if ok and found then
				return found
			end
			local char = plr.Character
			if char then
				ok, found = pcall(function()
					return char:FindFirstChildWhichIsA("AudioDeviceInput", true)
				end)
				if ok and found then
					return found
				end
			end
			return nil
		end

		local function applyBoostToPlayer(plr)
			if not plr or plr == LocalPlayer then
				return false
			end
			local uid = plr.UserId
			local g = gain()
			local input = findAudioInput(plr)
			if input then
				local existing = boostedPlayers[uid]
				if existing and existing.mode == "audio" and existing.input == input and existing.folder and existing.folder.Parent then
					pcall(function()
						input.Volume = g
						if existing.fader then
							existing.fader.Volume = g
						end
					end)
					return true
				end
				cleanupPlayerBoost(uid)
				local origVol = input.Volume
				local setOk = pcall(function()
					input.Volume = g
				end)
				if not setOk then
					return false
				end
				local pg = (LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")) or workspace
				local folder = Instance.new("Folder")
				folder.Name = "Banana_VCBoost_" .. tostring(uid)
				local fader = Instance.new("AudioFader")
				fader.Volume = g
				fader.Parent = folder
				local out = Instance.new("AudioDeviceOutput")
				out.Player = LocalPlayer
				out.Parent = folder
				local w1 = Instance.new("Wire")
				w1.SourceInstance = input
				w1.TargetInstance = fader
				w1.Parent = folder
				local w2 = Instance.new("Wire")
				w2.SourceInstance = fader
				w2.TargetInstance = out
				w2.Parent = folder
				folder.Parent = pg
				boostedPlayers[uid] = { mode = "audio", plr = plr, input = input, fader = fader, folder = folder, origVol = origVol }
				return true
			end
			local okRead, origPlay = pcall(function()
				return plr.VoiceChatVolume
			end)
			if okRead and type(origPlay) == "number" then
				local targetVol = math.clamp(math.round(g * 10), 1, 30)
				local okSet = pcall(function()
					plr.VoiceChatVolume = targetVol
				end)
				if okSet then
					local existing = boostedPlayers[uid]
					if not existing or existing.mode ~= "playback" then
						cleanupPlayerBoost(uid)
						boostedPlayers[uid] = { mode = "playback", plr = plr, origVol = origPlay }
					end
					return true
				end
			end
			return false
		end

		local function parseSelection()
			local chosen = {}
			local text = tostring(S.VCPlayers or "")
			local tokens = {}
			for raw in string.gmatch(text, "[^,;\\n]+") do
				local token = string.match(raw, "^%s*(.-)%s*$")
				token = string.lower(token)
				if token ~= "" then
					if string.sub(token, 1, 1) == "@" then
						token = string.sub(token, 2)
					end
					tokens[#tokens + 1] = token
				end
			end
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer then
					local idText = tostring(p.UserId or "")
					local name = string.lower(tostring(p.Name or ""))
					local display = string.lower(tostring(p.DisplayName or ""))
					for _, token in ipairs(tokens) do
						if token == idText or token == name or (display ~= "" and token == display) then
							chosen[p.UserId] = true
							break
						end
					end
				end
			end
			return chosen
		end

		local function selectedCount()
			local count = 0
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and selectedUserIds[p.UserId] then
					count += 1
				end
			end
			return count
		end

		local function updateStatus()
			local text = "Boosted Targets: " .. tostring(selectedCount()) .. " selected"
			if statusSetting then
				statusSetting.text = text
				if statusSetting.ui and statusSetting.ui.label then
					statusSetting.ui.label.Text = text
				end
			end
		end

		local function syncAllBoosts()
			if not active then
				cleanupAll()
				return
			end
			local g = gain()
			local targetVol = math.clamp(math.round(g * 10), 1, 30)
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer then
					local uid = p.UserId
					if selectedUserIds[uid] then
						local ok = applyBoostToPlayer(p)
						if ok and boostedPlayers[uid] and boostedPlayers[uid].mode == "playback" then
							pcall(function()
								p.VoiceChatVolume = targetVol
							end)
						end
					elseif boostedPlayers[uid] then
						cleanupPlayerBoost(uid)
					end
				end
			end
			updateStatus()
		end

		if boostAllSetting then
			boostAllSetting.onClick = function()
				local names = {}
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= LocalPlayer then
						names[#names + 1] = "@" .. tostring(p.Name or p.DisplayName or "")
					end
				end
				if playersSetting then
					playersSetting.value = table.concat(names, ", ")
					refreshSetting(playersSetting)
				end
				lastSelectionText = nil
				saveState()
			end
		end
		if clearSetting then
			clearSetting.onClick = function()
				if playersSetting then
					playersSetting.value = ""
					refreshSetting(playersSetting)
				end
				lastSelectionText = nil
				saveState()
			end
		end

		local function stop()
			if not active then
				return
			end
			active = false
			cleanupAll()
			updateStatus()
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want ~= active then
				if want then
					active = true
					RuntimeCleanups.notify("VC Booster active. Select players to boost.")
				else
					stop()
				end
			end
			if active then
				local text = tostring(S.VCPlayers or "")
				if text ~= lastSelectionText then
					lastSelectionText = text
					selectedUserIds = parseSelection()
				end
				syncAllBoosts()
			end
		end)
		track(conn)

		RuntimeCleanups.vcBooster = function()
			active = false
			cleanupAll()
		end
	end
	initVCBooster()
end


-- RENDER: ESP, ported 1:1 from rose.lua ("Razors ESP").
do
	local function initEsp()
		local module = ModuleByName["ESP"]
		if not module then
			return
		end
		local defaults = {
			ESPBoxes = true,
			ESPTransparency = 80,
			ESPColor = "Red",
			ESPBoxStyle = "Full",
			ESPTracers = false,
			TracerOrigin = "Bottom",
			ESPNames = false,
			ESPNameFormat = "Both (Display & User)",
			ESPKeepRobloxNames = false,
			ESPHealth = false,
			ESPDistances = false,
			SkeletonESP = false,
			LineOfSight = false,
			LineOfSightTeamCheck = false,
			LineOfSightFriendCheck = false,
			LineOfSightLength = 30,
			OutOfViewIndicators = false,
			OutOfViewFilled = true,
			OutOfViewTeamCheck = false,
			OutOfViewIndicatorRadius = 200,
			OutOfViewMaxDistance = 300,
			OutOfViewSize = 10,
			ESPDistanceColor = false,
			ESPTeamCheck = false,
			ESPIgnoreFriends = false,
		}
		local S = RuntimeCleanups.settingProxy(module, defaults)
		local active = false
		local conn = nil
		local pools = {}
		local friendCache = {}
		local origDisplayDistTypes = setmetatable({}, { __mode = "k" })

		local espBonesR15 = {
			{ { "Head", nil }, { "UpperTorso", "NeckAttachment" } },
			{ { "UpperTorso", "NeckAttachment" }, { "UpperTorso", "WaistAttachment" } },
			{ { "UpperTorso", "NeckAttachment" }, { "UpperTorso", "LeftShoulderAttachment" } },
			{ { "UpperTorso", "LeftShoulderAttachment" }, { "LeftUpperArm", "LeftElbowAttachment" } },
			{ { "LeftUpperArm", "LeftElbowAttachment" }, { "LeftLowerArm", "LeftWristAttachment" } },
			{ { "LeftLowerArm", "LeftWristAttachment" }, { "LeftHand", nil } },
			{ { "UpperTorso", "NeckAttachment" }, { "UpperTorso", "RightShoulderAttachment" } },
			{ { "UpperTorso", "RightShoulderAttachment" }, { "RightUpperArm", "RightElbowAttachment" } },
			{ { "RightUpperArm", "RightElbowAttachment" }, { "RightLowerArm", "RightWristAttachment" } },
			{ { "RightLowerArm", "RightWristAttachment" }, { "RightHand", nil } },
			{ { "UpperTorso", "WaistAttachment" }, { "LowerTorso", "WaistAttachment" } },
			{ { "LowerTorso", "WaistAttachment" }, { "LowerTorso", "LeftHipAttachment" } },
			{ { "LowerTorso", "LeftHipAttachment" }, { "LeftUpperLeg", "LeftKneeAttachment" } },
			{ { "LeftUpperLeg", "LeftKneeAttachment" }, { "LeftLowerLeg", "LeftAnkleAttachment" } },
			{ { "LeftLowerLeg", "LeftAnkleAttachment" }, { "LeftFoot", nil } },
			{ { "LowerTorso", "WaistAttachment" }, { "LowerTorso", "RightHipAttachment" } },
			{ { "LowerTorso", "RightHipAttachment" }, { "RightUpperLeg", "RightKneeAttachment" } },
			{ { "RightUpperLeg", "RightKneeAttachment" }, { "RightLowerLeg", "RightAnkleAttachment" } },
			{ { "RightLowerLeg", "RightAnkleAttachment" }, { "RightFoot", nil } },
		}
		local espBonesR6 = {
			{ { "Head", nil }, { "Torso", "NeckAttachment" } },
			{ { "Torso", "NeckAttachment" }, { "Left Arm", nil } },
			{ { "Torso", "NeckAttachment" }, { "Right Arm", nil } },
			{ { "Torso", "NeckAttachment" }, { "Left Leg", nil } },
			{ { "Torso", "NeckAttachment" }, { "Right Leg", nil } },
		}
		local rigAttachments = {
			NeckAttachment = "NeckRigAttachment",
			WaistAttachment = "WaistRigAttachment",
			LeftShoulderAttachment = "LeftShoulderRigAttachment",
			LeftElbowAttachment = "LeftElbowRigAttachment",
			LeftWristAttachment = "LeftWristRigAttachment",
			RightShoulderAttachment = "RightShoulderRigAttachment",
			RightElbowAttachment = "RightElbowRigAttachment",
			RightWristAttachment = "RightWristRigAttachment",
			LeftHipAttachment = "LeftHipRigAttachment",
			LeftKneeAttachment = "LeftKneeRigAttachment",
			LeftAnkleAttachment = "LeftAnkleRigAttachment",
			RightHipAttachment = "RightHipRigAttachment",
			RightKneeAttachment = "RightKneeRigAttachment",
			RightAnkleAttachment = "RightAnkleRigAttachment",
		}
		local espColorMapping = {
			["Red"] = Color3.fromRGB(220, 40, 40),
			["Green"] = Color3.fromRGB(55, 200, 80),
			["Blue"] = Color3.fromRGB(40, 120, 220),
			["Yellow"] = Color3.fromRGB(244, 196, 48),
			["Cyan"] = Color3.fromRGB(45, 200, 220),
			["White"] = Color3.fromRGB(255, 255, 255),
		}
		local customStyles = { ["Split diamond"] = true, ["Focus"] = true, ["Side rails"] = true, ["Chevron"] = true }

		local function hasDrawingApi()
			return type(Drawing) == "table" and type(Drawing.new) == "function"
		end
		local function newDrawing(dtype)
			if not hasDrawingApi() then
				return nil
			end
			local ok, d = pcall(Drawing.new, dtype)
			if ok and d then
				return d
			end
			return nil
		end
		local function isValidDrawing(d)
			if not d then
				return false
			end
			return pcall(function()
				local _ = d.Visible
			end)
		end
		local function safeHide(d)
			if not d then
				return
			end
			pcall(function()
				if d.Visible then
					d.Visible = false
				end
			end)
		end
		local function safeRemove(d)
			if not d then
				return
			end
			pcall(function()
				if d.Visible then
					d.Visible = false
				end
				if d.Remove then
					d:Remove()
				elseif d.Destroy then
					d:Destroy()
				end
			end)
		end

		local function createPool()
			return {
				boxOutline = newDrawing("Square"),
				boxFill = newDrawing("Square"),
				tracer = newDrawing("Line"),
				nameTag = newDrawing("Text"),
				healthText = newDrawing("Text"),
				distText = newDrawing("Text"),
				healthBarOutline = newDrawing("Square"),
				healthBarFill = newDrawing("Square"),
				skeleton = {},
				corners = {},
				lines3D = {},
				losLine = newDrawing("Line"),
				indicator = newDrawing("Triangle"),
			}
		end
		local function hidePool(pool)
			if not pool then
				return
			end
			safeHide(pool.boxOutline)
			safeHide(pool.boxFill)
			safeHide(pool.tracer)
			safeHide(pool.nameTag)
			safeHide(pool.healthText)
			safeHide(pool.distText)
			safeHide(pool.healthBarOutline)
			safeHide(pool.healthBarFill)
			safeHide(pool.losLine)
			safeHide(pool.indicator)
			for _, line in ipairs(pool.skeleton or {}) do
				safeHide(line)
			end
			for _, line in ipairs(pool.corners or {}) do
				safeHide(line)
			end
			for _, line in ipairs(pool.lines3D or {}) do
				safeHide(line)
			end
		end
		local function destroyPool(playerKey)
			local pool = pools[playerKey]
			if not pool then
				return
			end
			pools[playerKey] = nil
			safeRemove(pool.boxOutline)
			safeRemove(pool.boxFill)
			safeRemove(pool.tracer)
			safeRemove(pool.nameTag)
			safeRemove(pool.healthText)
			safeRemove(pool.distText)
			safeRemove(pool.healthBarOutline)
			safeRemove(pool.healthBarFill)
			safeRemove(pool.losLine)
			safeRemove(pool.indicator)
			for _, line in ipairs(pool.skeleton or {}) do
				safeRemove(line)
			end
			for _, line in ipairs(pool.corners or {}) do
				safeRemove(line)
			end
			for _, line in ipairs(pool.lines3D or {}) do
				safeRemove(line)
			end
		end
		local function destroyAllPools()
			local keys = {}
			for player in pairs(pools) do
				keys[#keys + 1] = player
			end
			for _, player in ipairs(keys) do
				pcall(destroyPool, player)
			end
			pools = {}
		end
		local function isFriend(userId)
			if userId == nil then
				return false
			end
			local cached = friendCache[userId]
			if cached ~= nil then
				return cached
			end
			local isFriendValue = false
			pcall(function()
				isFriendValue = LocalPlayer:IsFriendsWith(userId) == true
			end)
			friendCache[userId] = isFriendValue
			return isFriendValue
		end
		local function getBoundingBox(char)
			if not char then
				return nil
			end
			local hrp = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart or char:FindFirstChild("Torso")
			if not hrp then
				return nil
			end
			local cam = workspace.CurrentCamera
			if not cam then
				return nil
			end
			local hrPos = hrp.Position
			local topSp = cam:WorldToViewportPoint(hrPos + Vector3.new(0, 3, 0))
			if topSp.Z <= 0 then
				return nil
			end
			local botSp = cam:WorldToViewportPoint(hrPos - Vector3.new(0, 3.5, 0))
			local height = math.abs(topSp.Y - botSp.Y)
			local width = height * 0.6
			return { Vector2.new(topSp.X - width / 2, topSp.Y), Vector2.new(topSp.X + width / 2, botSp.Y) }
		end
		local function getNodePosition(char, node)
			if not char or not char.Parent or not char:IsDescendantOf(workspace) then
				return nil
			end
			local partName, attachmentName = node[1], node[2]
			local part = char:FindFirstChild(partName)
			if not part or not part:IsDescendantOf(char) or not part:IsDescendantOf(workspace) then
				return nil
			end
			if attachmentName then
				local attach = part:FindFirstChild(attachmentName)
				if not attach then
					local rigName = rigAttachments[attachmentName]
					if rigName then
						attach = part:FindFirstChild(rigName)
					end
				end
				if attach and attach:IsA("Attachment") then
					return attach.WorldPosition
				end
			end
			return part.Position
		end
		local function paintStroke(stroke, a, b, color, width)
			if not stroke then
				return
			end
			stroke.From, stroke.To = a, b
			stroke.Color, stroke.Thickness = color, width or 1.5
			stroke.Transparency, stroke.Visible = 1, true
		end
		local function drawCustomFrame(style, x, y, w, h, color, lines)
			local right, bottom = x + w, y + h
			local cx, cy = x + w / 2, y + h / 2
			local d = math.min(w * 0.18, h * 0.12, 15)
			local function line(i, ax, ay, bx, by, weight)
				paintStroke(lines[i], Vector2.new(ax, ay), Vector2.new(bx, by), color, weight or 1.5)
			end
			if style == "Split diamond" then
				for i = 0, 3 do
					local sx, sy = i % 2 == 0 and -1 or 1, i < 2 and -1 or 1
					local dx, dy = sx * w / 2, sy * h / 2
					line(i * 2 + 1, cx, cy + dy, cx + dx * 0.38, cy + dy * 0.62, 2)
					line(i * 2 + 2, cx + dx * 0.62, cy + dy * 0.38, cx + dx, cy)
				end
			elseif style == "Focus" then
				line(1, cx - d, y, cx + d, y, 2)
				line(2, cx - d, bottom, cx + d, bottom, 2)
				line(3, x, cy - d, x, cy + d, 2)
				line(4, right, cy - d, right, cy + d, 2)
				line(5, x, y + d, x + d, y)
				line(6, right - d, y, right, y + d)
				line(7, right, bottom - d, right - d, bottom)
				line(8, x + d, bottom, x, bottom - d)
			elseif style == "Side rails" then
				for i = 0, 1 do
					local edge, sign = i == 0 and x or right, i == 0 and 1 or -1
					local k = i * 4
					line(k + 1, edge, y, edge, cy - d, 1)
					line(k + 2, edge, cy + d, edge, bottom, 1)
					line(k + 3, edge, cy - d / 2, edge, cy + d / 2, 3)
					line(k + 4, edge, cy, edge + sign * d / 2, cy, 1)
				end
			elseif style == "Chevron" then
				for i = 0, 1 do
					local edge, sign = i == 0 and y or bottom, i == 0 and 1 or -1
					local k, inset = i * 4, edge + sign * d / 2
					line(k + 1, x, inset, cx - d, inset, 1)
					line(k + 2, cx - d, inset, cx, edge, 2)
					line(k + 3, cx, edge, cx + d, inset, 2)
					line(k + 4, cx + d, inset, right, inset, 1)
				end
			else
				return false
			end
			return true
		end


		local function syncNametagVisibility()
			local hideForNames = RuntimeCleanups.moduleActive(module) and S.ESPNames == true and S.ESPKeepRobloxNames ~= true
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then
					local hum = p.Character:FindFirstChildOfClass("Humanoid")
					if hum then
						local isTeammate = LocalPlayer and p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team
						local teamBlocked = hideForNames and S.ESPTeamCheck and isTeammate
						local shouldHide = hideForNames and not teamBlocked
						pcall(function()
							local enum = Enum.HumanoidDisplayDistanceType
							if shouldHide then
								if origDisplayDistTypes[hum] == nil then
									origDisplayDistTypes[hum] = hum.DisplayDistanceType
								end
								if hum.DisplayDistanceType ~= enum.None then
									hum.DisplayDistanceType = enum.None
								end
							elseif origDisplayDistTypes[hum] ~= nil then
								hum.DisplayDistanceType = origDisplayDistTypes[hum]
								origDisplayDistTypes[hum] = nil
							end
						end)
					end
				end
			end
		end
		local function restoreNametags()
			for hum, orig in pairs(origDisplayDistTypes) do
				pcall(function()
					if hum and hum.Parent then
						hum.DisplayDistanceType = orig
					end
				end)
				origDisplayDistTypes[hum] = nil
			end
		end

		local function updateForPlayer(p, camera)
			local char = p.Character
			local inWs = char and char.Parent and char:IsDescendantOf(workspace)
			local hrp = inWs and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart or char:FindFirstChild("Torso"))
			local hum = inWs and char:FindFirstChildOfClass("Humanoid")
			local head = inWs and char:FindFirstChild("Head")
			local valid = inWs and hrp and hum and head
				and hrp:IsDescendantOf(workspace)
				and head:IsDescendantOf(char)
				and hum:IsDescendantOf(char)
				and hum.Health > 0
				and hum:GetState() ~= Enum.HumanoidStateType.Dead
			if not valid then
				hidePool(pools[p])
				return
			end
			local isTeammate = LocalPlayer and p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team
			local friend = isFriend(p.UserId)
			local espAllowed = true
			if S.ESPTeamCheck and isTeammate then
				espAllowed = false
			end
			if S.ESPIgnoreFriends and friend then
				espAllowed = false
			end
			local dist = math.floor((hrp.Position - camera.CFrame.Position).Magnitude + 0.5)
			local oodAllowed = S.OutOfViewIndicators
			if S.OutOfViewTeamCheck and isTeammate then
				oodAllowed = false
			end
			if S.ESPIgnoreFriends and friend then
				oodAllowed = false
			end
			if oodAllowed and dist > (tonumber(S.OutOfViewMaxDistance) or 300) then
				oodAllowed = false
			end
			local losAllowed = S.LineOfSight
			if losAllowed then
				if S.LineOfSightTeamCheck and isTeammate then
					losAllowed = false
				end
				if S.LineOfSightFriendCheck and friend then
					losAllowed = false
				end
			end
			if not espAllowed and not losAllowed and not oodAllowed then
				hidePool(pools[p])
				return
			end
			local teamCol = p.Team and p.Team.TeamColor and p.Team.TeamColor.Color or Color3.fromRGB(218, 38, 38)
			local drawCol = espColorMapping[S.ESPColor] or teamCol
			if S.ESPDistanceColor then
				local pct = math.clamp(dist / 500, 0, 1)
				drawCol = Color3.fromRGB(255 * pct, 255 * (1 - pct), 0)
			end
			local pool = pools[p]
			if not pool or not isValidDrawing(pool.boxOutline) then
				if pool then
					destroyPool(p)
				end
				pool = createPool()
				pools[p] = pool
			end
			if not isValidDrawing(pool.losLine) then
				pool.losLine = newDrawing("Line")
			end
			if not isValidDrawing(pool.indicator) then
				pool.indicator = newDrawing("Triangle")
			end
			local box = getBoundingBox(char)
			local sp, onScreen = camera:WorldToViewportPoint(hrp.Position)
			local showIndicator = oodAllowed and (not onScreen or sp.Z <= 0)
			if showIndicator then
				safeHide(pool.boxOutline)
				safeHide(pool.boxFill)
				safeHide(pool.tracer)
				safeHide(pool.nameTag)
				safeHide(pool.healthText)
				safeHide(pool.distText)
				safeHide(pool.healthBarOutline)
				safeHide(pool.healthBarFill)
				for _, line in ipairs(pool.skeleton) do
					safeHide(line)
				end
				for _, line in ipairs(pool.corners) do
					safeHide(line)
				end
				for _, line in ipairs(pool.lines3D) do
					safeHide(line)
				end
				if pool.losLine then
					safeHide(pool.losLine)
				end
				local dir = (hrp.Position - camera.CFrame.Position).Unit
				local camSpaceDir = camera.CFrame:VectorToObjectSpace(dir)
				local angle = math.atan2(camSpaceDir.Y, camSpaceDir.X)
				local center = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
				local radius = tonumber(S.OutOfViewIndicatorRadius) or 200
				local size = tonumber(S.OutOfViewSize) or 10
				local pointA = center + Vector2.new(math.cos(angle), -math.sin(angle)) * (radius + size)
				local pointB = center + Vector2.new(math.cos(angle + 0.15), -math.sin(angle + 0.15)) * radius
				local pointC = center + Vector2.new(math.cos(angle - 0.15), -math.sin(angle - 0.15)) * radius
				if pool.indicator then
					pool.indicator.PointA = pointA
					pool.indicator.PointB = pointB
					pool.indicator.PointC = pointC
					pool.indicator.Color = drawCol
					pool.indicator.Filled = S.OutOfViewFilled ~= false
					pool.indicator.Transparency = 1
					pool.indicator.Visible = true
				end
			else
				if pool.indicator then
					pool.indicator.Visible = false
				end
				if box and sp.Z > 0 then
					local topLeft, bottomRight = box[1], box[2]
					local width, height = bottomRight.X - topLeft.X, bottomRight.Y - topLeft.Y
					local boxStyle = S.ESPBoxStyle or "Full"
					local isBrackets = (boxStyle == "Bracket" or boxStyle == "Brackets")
					local isTechHex = (boxStyle == "Tech Hex" or boxStyle == "Diamond")
					local showBoxes = espAllowed and S.ESPBoxes
					local showFull = showBoxes and boxStyle == "Full"
					local showCorners = showBoxes and boxStyle == "Corners"
					local show3D = showBoxes and boxStyle == "3D Box"
					local showBracket = showBoxes and isBrackets
					local showTechHex = showBoxes and isTechHex
					local showTopBottom = showBoxes and boxStyle == "Top-Bottom"
					local boxTransparency = math.clamp((tonumber(S.ESPTransparency) or 80) / 100, 0, 1)
					local outline = pool.boxOutline
					if outline then
						outline.Visible = showFull
						outline.Position = topLeft
						outline.Size = Vector2.new(width, height)
						outline.Color = drawCol
						outline.Thickness = 1.5
						outline.Transparency = 1
						outline.Filled = false
					end
					local fill = pool.boxFill
					if fill then
						fill.Visible = showBoxes and boxTransparency < 0.99 and (showFull or showCorners or showBracket or showTechHex or showTopBottom or customStyles[boxStyle])
						fill.Position = topLeft
						fill.Size = Vector2.new(width, height)
						fill.Color = drawCol
						fill.Transparency = math.clamp(1 - boxTransparency, 0, 1)
						fill.Filled = true
					end
					local customFrame = showBoxes and customStyles[boxStyle]
					if customFrame or showCorners or showBracket or showTechHex or showTopBottom then
						while #pool.corners < 8 do
							pool.corners[#pool.corners + 1] = newDrawing("Line")
						end
					end
					if customFrame then
						drawCustomFrame(boxStyle, topLeft.X, topLeft.Y, width, height, drawCol, pool.corners)
					elseif showCorners then
						local len = math.clamp(math.min(width, height) * 0.22, 6, 18)
						local c = pool.corners
						local tr = Vector2.new(bottomRight.X, topLeft.Y)
						local bl = Vector2.new(topLeft.X, bottomRight.Y)
						paintStroke(c[1], topLeft, topLeft + Vector2.new(len, 0), drawCol, 1.5)
						paintStroke(c[2], topLeft, topLeft + Vector2.new(0, len), drawCol, 1.5)
						paintStroke(c[3], tr, tr - Vector2.new(len, 0), drawCol, 1.5)
						paintStroke(c[4], tr, tr + Vector2.new(0, len), drawCol, 1.5)
						paintStroke(c[5], bl, bl + Vector2.new(len, 0), drawCol, 1.5)
						paintStroke(c[6], bl, bl - Vector2.new(0, len), drawCol, 1.5)
						paintStroke(c[7], bottomRight, bottomRight - Vector2.new(len, 0), drawCol, 1.5)
						paintStroke(c[8], bottomRight, bottomRight - Vector2.new(0, len), drawCol, 1.5)
					elseif showBracket then
						local capLen = math.clamp(width * 0.18, 4, 14)
						local c = pool.corners
						local tr = Vector2.new(bottomRight.X, topLeft.Y)
						local bl = Vector2.new(topLeft.X, bottomRight.Y)
						paintStroke(c[1], topLeft, bl, drawCol, 1.5)
						paintStroke(c[2], topLeft, topLeft + Vector2.new(capLen, 0), drawCol, 1.5)
						paintStroke(c[3], bl, bl + Vector2.new(capLen, 0), drawCol, 1.5)
						paintStroke(c[4], tr, bottomRight, drawCol, 1.5)
						paintStroke(c[5], tr, tr - Vector2.new(capLen, 0), drawCol, 1.5)
						paintStroke(c[6], bottomRight, bottomRight - Vector2.new(capLen, 0), drawCol, 1.5)
						safeHide(c[7])
						safeHide(c[8])
					elseif showTechHex then
						local chamfer = math.clamp(math.min(width, height) * 0.16, 4, 14)
						local c = pool.corners
						local tr = Vector2.new(bottomRight.X, topLeft.Y)
						local bl = Vector2.new(topLeft.X, bottomRight.Y)
						paintStroke(c[1], topLeft + Vector2.new(chamfer, 0), tr - Vector2.new(chamfer, 0), drawCol, 1.5)
						paintStroke(c[2], tr - Vector2.new(chamfer, 0), tr + Vector2.new(0, chamfer), drawCol, 1.5)
						paintStroke(c[3], tr + Vector2.new(0, chamfer), bottomRight - Vector2.new(0, chamfer), drawCol, 1.5)
						paintStroke(c[4], bottomRight - Vector2.new(0, chamfer), bottomRight - Vector2.new(chamfer, 0), drawCol, 1.5)
						paintStroke(c[5], bottomRight - Vector2.new(chamfer, 0), bl + Vector2.new(chamfer, 0), drawCol, 1.5)
						paintStroke(c[6], bl + Vector2.new(chamfer, 0), bl - Vector2.new(0, chamfer), drawCol, 1.5)
						paintStroke(c[7], bl - Vector2.new(0, chamfer), topLeft + Vector2.new(0, chamfer), drawCol, 1.5)
						paintStroke(c[8], topLeft + Vector2.new(0, chamfer), topLeft + Vector2.new(chamfer, 0), drawCol, 1.5)
					elseif showTopBottom then
						local tickLen = math.clamp(height * 0.12, 3, 10)
						local c = pool.corners
						local tr = Vector2.new(bottomRight.X, topLeft.Y)
						local bl = Vector2.new(topLeft.X, bottomRight.Y)
						paintStroke(c[1], topLeft, tr, drawCol, 1.5)
						paintStroke(c[2], topLeft, topLeft + Vector2.new(0, tickLen), drawCol, 1.5)
						paintStroke(c[3], tr, tr + Vector2.new(0, tickLen), drawCol, 1.5)
						paintStroke(c[4], bl, bottomRight, drawCol, 1.5)
						paintStroke(c[5], bl, bl - Vector2.new(0, tickLen), drawCol, 1.5)
						paintStroke(c[6], bottomRight, bottomRight - Vector2.new(0, tickLen), drawCol, 1.5)
						safeHide(c[7])
						safeHide(c[8])
					else
						for _, line in ipairs(pool.corners) do
							safeHide(line)
						end
					end


					if show3D then
						while #pool.lines3D < 12 do
							pool.lines3D[#pool.lines3D + 1] = newDrawing("Line")
						end
						local rootPart = char:FindFirstChild("HumanoidRootPart") or hrp
						local cf = rootPart.CFrame
						local hw, hh, hd = 2, 2.5, 1
						local v3D = {
							cf * Vector3.new(-hw, hh, -hd), cf * Vector3.new(hw, hh, -hd),
							cf * Vector3.new(hw, -hh, -hd), cf * Vector3.new(-hw, -hh, -hd),
							cf * Vector3.new(-hw, hh, hd), cf * Vector3.new(hw, hh, hd),
							cf * Vector3.new(hw, -hh, hd), cf * Vector3.new(-hw, -hh, hd),
						}
						local sPoints = {}
						local ok3D = true
						for i = 1, 8 do
							local pScreen = camera:WorldToViewportPoint(v3D[i])
							if pScreen.Z <= 0 then
								ok3D = false
								break
							end
							sPoints[i] = Vector2.new(pScreen.X, pScreen.Y)
						end
						if ok3D then
							local edges = {
								{ 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 1 },
								{ 5, 6 }, { 6, 7 }, { 7, 8 }, { 8, 5 },
								{ 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 },
							}
							for idx, edge in ipairs(edges) do
								paintStroke(pool.lines3D[idx], sPoints[edge[1]], sPoints[edge[2]], drawCol, 1.5)
							end
						else
							for _, line in ipairs(pool.lines3D) do
								safeHide(line)
							end
						end
					else
						for _, line in ipairs(pool.lines3D) do
							safeHide(line)
						end
					end
					local tracer = pool.tracer
					if tracer then
						tracer.Visible = espAllowed and S.ESPTracers == true
						local vp = camera.ViewportSize
						local originX, originY = vp.X / 2, vp.Y
						local originMode = S.TracerOrigin or "Bottom"
						if originMode == "Center" then
							originY = vp.Y / 2
						elseif originMode == "Top" then
							originY = 0
						elseif originMode == "Mouse" then
							local okMouse, mouseLoc = pcall(function()
								return UserInputService:GetMouseLocation()
							end)
							if okMouse and mouseLoc then
								originX, originY = mouseLoc.X, mouseLoc.Y
							end
						end
						tracer.From = Vector2.new(originX, originY)
						tracer.To = Vector2.new(sp.X, sp.Y)
						tracer.Color = drawCol
						tracer.Thickness = 1.5
						tracer.Transparency = 0.8
					end
					local hpPct = math.clamp((hum.Health or 100) / math.max(hum.MaxHealth or 100, 1), 0, 1)
					local healthBarOutline = pool.healthBarOutline
					if healthBarOutline then
						healthBarOutline.Visible = espAllowed and S.ESPHealth == true
						healthBarOutline.Position = Vector2.new(topLeft.X - 5, topLeft.Y)
						healthBarOutline.Size = Vector2.new(2, height)
						healthBarOutline.Color = Color3.new(0, 0, 0)
						healthBarOutline.Thickness = 1
						healthBarOutline.Filled = true
					end
					local healthBarFill = pool.healthBarFill
					if healthBarFill then
						healthBarFill.Visible = espAllowed and S.ESPHealth == true
						healthBarFill.Position = Vector2.new(topLeft.X - 4, topLeft.Y + 1)
						healthBarFill.Size = Vector2.new(1, (height - 2) * hpPct)
						healthBarFill.Color = Color3.fromRGB(255 * (1 - hpPct), 255 * hpPct, 0)
						healthBarFill.Filled = true
					end
					local formatMode = S.ESPNameFormat or "Both (Display & User)"
					local displayName = p.DisplayName or p.Name or ""
					local userName = p.Name or ""
					local nameText
					if formatMode == "Both" or formatMode == "Both (Display & User)" then
						if displayName ~= userName then
							nameText = string.format("%s (@%s)", displayName, userName)
						else
							nameText = "@" .. userName
						end
					elseif formatMode == "Username Only" then
						nameText = "@" .. userName
					else
						nameText = displayName
					end
					local nameTag = pool.nameTag
					if nameTag then
						nameTag.Visible = espAllowed and S.ESPNames == true
						nameTag.Text = nameText
						nameTag.Size = 13
						nameTag.Font = 2
						nameTag.Center = true
						nameTag.Outline = true
						nameTag.Color = Color3.new(1, 1, 1)
						nameTag.Position = Vector2.new(topLeft.X + width / 2, topLeft.Y - 16)
					end
					local healthText = pool.healthText
					if healthText then
						healthText.Visible = espAllowed and S.ESPHealth == true
						healthText.Text = string.format("%d HP", math.floor(hum.Health or 0))
						healthText.Size = 11
						healthText.Font = 3
						healthText.Center = true
						healthText.Outline = true
						healthText.Color = Color3.fromRGB(255 * (1 - hpPct), 255 * hpPct, 0)
						healthText.Position = Vector2.new(topLeft.X + width / 2, bottomRight.Y + 2)
					end
					local distText = pool.distText
					if distText then
						distText.Visible = espAllowed and S.ESPDistances == true
						distText.Text = string.format("%d studs", dist)
						distText.Size = 10
						distText.Font = 3
						distText.Center = true
						distText.Outline = true
						distText.Color = Color3.fromRGB(200, 200, 200)
						distText.Position = Vector2.new(topLeft.X + width / 2, bottomRight.Y + (S.ESPHealth and 15 or 2))
					end
					if S.SkeletonESP and espAllowed then
						local useBones = char:FindFirstChild("UpperTorso") and espBonesR15 or espBonesR6
						while #pool.skeleton < #useBones do
							pool.skeleton[#pool.skeleton + 1] = newDrawing("Line")
						end
						for i, bone in ipairs(useBones) do
							local line = pool.skeleton[i]
							if line then
								local pos1 = getNodePosition(char, bone[1])
								local pos2 = getNodePosition(char, bone[2])
								if pos1 and pos2 then
									local sp1, on1 = camera:WorldToViewportPoint(pos1)
									local sp2, on2 = camera:WorldToViewportPoint(pos2)
									if sp1.Z > 0 and sp2.Z > 0 and (on1 or on2) then
										line.Visible = true
										line.From = Vector2.new(sp1.X, sp1.Y)
										line.To = Vector2.new(sp2.X, sp2.Y)
										line.Color = drawCol
										line.Thickness = 1
									else
										line.Visible = false
									end
								else
									line.Visible = false
								end
							end
						end
						for i = #useBones + 1, #pool.skeleton do
							safeHide(pool.skeleton[i])
						end
					else
						for _, line in ipairs(pool.skeleton) do
							safeHide(line)
						end
					end
					local losLine = pool.losLine
					if losLine then
						if losAllowed then
							local headPart = char:FindFirstChild("Head") or hrp
							local startPos = headPart.Position
							local endPos = startPos + (headPart.CFrame.LookVector * (tonumber(S.LineOfSightLength) or 30))
							local startScreen, startOnScreen = camera:WorldToViewportPoint(startPos)
							local endScreen, endOnScreen = camera:WorldToViewportPoint(endPos)
							if startOnScreen and endOnScreen and startScreen.Z > 0 and endScreen.Z > 0 then
								losLine.From = Vector2.new(startScreen.X, startScreen.Y)
								losLine.To = Vector2.new(endScreen.X, endScreen.Y)
								losLine.Color = drawCol
								losLine.Thickness = 1.5
								losLine.Transparency = 0.8
								losLine.Visible = true
							else
								losLine.Visible = false
							end
						else
							losLine.Visible = false
						end
					end
				else
					hidePool(pool)
				end
			end
		end

		RuntimeCleanups.drawBoxFrame = drawCustomFrame
		RuntimeCleanups.paintDrawingLine = paintStroke


		local function updateEsp()
			if Unloaded then
				return
			end
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local activePlayers = Players:GetPlayers()
			local activeSet = {}
			for _, ap in ipairs(activePlayers) do
				activeSet[ap] = true
			end
			local toClean = {}
			for p in pairs(pools) do
				if not activeSet[p] or p == LocalPlayer then
					toClean[#toClean + 1] = p
				end
			end
			for _, p in ipairs(toClean) do
				destroyPool(p)
			end
			syncNametagVisibility()
			local enabled = S.ESPBoxes or S.ESPTracers or S.ESPNames or S.ESPHealth or S.ESPDistances
				or S.SkeletonESP or S.LineOfSight or S.OutOfViewIndicators
			if not enabled then
				for _, pool in pairs(pools) do
					hidePool(pool)
				end
				return
			end
			local isModDetected = RuntimeCleanups.isModDetected or function()
				return false
			end
			for _, p in ipairs(activePlayers) do
				local isLocal = p == LocalPlayer or (LocalPlayer and p.UserId and LocalPlayer.UserId and p.UserId == LocalPlayer.UserId)
				if isLocal then
					if pools[p] then
						destroyPool(p)
					end
				elseif isModDetected(p) then
					if pools[p] then
						destroyPool(p)
					end
				else
					local ok = pcall(updateForPlayer, p, camera)
					if not ok then
						hidePool(pools[p])
					end
				end
			end
		end

		local function stop()
			if not active then
				return
			end
			active = false
			if conn then
				pcall(function()
					conn:Disconnect()
				end)
				conn = nil
			end
			destroyAllPools()
			restoreNametags()
			friendCache = {}
		end

		local function start()
			if active then
				return
			end
			if not hasDrawingApi() then
				RuntimeCleanups.notify("ESP needs the Drawing API, which this executor doesn't provide.")
				RuntimeCleanups.setModuleActive(module, false)
				if playSfx then
					playSfx("toggleOff")
				end
				return
			end
			active = true
			friendCache = {}
			updateEsp()
			conn = RunService.RenderStepped:Connect(function()
				if active then
					updateEsp()
				end
			end)
			track(conn)
		end

		local syncConn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
		end)
		track(syncConn)

		RuntimeCleanups.esp = stop
	end
	initEsp()
end


-- BANANA: Mod Detector, ported 1:1 from rose.lua with a rebranded Banana GUI.
do
	local function initModDetector()
		local module = ModuleByName["Mod Detector"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, { ModKickOnDetect = false })
		local MOD_GROUP_ID = 672468298
		local MOD_SCAN_INTERVAL = 1
		local MOD_FLASH_INTERVAL = 0.3
		local MOD_ALERT_DURATION = 3
		local MOD_PANEL_WIDTH = 244
		local MOD_PANEL_COMPACT_HEIGHT = 34
		local MOD_ROWS_TOP = 46
		local MOD_ROW_HEIGHT = 38
		local MOD_ROW_GAP = 4
		local detected = RuntimeCleanups.modDetected
		local simulatedMods = {}
		local fakeSentinel = {}
		local fakeCount = 0
		local rows = {}
		local modEsp = {}
		local roleCache = {}
		local active = false
		local rootFrame = nil
		local rootScale = nil
		local panel = nil
		local panelStroke = nil
		local dot = nil
		local badge = nil
		local badgeLabel = nil
		local statusLabel = nil
		local banner = nil
		local bannerStroke = nil
		local bannerLabel = nil
		local espFolder = nil
		local panelHeight = MOD_PANEL_COMPACT_HEIGHT
		local dragStart = nil
		local dragStartPos = nil
		local dragEndConn = nil
		local scanElapsed = 0
		local flashElapsed = 0
		local flashRed = false
		local alertRemaining = 0
		local alertName = nil
		local newestPlayer = nil
		local failures = 0
		local scanRunning = false
		local scanToken = 0
		local lastCount = 0
		local kickIssued = false

		local function viewportBase()
			local cam = workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
			return Vector2.new(vp.X / Scale, vp.Y / Scale)
		end
		local function flashColor()
			return flashRed and Palette.Danger or Palette.Active
		end
		local function roleFor(player)
			if player == nil then
				return "Mod"
			end
			if simulatedMods[player] then
				return "Simulated"
			end
			local key = player.UserId or player
			local cached = roleCache[key]
			if cached then
				return cached
			end
			local role = nil
			if type(player.GetRoleInGroup) == "function" then
				local ok, value = pcall(function()
					return player:GetRoleInGroup(MOD_GROUP_ID)
				end)
				if ok and type(value) == "string" and value ~= "" and value ~= "Guest" then
					role = value
				end
			end
			if not role and type(player.GetRankInGroup) == "function" then
				local ok, rank = pcall(function()
					return player:GetRankInGroup(MOD_GROUP_ID)
				end)
				if ok and type(rank) == "number" then
					if rank >= 255 then
						role = "Owner"
					elseif rank >= 254 then
						role = "HR"
					elseif rank >= 1 then
						role = "Member"
					end
				end
			end
			role = role or "Mod"
			roleCache[key] = role
			return role
		end
		local function distanceText(player)
			local myChar = LocalPlayer and LocalPlayer.Character
			local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
			local theirChar = player and player.Character
			local theirRoot = theirChar and (theirChar:FindFirstChild("HumanoidRootPart") or theirChar.PrimaryPart)
			if myRoot and theirRoot then
				return string.format("%d studs", math.floor((myRoot.Position - theirRoot.Position).Magnitude + 0.5))
			end
			return "-"
		end
		local function sortedPlayers()
			local list = {}
			for player in pairs(rows) do
				list[#list + 1] = player
			end
			table.sort(list, function(a, b)
				return tostring(a.Name or "") < tostring(b.Name or "")
			end)
			return list
		end
		local function hasMods()
			return next(rows) ~= nil
		end


		local function createRow(player)
			local row = {}
			local frame = make("Frame", {
				Name = "Row_" .. tostring(player.Name or "Mod"),
				BackgroundColor3 = Palette.Row,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Size = UDim2.new(1, -20, 0, MOD_ROW_HEIGHT),
				Position = UDim2.fromOffset(10, MOD_ROWS_TOP),
				Parent = panel,
			})
			addCorner(frame, 5)
			local accent = make("Frame", {
				Name = "Accent",
				BackgroundColor3 = flashColor(),
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(0, 6),
				Size = UDim2.new(0, 3, 1, -12),
				Parent = frame,
			})
			addCorner(accent, 2)
			local nameLabel = make("TextLabel", {
				Name = "NameLabel",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(12, 4),
				Size = UDim2.new(1, -92, 0, 16),
				Font = FontHeader,
				TextSize = 12,
				TextColor3 = Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = tostring(player.Name or "Mod"),
				Parent = frame,
			})
			local roleLabel = make("TextLabel", {
				Name = "RoleLabel",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(12, 19),
				Size = UDim2.new(1, -92, 0, 14),
				Font = FontBody,
				TextSize = 10,
				TextColor3 = Palette.Soft,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = roleFor(player),
				Parent = frame,
			})
			local distLabel = make("TextLabel", {
				Name = "DistanceLabel",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(78, 20),
				Font = FontHeader,
				TextSize = 11,
				TextColor3 = Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Right,
				Text = distanceText(player),
				Parent = frame,
			})
			row.frame = frame
			row.accent = accent
			row.nameLabel = nameLabel
			row.roleLabel = roleLabel
			row.distLabel = distLabel
			rows[player] = row
		end
		local function removeRow(player)
			local row = rows[player]
			if not row then
				return
			end
			rows[player] = nil
			if row.frame then
				pcall(function()
					row.frame:Destroy()
				end)
			end
		end
		local function removeAllRows()
			local players = {}
			for player in pairs(rows) do
				players[#players + 1] = player
			end
			for _, player in ipairs(players) do
				removeRow(player)
			end
		end
		local function releaseEsp(player)
			local state = modEsp[player]
			if not state then
				return
			end
			modEsp[player] = nil
			if state.charConn then
				pcall(function()
					state.charConn:Disconnect()
				end)
			end
			if state.highlight then
				pcall(function()
					state.highlight:Destroy()
				end)
			end
			if state.billboard then
				pcall(function()
					state.billboard:Destroy()
				end)
			end
		end
		local function releaseAllEsp()
			local players = {}
			for player in pairs(modEsp) do
				players[#players + 1] = player
			end
			for _, player in ipairs(players) do
				releaseEsp(player)
			end
		end
		local function ensureEsp(player, charOverride)
			local char = charOverride or (player and player.Character)
			if not char or not espFolder or not active then
				return
			end
			local state = modEsp[player]
			if not state then
				state = {}
				modEsp[player] = state
			end
			local hrp = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart or char:FindFirstChild("Torso")
			local head = char:FindFirstChild("Head") or hrp
			if not state.highlight or not state.highlight.Parent then
				local highlight = Instance.new("Highlight")
				highlight.Name = "Banana_ModHighlight"
				highlight.FillTransparency = 0.42
				highlight.OutlineTransparency = 0
				highlight.Parent = espFolder
				if Enum.HighlightDepthMode then
					highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				end
				state.highlight = highlight
			end
			local highlight = state.highlight
			highlight.Adornee = char
			highlight.OutlineColor = flashColor()
			highlight.FillColor = flashColor()
			if not state.billboard or not state.billboard.Parent then
				local billboard = Instance.new("BillboardGui")
				billboard.Name = "Banana_ModTag"
				billboard.Size = UDim2.fromOffset(62, 24)
				billboard.StudsOffset = Vector3.new(0, 2.6, 0)
				billboard.AlwaysOnTop = true
				billboard.Parent = espFolder
				local tag = Instance.new("TextLabel")
				tag.Name = "Tag"
				tag.BackgroundColor3 = Palette.Ink
				tag.BackgroundTransparency = 0.05
				tag.BorderSizePixel = 0
				tag.Size = UDim2.new(1, 0, 1, 0)
				tag.Font = FontHeader
				tag.TextSize = 12
				tag.TextColor3 = Palette.Active
				tag.Text = "MOD"
				tag.Parent = billboard
				local tagCorner = Instance.new("UICorner")
				tagCorner.CornerRadius = UDim.new(0, 5)
				tagCorner.Parent = tag
				local tagStroke = Instance.new("UIStroke")
				tagStroke.Color = Palette.Active
				tagStroke.Thickness = 1.5
				tagStroke.Parent = tag
				state.billboard = billboard
				state.tag = tag
				state.tagStroke = tagStroke
			end
			state.billboard.Adornee = head
			state.tag.TextColor3 = flashColor()
			state.tagStroke.Color = flashColor()
			state.tag.BackgroundColor3 = flashRed and Palette.DangerDim or Palette.Ink
			if not state.charConn and player.CharacterAdded then
				state.charConn = player.CharacterAdded:Connect(function(newChar)
					if active then
						ensureEsp(player, newChar)
					end
				end)
			end
		end
		local function applyFlashColors()
			local color = flashColor()
			for _, state in pairs(modEsp) do
				if state.highlight then
					state.highlight.OutlineColor = color
					state.highlight.FillColor = color
				end
				if state.tag then
					state.tag.TextColor3 = color
					state.tag.BackgroundColor3 = flashRed and Palette.DangerDim or Palette.Ink
				end
				if state.tagStroke then
					state.tagStroke.Color = color
				end
			end
			for player, row in pairs(rows) do
				if row.accent then
					row.accent.BackgroundColor3 = color
				end
				if row.frame then
					if player == newestPlayer and alertRemaining > 0 then
						row.frame.BackgroundColor3 = flashRed and Palette.DangerDim or Palette.Header
					else
						row.frame.BackgroundColor3 = Palette.Row
					end
				end
			end
			if panelStroke then
				if hasMods() then
					panelStroke.Color = color
					panelStroke.Thickness = 1.5
				else
					panelStroke.Color = Palette.Line
					panelStroke.Thickness = 1
				end
			end
			if dot then
				dot.BackgroundColor3 = hasMods() and color or Palette.Soft
			end
			if badge and badgeLabel then
				if hasMods() then
					badgeLabel.TextColor3 = color
					badge.BackgroundColor3 = flashRed and Palette.DangerDim or Palette.Header
				else
					badgeLabel.TextColor3 = Palette.Soft
					badge.BackgroundColor3 = Palette.Header
				end
			end
			if bannerStroke and banner and banner.Visible then
				bannerStroke.Color = color
			end
		end


		local function refreshUi()
			if not panel or not statusLabel then
				return
			end
			local players = sortedPlayers()
			local count = #players
			for index, player in ipairs(players) do
				local row = rows[player]
				if row then
					row.frame.Position = UDim2.fromOffset(10, MOD_ROWS_TOP + (index - 1) * (MOD_ROW_HEIGHT + MOD_ROW_GAP))
					row.nameLabel.Text = tostring(player.Name or "Mod")
					row.roleLabel.Text = roleFor(player)
					row.distLabel.Text = distanceText(player)
				end
			end
			local expanded = count > 0
			if expanded then
				panelHeight = MOD_ROWS_TOP + (count - 1) * (MOD_ROW_HEIGHT + MOD_ROW_GAP) + MOD_ROW_HEIGHT + 8
				statusLabel.Visible = true
				if failures > 0 then
					statusLabel.Text = string.format("%d mod(s) detected - %d check(s) failed", count, failures)
				else
					statusLabel.Text = string.format("%d mod(s) detected - scanning every %ds", count, MOD_SCAN_INTERVAL)
				end
			else
				panelHeight = MOD_PANEL_COMPACT_HEIGHT
				statusLabel.Visible = false
			end
			panel.Size = UDim2.fromOffset(MOD_PANEL_WIDTH, panelHeight)
			if badgeLabel then
				badgeLabel.Text = tostring(count)
			end
			applyFlashColors()
		end
		local function updateBanner()
			if not banner or not bannerLabel then
				return
			end
			local count = 0
			for _ in pairs(rows) do
				count += 1
			end
			if count <= 0 then
				banner.Visible = false
				return
			end
			banner.Visible = true
			if alertRemaining > 0 and alertName then
				if count > 1 then
					bannerLabel.Text = string.format("MOD DETECTED - %s (+%d more)", alertName, count - 1)
				else
					bannerLabel.Text = string.format("MOD DETECTED - %s", alertName)
				end
			else
				bannerLabel.Text = string.format("MOD IN SERVER - %d DETECTED", count)
			end
			if bannerStroke then
				bannerStroke.Color = flashColor()
			end
		end
		local function clampPosition(x, y)
			local vp = viewportBase()
			x = math.clamp(x, 0, math.max(0, vp.X - MOD_PANEL_WIDTH))
			y = math.clamp(y, 0, math.max(0, vp.Y - panelHeight))
			return x, y
		end
		local function applyPanelPosition()
			if not panel then
				return
			end
			local store = RuntimeCleanups.modDetectorPos
			if not store then
				local vp = viewportBase()
				store = { x = 14, y = math.max(0, vp.Y - panelHeight - 16) }
				RuntimeCleanups.modDetectorPos = store
			end
			local x, y = clampPosition(store.x, store.y)
			store.x, store.y = x, y
			panel.Position = UDim2.fromOffset(x, y)
		end
		local function buildUi()
			local root = make("Frame", {
				Name = "ModDetectorRoot",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1 / Scale, 1 / Scale),
				ZIndex = 60,
				Visible = true,
				Parent = screenGui,
			})
			local scaleObj = make("UIScale", { Scale = Scale, Parent = root })
			rootFrame = root
			rootScale = scaleObj
			local folder = Instance.new("Folder")
			folder.Name = "Banana_ModDetector_ESP"
			folder.Parent = screenGui
			espFolder = folder
			local pnl = make("Frame", {
				Name = "Panel",
				BackgroundColor3 = Palette.Base,
				BackgroundTransparency = 0.03,
				BorderSizePixel = 0,
				Active = true,
				Size = UDim2.fromOffset(MOD_PANEL_WIDTH, MOD_PANEL_COMPACT_HEIGHT),
				Parent = root,
			})
			addCorner(pnl, 8)
			panel = pnl
			panelStroke = make("UIStroke", {
				Color = Palette.Line,
				Thickness = 1,
				Parent = pnl,
			})
			local dotFrame = make("Frame", {
				Name = "StatusDot",
				BackgroundColor3 = Palette.Soft,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(12, 13),
				Size = UDim2.fromOffset(8, 8),
				Parent = pnl,
			})
			addCorner(dotFrame, 4)
			dot = dotFrame
			make("TextLabel", {
				Name = "Title",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(26, 2),
				Size = UDim2.new(1, -86, 0, 30),
				Font = FontHeader,
				TextSize = 12,
				TextColor3 = Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "MOD DETECTOR",
				Parent = pnl,
			})
			local badgeFrame = make("Frame", {
				Name = "Badge",
				AnchorPoint = Vector2.new(1, 0),
				BackgroundColor3 = Palette.Header,
				BorderSizePixel = 0,
				Position = UDim2.new(1, -10, 0, 6),
				Size = UDim2.fromOffset(34, 22),
				Parent = pnl,
			})
			addCorner(badgeFrame, 11)
			badge = badgeFrame
			badgeLabel = make("TextLabel", {
				Name = "BadgeLabel",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 1, 0),
				Font = FontHeader,
				TextSize = 11,
				TextColor3 = Palette.Soft,
				Text = "0",
				Parent = badgeFrame,
			})
			statusLabel = make("TextLabel", {
				Name = "Status",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(12, 28),
				Size = UDim2.new(1, -24, 0, 14),
				Font = FontBody,
				TextSize = 10,
				TextColor3 = Palette.Soft,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "No mods in server",
				Visible = false,
				Parent = pnl,
			})
			local bannerFrame = make("Frame", {
				Name = "Banner",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 14),
				Size = UDim2.fromOffset(420, 46),
				BackgroundColor3 = Palette.Base,
				BackgroundTransparency = 0.02,
				BorderSizePixel = 0,
				Visible = false,
				Parent = root,
			})
			addCorner(bannerFrame, 8)
			banner = bannerFrame
			bannerStroke = make("UIStroke", {
				Color = Palette.Danger,
				Thickness = 2,
				Parent = bannerFrame,
			})
			bannerLabel = make("TextLabel", {
				Name = "Label",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(16, 0),
				Size = UDim2.new(1, -32, 1, 0),
				Font = FontHeader,
				TextSize = 14,
				TextColor3 = Palette.Text,
				TextXAlignment = Enum.TextXAlignment.Center,
				Text = "MOD DETECTED",
				Parent = bannerFrame,
			})
			pnl.InputBegan:Connect(function(input)
				local inputType = input.UserInputType
				if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
					dragStart = input.Position
					local pos = pnl.Position
					dragStartPos = { X = pos.X.Offset, Y = pos.Y.Offset }
				end
			end)
			local moveConn = UserInputService.InputChanged:Connect(function(input)
				if not dragStart or not dragStartPos then
					return
				end
				local inputType = input.UserInputType
				if inputType == Enum.UserInputType.MouseMovement or inputType == Enum.UserInputType.Touch then
					local delta = input.Position - dragStart
					local x, y = clampPosition(dragStartPos.X + delta.X, dragStartPos.Y + delta.Y)
					pnl.Position = UDim2.fromOffset(x, y)
					RuntimeCleanups.modDetectorPos = { x = x, y = y }
				end
			end)
			track(moveConn)
			dragEndConn = UserInputService.InputEnded:Connect(function(input)
				if not dragStart then
					return
				end
				local inputType = input.UserInputType
				if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
					dragStart = nil
					dragStartPos = nil
					saveState()
				end
			end)
			applyPanelPosition()
		end
		local function destroyUi()
			if dragEndConn then
				pcall(function()
					dragEndConn:Disconnect()
				end)
				dragEndConn = nil
			end
			releaseAllEsp()
			removeAllRows()
			if espFolder then
				pcall(function()
					espFolder:Destroy()
				end)
				espFolder = nil
			end
			if rootFrame then
				pcall(function()
					rootFrame:Destroy()
				end)
				rootFrame = nil
			end
			rootScale = nil
			panel = nil
			panelStroke = nil
			dot = nil
			badge = nil
			badgeLabel = nil
			statusLabel = nil
			banner = nil
			bannerStroke = nil
			bannerLabel = nil
			dragStart = nil
			dragStartPos = nil
		end


		local function kickFor(player)
			if S.ModKickOnDetect ~= true or kickIssued then
				return false
			end
			kickIssued = true
			local name = player and player.Name or "Unknown"
			RuntimeCleanups.notify("Instant kick triggered - mod detected: " .. name, "alert")
			pcall(function()
				LocalPlayer:Kick("Banana Mod Detector: mod detected in server (" .. name .. ")")
			end)
			return true
		end
		local function performScan(token)
			if token ~= scanToken or not active or Unloaded or not panel then
				scanRunning = false
				return
			end
			local previous = {}
			for player in pairs(detected) do
				previous[player] = true
			end
			local found = {}
			local foundList = {}
			local failCount = 0
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					local isMod = false
					if type(plr.IsInGroup) == "function" then
						local ok, result = pcall(function()
							return plr:IsInGroup(MOD_GROUP_ID)
						end)
						if ok then
							isMod = result == true
						else
							failCount += 1
						end
					else
						failCount += 1
					end
					if isMod then
						found[plr] = true
						foundList[#foundList + 1] = plr
					end
				end
			end
			for plr in pairs(simulatedMods) do
				if plr.Parent ~= nil and not found[plr] then
					found[plr] = true
					foundList[#foundList + 1] = plr
				end
			end
			if token ~= scanToken or not active or Unloaded or not panel then
				scanRunning = false
				return
			end
			failures = failCount
			for plr in pairs(previous) do
				if not found[plr] or plr.Parent == nil then
					detected[plr] = nil
					removeRow(plr)
					releaseEsp(plr)
					if simulatedMods[plr] and plr.Parent == nil then
						simulatedMods[plr] = nil
					end
					if newestPlayer == plr then
						newestPlayer = nil
					end
				end
			end
			local newMods = {}
			for _, plr in ipairs(foundList) do
				if plr.Parent ~= nil then
					detected[plr] = true
					if not rows[plr] then
						createRow(plr)
					end
					ensureEsp(plr)
					if not previous[plr] then
						newMods[#newMods + 1] = plr
					end
				end
			end
			local count = 0
			for _ in pairs(rows) do
				count += 1
			end
			if count == 0 then
				kickIssued = false
			end
			if #newMods > 0 then
				local newest = newMods[#newMods]
				newestPlayer = newest
				alertName = newest.Name
				alertRemaining = MOD_ALERT_DURATION
				flashElapsed = 0
				flashRed = false
				for _, plr in ipairs(newMods) do
					RuntimeCleanups.notify(string.format("Mod detected: %s (%s) - %s", plr.Name, roleFor(plr), distanceText(plr)), "alert")
				end
			end
			if count == 0 and lastCount > 0 then
				RuntimeCleanups.notify("All mods have left the server. Server is clear.")
			end
			lastCount = count
			refreshUi()
			updateBanner()
			if newMods[1] then
				kickFor(newMods[1])
			end
			scanRunning = false
		end
		local function requestScan()
			if scanRunning or not active then
				return
			end
			scanRunning = true
			local token = scanToken
			task.spawn(function()
				pcall(performScan, token)
				scanRunning = false
			end)
		end
		local function simulateModJoin()
			if not active then
				RuntimeCleanups.setModuleActive(module, true)
				active = true
				if not rootFrame then
					buildUi()
				end
			end
			local picked = nil
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer and plr.Parent ~= nil and not detected[plr] and not simulatedMods[plr] then
					picked = plr
					break
				end
			end
			if picked then
				simulatedMods[picked] = true
			else
				fakeCount += 1
				local name = fakeCount == 1 and "Test Mod" or ("Test Mod " .. tostring(fakeCount))
				local fake = {
					Name = name,
					DisplayName = name,
					UserId = -1000 - fakeCount,
					Parent = fakeSentinel,
				}
				simulatedMods[fake] = true
			end
			requestScan()
		end
		local simulateSetting = module.settingById and module.settingById.modSimulate
		if simulateSetting then
			simulateSetting.onClick = simulateModJoin
		end
		local function start()
			if active then
				return
			end
			scanElapsed = 0
			flashElapsed = 0
			flashRed = false
			alertRemaining = 0
			alertName = nil
			newestPlayer = nil
			failures = 0
			lastCount = 0
			kickIssued = false
			scanRunning = false
			roleCache = {}
			if type(savedState) == "table" and type(savedState.options) == "table" then
				local sx, sy = savedState.options.modDetectorX, savedState.options.modDetectorY
				if type(sx) == "number" and type(sy) == "number" then
					RuntimeCleanups.modDetectorPos = { x = sx, y = sy }
				end
			end
			buildUi()
			if not rootFrame then
				RuntimeCleanups.notify("Mod Detector: Couldn't create the detector UI.")
				return
			end
			active = true
			scanToken += 1
			requestScan()
		end
		local function stop()
			if not active and not rootFrame then
				return
			end
			active = false
			scanToken += 1
			destroyUi()
			for player in pairs(detected) do
				detected[player] = nil
			end
			scanRunning = false
			scanElapsed = 0
			flashElapsed = 0
			flashRed = false
			alertRemaining = 0
			alertName = nil
			newestPlayer = nil
			failures = 0
			lastCount = 0
			kickIssued = false
			roleCache = {}
			panelHeight = MOD_PANEL_COMPACT_HEIGHT
			simulatedMods = {}
			fakeCount = 0
		end

		local conn = RunService.Heartbeat:Connect(function(dt)
			dt = tonumber(dt) or 0
			local want = RuntimeCleanups.moduleActive(module)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
			if not active then
				scanElapsed += dt
				if scanElapsed >= MOD_SCAN_INTERVAL then
					scanElapsed = 0
					local foundMod = false
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LocalPlayer and type(plr.IsInGroup) == "function" then
							local ok, result = pcall(function()
								return plr:IsInGroup(MOD_GROUP_ID)
							end)
							if ok and result == true then
								foundMod = true
								break
							end
						end
					end
					if foundMod then
						RuntimeCleanups.setModuleActive(module, true)
						start()
					end
				end
				return
			end
			if rootScale and rootScale.Scale ~= Scale then
				rootScale.Scale = Scale
				if rootFrame then
					rootFrame.Size = UDim2.fromScale(1 / Scale, 1 / Scale)
				end
				applyPanelPosition()
			end
			scanElapsed += dt
			if scanElapsed >= MOD_SCAN_INTERVAL then
				scanElapsed = 0
				requestScan()
			end
			if alertRemaining > 0 then
				alertRemaining = math.max(0, alertRemaining - dt)
				if alertRemaining == 0 then
					updateBanner()
				end
			end
			if hasMods() then
				flashElapsed += dt
				if flashElapsed >= MOD_FLASH_INTERVAL then
					flashElapsed -= MOD_FLASH_INTERVAL
					flashRed = not flashRed
					applyFlashColors()
				end
			end
		end)
		track(conn)
		RuntimeCleanups.modDetector = stop
	end
	initModDetector()
end



-- WORLD: Disable Touch Hazard toggle + always-on hardcoded hazard guard, ported from rose.lua.
do
	local function initTouchHazards()
		local module = ModuleByName["Disable Touch Hazard"]
		local HAZARD_CACHE_PATH = "banana_cache/touch_hazards.txt"
		local PATH_SEP = string.char(31)
		local HARDCODED = {
			{ path = "Workspace" .. PATH_SEP .. "Part", size = "20.543,0.001,146.835" },
			{ path = "Workspace" .. PATH_SEP .. "Map" .. PATH_SEP .. "anticontractor", size = "156.950,0.100,14.650" },
		}
		local LEARN_WINDOW = 1.5
		local RECENT_TOUCH_KEEP = 3
		local SAFE_WORDS = { "door", "gate", "elevator", "lift", "hatch", "button", "switch", "lever", "pad", "checkpoint", "teleport", "pickup", "item", "tool", "prop", "glass", "window", "pane", "barrier", "railing" }
		local HAZARD_WORDS = { "kill", "lava", "void", "death", "damage", "trap", "spike", "acid", "hazard", "hurt", "poison" }
		local placeKey = string.format("%.0f", tonumber(game.PlaceId) or 0)

		local blockedStore = setmetatable({}, { __mode = "k" })
		local builtinBlockedStore = setmetatable({}, { __mode = "k" })
		local learnedKeys = {}
		local fileEntryOrder = {}
		local fileEntrySet = {}
		local recentTouches = {}
		local lastProximityLearn = nil
		local dynamicActive = false
		local descendantConn = nil
		local rescanConn = nil
		local rescanElapsed = 0
		local hardcodedConn = nil
		local hardcodedHeartbeat = nil
		local hardcodedElapsed = 0
		local characterAddedConn = nil
		local characterConnections = {}
		local charHealthConn = nil
		local charDiedConn = nil
		local charDescConn = nil
		local currentCharacter = nil
		local currentHumanoid = nil
		local lastHealth = nil

		local function nameOf(instance)
			if instance == nil then
				return ""
			end
			local ok, value = pcall(function()
				return instance.Name
			end)
			if ok and type(value) == "string" then
				return value
			end
			return ""
		end
		local function propOf(instance, key)
			if instance == nil then
				return nil
			end
			local ok, value = pcall(function()
				return instance[key]
			end)
			if ok then
				return value
			end
			return nil
		end
		local function isBasePart(instance)
			if instance == nil then
				return false
			end
			local ok, result = pcall(function()
				return instance:IsA("BasePart")
			end)
			return ok and result == true
		end
		local function hasChildNamed(instance, childName)
			local ok, result = pcall(function()
				return instance:FindFirstChild(childName) ~= nil
			end)
			return ok and result == true
		end
		local function hasChildOfClass(instance, className)
			local ok, result = pcall(function()
				return instance:FindFirstChildOfClass(className) ~= nil
			end)
			return ok and result == true
		end
		local function ancestorNamesLower(part)
			local names = {}
			local current = propOf(part, "Parent")
			local depth = 0
			while current ~= nil and current ~= game and depth < 16 do
				local name = nameOf(current)
				if name ~= "" then
					names[#names + 1] = string.lower(name)
				end
				if current == workspace then
					break
				end
				current = propOf(current, "Parent")
				depth += 1
			end
			return names
		end
		local function anyAncestorContains(ancestors, needle)
			for _, ancestor in ipairs(ancestors) do
				if string.find(ancestor, needle, 1, true) then
					return true
				end
			end
			return false
		end
		local function isInSafeGroup(part, ancestors)
			local partName = string.lower(nameOf(part))
			for _, word in ipairs(SAFE_WORDS) do
				if string.find(partName, word, 1, true) then
					return true
				end
			end
			for _, word in ipairs(SAFE_WORDS) do
				if anyAncestorContains(ancestors, word) then
					return true
				end
			end
			return false
		end
		local function isProtectedGameplayZone(part, ancestors)
			local lname = string.lower(nameOf(part))
			if lname == "escape" or lname == "anticontractor" then
				return true
			end
			if anyAncestorContains(ancestors, "metal detector") then
				return true
			end
			return false
		end
		local function matchesHazardName(part, ancestors)
			local lname = string.lower(nameOf(part))
			for _, word in ipairs(HAZARD_WORDS) do
				if string.find(lname, word, 1, true) then
					return true
				end
			end
			for _, ancestor in ipairs(ancestors) do
				for _, word in ipairs(HAZARD_WORDS) do
					if string.find(ancestor, word, 1, true) then
						return true
					end
				end
			end
			return false
		end
		local function isInvisibleTriggerShape(part)
			local anchored = propOf(part, "Anchored") == true
			local transparency = tonumber(propOf(part, "Transparency")) or 0
			return anchored
				and transparency >= 0.99
				and hasChildNamed(part, "TouchInterest")
				and hasChildOfClass(part, "Script")
				and not hasChildNamed(part, "ProximityPrompt")
				and not hasChildNamed(part, "ClickDetector")
				and not hasChildNamed(part, "DragDetector")
		end
		local function isInsideCharacterModel(part)
			local current = propOf(part, "Parent")
			local depth = 0
			while current ~= nil and current ~= workspace and current ~= game and depth < 8 do
				local okHum, hasHum = pcall(function()
					return current:FindFirstChildOfClass("Humanoid") ~= nil
				end)
				if okHum and hasHum then
					return true
				end
				current = propOf(current, "Parent")
				depth += 1
			end
			return false
		end
		local function isHeuristicHazard(part)
			if not isBasePart(part) then
				return false
			end
			if isInsideCharacterModel(part) then
				return false
			end
			local ancestors = ancestorNamesLower(part)
			if isInSafeGroup(part, ancestors) then
				return false
			end
			if isProtectedGameplayZone(part, ancestors) then
				return false
			end
			if matchesHazardName(part, ancestors) then
				return true
			end
			return isInvisibleTriggerShape(part)
		end
		local function pathListOf(part)
			local parts = {}
			local current = part
			local depth = 0
			while current ~= nil and current ~= game and depth < 32 do
				local name = current == workspace and "Workspace" or nameOf(current)
				if name == "" then
					break
				end
				table.insert(parts, 1, name)
				if current == workspace then
					break
				end
				current = propOf(current, "Parent")
				depth += 1
			end
			return parts
		end
		local function pathKeyOf(part)
			local parts = pathListOf(part)
			if #parts == 0 then
				return ""
			end
			return table.concat(parts, PATH_SEP)
		end
		local function sizeSignatureOf(part)
			local size = propOf(part, "Size")
			if size == nil then
				return ""
			end
			local x = tonumber(propOf(size, "X"))
			local y = tonumber(propOf(size, "Y"))
			local z = tonumber(propOf(size, "Z"))
			if x == nil or y == nil or z == nil then
				return ""
			end
			return string.format("%.3f,%.3f,%.3f", x, y, z)
		end
		local hardcodedByPath = {}
		for _, entry in ipairs(HARDCODED) do
			hardcodedByPath[entry.path] = entry.size
		end
		local function isHardcodedHazard(part)
			if not isBasePart(part) then
				return false
			end
			local current = part
			local depth = 0
			while current ~= nil and current ~= game and depth < 12 do
				local name = string.lower(nameOf(current))
				if string.find(name, "anticontractor", 1, true) then
					return true
				end
				if current == workspace then
					break
				end
				current = propOf(current, "Parent")
				depth += 1
			end
			local expected = hardcodedByPath[pathKeyOf(part)]
			if expected ~= nil and sizeSignatureOf(part) == expected then
				return true
			end
			local size = propOf(part, "Size")
			if size ~= nil then
				local x = tonumber(propOf(size, "X"))
				local y = tonumber(propOf(size, "Y"))
				local z = tonumber(propOf(size, "Z"))
				if x ~= nil and y ~= nil and z ~= nil then
					if math.abs(x - 20.543) < 1.5 and math.abs(y - 0.001) < 0.05 and math.abs(z - 146.835) < 1.5 then
						return true
					end
					if math.abs(x - 146.835) < 1.5 and math.abs(y - 0.001) < 0.05 and math.abs(z - 20.543) < 1.5 then
						return true
					end
				end
			end
			return false
		end
		local function loadHazardCache()
			fileEntryOrder = {}
			fileEntrySet = {}
			learnedKeys = {}
			if not CacheSystem.available then
				return
			end
			local contents = CacheSystem.readFile(HAZARD_CACHE_PATH)
			if type(contents) ~= "string" then
				return
			end
			for line in contents:gmatch("[^\r\n]+") do
				local entryPlace, entryPath, entrySize = line:match("^([^|]+)|([^|]*)|([^|]*)$")
				if entryPlace and entryPath and entryPath ~= "" then
					entrySize = entrySize or ""
					local fullKey = entryPlace .. "|" .. entryPath .. "|" .. entrySize
					if not fileEntrySet[fullKey] then
						fileEntrySet[fullKey] = true
						fileEntryOrder[#fileEntryOrder + 1] = fullKey
					end
					if entryPlace == placeKey then
						learnedKeys[entryPath .. "|" .. entrySize] = true
					end
				end
			end
		end
		local function appendLearnedToCache(part)
			local pathKey = pathKeyOf(part)
			if pathKey == "" or not CacheSystem.available then
				return
			end
			local sizeSig = sizeSignatureOf(part)
			local fullKey = placeKey .. "|" .. pathKey .. "|" .. sizeSig
			if fileEntrySet[fullKey] then
				return
			end
			fileEntrySet[fullKey] = true
			fileEntryOrder[#fileEntryOrder + 1] = fullKey
			CacheSystem.writeFile(HAZARD_CACHE_PATH, table.concat(fileEntryOrder, "\n"))
		end
		local function isLearnedHazard(part)
			if not isBasePart(part) then
				return false
			end
			local pathKey = pathKeyOf(part)
			if pathKey == "" then
				return false
			end
			local sizeSig = sizeSignatureOf(part)
			if learnedKeys[pathKey .. "|" .. sizeSig] == true then
				return true
			end
			return learnedKeys[pathKey .. "|"] == true
		end


		local function blockPart(part, hideCollide)
			if part == nil then
				return
			end
			if blockedStore[part] == nil then
				local original = propOf(part, "CanTouch")
				if original == nil then
					original = true
				end
				local originalCollide = propOf(part, "CanCollide")
				if originalCollide == nil then
					originalCollide = true
				end
				blockedStore[part] = { canTouch = original == true, canCollide = originalCollide == true, hideCollide = hideCollide == true }
			end
			if hideCollide == true then
				blockedStore[part].hideCollide = true
			end
			pcall(function()
				part.CanTouch = false
				if blockedStore[part].hideCollide then
					part.CanCollide = false
				end
			end)
		end
		local function restoreAllBlocked()
			for part, original in pairs(blockedStore) do
				pcall(function()
					part.CanTouch = original.canTouch == true
					part.CanCollide = original.canCollide == true
				end)
			end
			blockedStore = setmetatable({}, { __mode = "k" })
		end
		local function blockBuiltinPart(part)
			if not isBasePart(part) then
				return
			end
			if builtinBlockedStore[part] == nil then
				local originalTouch = propOf(part, "CanTouch")
				if originalTouch == nil then
					originalTouch = true
				end
				local originalCollide = propOf(part, "CanCollide")
				if originalCollide == nil then
					originalCollide = true
				end
				builtinBlockedStore[part] = { canTouch = originalTouch == true, canCollide = originalCollide == true }
			end
			pcall(function()
				part.CanTouch = false
				part.CanCollide = false
			end)
		end
		local function restoreBuiltinBlocked()
			for part, original in pairs(builtinBlockedStore) do
				pcall(function()
					part.CanTouch = original.canTouch == true
					part.CanCollide = original.canCollide == true
				end)
			end
			builtinBlockedStore = setmetatable({}, { __mode = "k" })
		end
		local function classifyAndBlock(part)
			if not isBasePart(part) then
				return false
			end
			if isHardcodedHazard(part) then
				blockBuiltinPart(part)
				return true
			end
			if dynamicActive and (isLearnedHazard(part) or isHeuristicHazard(part)) then
				blockPart(part, isInvisibleTriggerShape(part))
				return true
			end
			return false
		end
		local function collectWorkspaceDescendants()
			local ok, descendants = pcall(function()
				return workspace:GetDescendants()
			end)
			if ok and type(descendants) == "table" then
				return descendants
			end
			local list = {}
			local stack = {}
			local okChildren, rootChildren = pcall(function()
				return workspace:GetChildren()
			end)
			if not okChildren or type(rootChildren) ~= "table" then
				return list
			end
			for _, child in ipairs(rootChildren) do
				stack[#stack + 1] = child
			end
			while #stack > 0 do
				local node = stack[#stack]
				stack[#stack] = nil
				list[#list + 1] = node
				local okNodeChildren, nodeChildren = pcall(function()
					return node:GetChildren()
				end)
				if okNodeChildren and type(nodeChildren) == "table" then
					for _, child in ipairs(nodeChildren) do
						stack[#stack + 1] = child
					end
				end
			end
			return list
		end
		local function scanWorkspace()
			for _, inst in ipairs(collectWorkspaceDescendants()) do
				classifyAndBlock(inst)
			end
		end
		local function startHardcodedGuard()
			if hardcodedConn ~= nil then
				return
			end
			for _, inst in ipairs(collectWorkspaceDescendants()) do
				if isHardcodedHazard(inst) then
					blockBuiltinPart(inst)
				end
			end
			local okConn, conn = pcall(function()
				return workspace.DescendantAdded:Connect(function(inst)
					if isHardcodedHazard(inst) then
						blockBuiltinPart(inst)
					end
				end)
			end)
			if okConn then
				hardcodedConn = conn
			end
			local okHeartbeat, hb = pcall(function()
				return RunService.Heartbeat:Connect(function(dt)
					hardcodedElapsed = hardcodedElapsed + (tonumber(dt) or 0)
					if hardcodedElapsed < 1 then
						return
					end
					hardcodedElapsed = 0
					for part in pairs(builtinBlockedStore) do
						if part.Parent ~= nil then
							pcall(function()
								if part.CanTouch ~= false then
									part.CanTouch = false
								end
								if part.CanCollide ~= false then
									part.CanCollide = false
								end
							end)
						end
					end
				end)
			end)
			if okHeartbeat then
				hardcodedHeartbeat = hb
			end
		end
		local function stopHardcodedGuard()
			if hardcodedConn then
				pcall(function()
					hardcodedConn:Disconnect()
				end)
				hardcodedConn = nil
			end
			if hardcodedHeartbeat then
				pcall(function()
					hardcodedHeartbeat:Disconnect()
				end)
				hardcodedHeartbeat = nil
			end
			restoreBuiltinBlocked()
		end


		local function isOwnCharacterPart(part)
			local char = currentCharacter or (LocalPlayer and LocalPlayer.Character)
			if not char or not isBasePart(part) then
				return false
			end
			if part == char then
				return true
			end
			local ok, result = pcall(function()
				return part:IsDescendantOf(char)
			end)
			return ok and result == true
		end
		local function isLearnableHazardCandidate(part)
			if not isBasePart(part) then
				return false
			end
			if isOwnCharacterPart(part) then
				return false
			end
			local ancestors = ancestorNamesLower(part)
			if isInSafeGroup(part, ancestors) then
				return false
			end
			if isInsideCharacterModel(part) then
				return false
			end
			if propOf(part, "Anchored") ~= true then
				return false
			end
			if hasChildNamed(part, "ProximityPrompt") or hasChildNamed(part, "ClickDetector") then
				return false
			end
			return hasChildNamed(part, "TouchInterest") or hasChildOfClass(part, "Script")
		end
		local function recordTouch(otherPart)
			if not dynamicActive or otherPart == nil or not isBasePart(otherPart) then
				return
			end
			if isOwnCharacterPart(otherPart) then
				return
			end
			if propOf(otherPart, "Anchored") ~= true then
				return
			end
			if not (hasChildNamed(otherPart, "TouchInterest") or hasChildOfClass(otherPart, "Script")) then
				return
			end
			local now = os.clock()
			local kept = {}
			for _, entry in ipairs(recentTouches) do
				if now - entry.time <= RECENT_TOUCH_KEEP then
					kept[#kept + 1] = entry
				end
			end
			kept[#kept + 1] = { part = otherPart, time = now }
			while #kept > 64 do
				table.remove(kept, 1)
			end
			recentTouches = kept
		end
		local function distanceToPartBounds(part, pos)
			local okBox, boxDist = pcall(function()
				local cf = part.CFrame
				local localPos = cf:PointToObjectSpace(pos)
				local size = part.Size
				local halfX, halfY, halfZ = size.X / 2, size.Y / 2, size.Z / 2
				local clamped = Vector3.new(
					math.clamp(localPos.X, -halfX, halfX),
					math.clamp(localPos.Y, -halfY, halfY),
					math.clamp(localPos.Z, -halfZ, halfZ)
				)
				local worldClamped = cf:PointToWorldSpace(clamped)
				return (worldClamped - pos).Magnitude
			end)
			if okBox and boxDist ~= nil then
				return boxDist
			end
			local okCenter, center = pcall(function()
				return part.Position
			end)
			if okCenter and center ~= nil then
				local okDist, dist = pcall(function()
					return (center - pos).Magnitude
				end)
				if okDist then
					return dist
				end
			end
			return nil
		end
		local function findNearbyHazardCandidate()
			local char = currentCharacter or (LocalPlayer and LocalPlayer.Character)
			if char == nil then
				return nil
			end
			local root = nil
			pcall(function()
				root = char:FindFirstChild("HumanoidRootPart")
					or char:FindFirstChild("Torso")
					or char:FindFirstChild("UpperTorso")
					or char.PrimaryPart
			end)
			if root == nil then
				return nil
			end
			local rootPos = nil
			pcall(function()
				rootPos = root.Position
			end)
			if rootPos == nil then
				return nil
			end
			local parts = nil
			local okParts, result = pcall(function()
				local params = nil
				if typeof(OverlapParams) ~= "nil" and OverlapParams then
					params = OverlapParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = { char }
					params.MaxParts = 60
				end
				return workspace:GetPartBoundsInRadius(rootPos, 6, params)
			end)
			if okParts and type(result) == "table" then
				parts = result
			end
			if not parts then
				return nil
			end
			local best, bestDist = nil, nil
			for _, part in ipairs(parts) do
				if isBasePart(part)
					and blockedStore[part] == nil
					and builtinBlockedStore[part] == nil
					and not isLearnedHazard(part)
					and isLearnableHazardCandidate(part)
				then
					local dist = distanceToPartBounds(part, rootPos)
					if dist ~= nil and dist <= 6 and (bestDist == nil or dist < bestDist) then
						best, bestDist = part, dist
					end
				end
			end
			return best
		end
		local function learnFromDamage(now, isDeath)
			local candidate = nil
			for index = #recentTouches, 1, -1 do
				local entry = recentTouches[index]
				if now - entry.time <= LEARN_WINDOW then
					local part = entry.part
					if isBasePart(part)
						and blockedStore[part] == nil
						and not isLearnedHazard(part)
						and isLearnableHazardCandidate(part)
					then
						candidate = part
						break
					end
				end
			end
			if candidate == nil and (isDeath or lastProximityLearn == nil or (now - lastProximityLearn) >= 0.5) then
				lastProximityLearn = now
				candidate = findNearbyHazardCandidate()
			end
			if candidate == nil then
				return
			end
			local pathKey = pathKeyOf(candidate)
			local sizeSig = sizeSignatureOf(candidate)
			learnedKeys[pathKey .. "|" .. sizeSig] = true
			blockPart(candidate, isInvisibleTriggerShape(candidate))
			appendLearnedToCache(candidate)
			recentTouches = {}
			RuntimeCleanups.notify("Blocked touch hazard: " .. nameOf(candidate))
		end
		local function handleHealthChanged(newHealth)
			if not dynamicActive then
				return
			end
			local value = tonumber(newHealth)
			if value == nil and currentHumanoid ~= nil then
				value = tonumber(propOf(currentHumanoid, "Health"))
			end
			if value == nil then
				return
			end
			local previous = lastHealth
			lastHealth = value
			if previous ~= nil and value < previous then
				learnFromDamage(os.clock(), value <= 0)
			end
		end
		local function handleDied()
			if not dynamicActive then
				return
			end
			learnFromDamage(os.clock(), true)
		end
		local function unbindCharacter()
			for _, conn in ipairs(characterConnections) do
				pcall(function()
					conn:Disconnect()
				end)
			end
			characterConnections = {}
			if charHealthConn then
				pcall(function()
					charHealthConn:Disconnect()
				end)
				charHealthConn = nil
			end
			if charDiedConn then
				pcall(function()
					charDiedConn:Disconnect()
				end)
				charDiedConn = nil
			end
			if charDescConn then
				pcall(function()
					charDescConn:Disconnect()
				end)
				charDescConn = nil
			end
			currentCharacter = nil
			currentHumanoid = nil
			lastHealth = nil
		end
		local function connectCharacterPart(part)
			if not isBasePart(part) then
				return
			end
			local ok, conn = pcall(function()
				return part.Touched:Connect(function(otherPart)
					recordTouch(otherPart)
				end)
			end)
			if ok and conn ~= nil then
				characterConnections[#characterConnections + 1] = conn
			end
		end
		local function bindCharacter(character)
			unbindCharacter()
			if character == nil then
				return
			end
			currentCharacter = character
			local okDesc, descendants = pcall(function()
				return character:GetDescendants()
			end)
			if okDesc and type(descendants) == "table" then
				for _, desc in ipairs(descendants) do
					if isBasePart(desc) then
						connectCharacterPart(desc)
					end
				end
			end
			local okAdded, descConn = pcall(function()
				return character.DescendantAdded:Connect(function(desc)
					if dynamicActive and isBasePart(desc) then
						connectCharacterPart(desc)
					end
				end)
			end)
			if okAdded then
				charDescConn = descConn
			end
			local okHum, hum = pcall(function()
				return character:FindFirstChildOfClass("Humanoid")
			end)
			if okHum and hum ~= nil then
				currentHumanoid = hum
				lastHealth = tonumber(propOf(hum, "Health"))
				local okHealth, healthConn = pcall(function()
					return hum.HealthChanged:Connect(function(newHealth)
						handleHealthChanged(newHealth)
					end)
				end)
				if okHealth then
					charHealthConn = healthConn
				end
				local okDied, diedConn = pcall(function()
					return hum.Died:Connect(function()
						handleDied()
					end)
				end)
				if okDied then
					charDiedConn = diedConn
				end
			else
				currentHumanoid = nil
				lastHealth = nil
			end
		end


		local function handleDescendantAdded(inst)
			if inst == nil then
				return
			end
			if isHardcodedHazard(inst) then
				blockBuiltinPart(inst)
			end
			if not dynamicActive then
				return
			end
			if isBasePart(inst) then
				classifyAndBlock(inst)
				return
			end
			local okChildren, children = pcall(function()
				return inst:GetChildren()
			end)
			if okChildren and type(children) == "table" then
				for _, child in ipairs(children) do
					if isBasePart(child) then
						classifyAndBlock(child)
					end
				end
			end
		end
		local function startDynamic()
			if dynamicActive then
				return
			end
			dynamicActive = true
			loadHazardCache()
			scanWorkspace()
			local okDesc, descConn = pcall(function()
				return workspace.DescendantAdded:Connect(handleDescendantAdded)
			end)
			if okDesc then
				descendantConn = descConn
			end
			rescanElapsed = 0
			local okRescan, rescanConnection = pcall(function()
				return RunService.Heartbeat:Connect(function(dt)
					if not dynamicActive then
						return
					end
					rescanElapsed = rescanElapsed + (tonumber(dt) or 0)
					if rescanElapsed < 1 then
						return
					end
					rescanElapsed = 0
					for part, entry in pairs(blockedStore) do
						if part.Parent ~= nil then
							pcall(function()
								if part.CanTouch ~= false then
									part.CanTouch = false
								end
								if type(entry) == "table" and entry.hideCollide and part.CanCollide ~= false then
									part.CanCollide = false
								end
							end)
						end
					end
				end)
			end)
			if okRescan then
				rescanConn = rescanConnection
			end
			local okChar, charConn = pcall(function()
				return LocalPlayer.CharacterAdded:Connect(function(character)
					if dynamicActive then
						bindCharacter(character)
					end
				end)
			end)
			if okChar then
				characterAddedConn = charConn
			end
			bindCharacter(LocalPlayer.Character)
		end
		local function stopDynamic()
			if not dynamicActive then
				return
			end
			dynamicActive = false
			if descendantConn then
				pcall(function()
					descendantConn:Disconnect()
				end)
				descendantConn = nil
			end
			if rescanConn then
				pcall(function()
					rescanConn:Disconnect()
				end)
				rescanConn = nil
			end
			if characterAddedConn then
				pcall(function()
					characterAddedConn:Disconnect()
				end)
				characterAddedConn = nil
			end
			unbindCharacter()
			recentTouches = {}
			lastHealth = nil
			restoreAllBlocked()
			learnedKeys = {}
			fileEntryOrder = {}
			fileEntrySet = {}
		end
		local function stopAll()
			stopDynamic()
			stopHardcodedGuard()
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want and not dynamicActive then
				startDynamic()
			elseif not want and dynamicActive then
				stopDynamic()
			end
		end)
		track(conn)

		startHardcodedGuard()
		RuntimeCleanups.touchHazards = stopAll
	end
	initTouchHazards()
end



-- MISC: Force Respawn, Force Respawn At Location, Auto Respawn At Death Location (ported from rose.lua).
do
	local function initRespawnRuntime()
		local forceModule = ModuleByName["Force Respawn"]
		local forceLocModule = ModuleByName["Force Respawn At Location"]
		local autoModule = ModuleByName["Auto Respawn At Death Location"]
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local RESPAWN_POSITION_HOLD = 0.5
		local RESPAWN_FLOW_TIMEOUT = 8
		local respawnToken = 0
		local respawnFlowActive = false
		local respawnFlowWaiting = false
		local respawnFlowOwner = nil
		local respawnLockCFrame = nil
		local respawnLockConn = nil
		local respawnAddedConn = nil
		local lastDeathCFrame = nil
		local suppressAutoDeathOnce = false
		local suppressedDeathChar = nil
		local autoHandledCharacter = nil
		local autoActive = false
		local autoWatcherConn = nil
		local autoRemovingConn = nil
		local autoLastCharacter = nil
		local autoLastAliveCFrame = nil
		local deathTrackerCharacter = nil
		local deathTrackerConn = nil
		local healthTrackerConn = nil

		local function getCharacter()
			if LocalPlayer == nil then
				return nil
			end
			local ok, char = pcall(function()
				return LocalPlayer.Character
			end)
			if ok then
				return char
			end
			return nil
		end
		local function getHumanoid(character)
			if character == nil then
				return nil
			end
			local ok, hum = pcall(function()
				return character:FindFirstChildOfClass("Humanoid")
			end)
			if ok then
				return hum
			end
			return nil
		end
		local function getRoot(character, hum)
			if character == nil then
				return nil
			end
			local ok, root = pcall(function()
				return character:FindFirstChild("HumanoidRootPart")
			end)
			if ok and root ~= nil then
				return root
			end
			if hum ~= nil then
				local okRoot, humRoot = pcall(function()
					return hum.RootPart
				end)
				if okRoot then
					return humRoot
				end
			end
			return nil
		end
		local function readNumber(object, property, fallback)
			if object == nil then
				return fallback
			end
			local ok, value = pcall(function()
				return object[property]
			end)
			value = tonumber(ok and value or nil)
			if value == nil then
				return fallback
			end
			return value
		end
		local function getRespawnRemote()
			local okRemotes, remotes = pcall(function()
				return ReplicatedStorage:FindFirstChild("Remotes")
			end)
			if not okRemotes or remotes == nil then
				return nil
			end
			local okRemote, remote = pcall(function()
				return remotes:FindFirstChild("Respawn")
			end)
			if okRemote then
				return remote
			end
			return nil
		end
		local function fireRespawnRemote()
			local remote = getRespawnRemote()
			if remote == nil then
				return false
			end
			local ok = pcall(function()
				remote:FireServer()
			end)
			return ok
		end
		local function readRootCFrame(character, hum)
			local root = getRoot(character, hum)
			if root == nil then
				return nil
			end
			local ok, cf = pcall(function()
				return root.CFrame
			end)
			if ok then
				return cf
			end
			return nil
		end
		local function makeUprightCFrame(cf)
			if cf == nil then
				return nil
			end
			local okPos, pos = pcall(function()
				return cf.Position
			end)
			if not okPos or pos == nil then
				return nil
			end
			local okLook, look = pcall(function()
				return cf.LookVector
			end)
			if okLook and look ~= nil then
				local flat = Vector3.new(look.X, 0, look.Z)
				if flat.Magnitude > 0.001 then
					return CFrame.new(pos, pos + flat.Unit)
				end
			end
			return CFrame.new(pos)
		end
		local function applyRespawnLock()
			if not respawnFlowActive or respawnLockCFrame == nil then
				return
			end
			local char = getCharacter()
			if char == nil then
				return
			end
			local hum = getHumanoid(char)
			local root = getRoot(char, hum)
			if root == nil then
				return
			end
			pcall(function()
				root.CFrame = respawnLockCFrame
			end)
			pcall(function()
				root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end)
			pcall(function()
				root.Velocity = Vector3.new(0, 0, 0)
			end)
		end
		local function stopRespawnFlow()
			respawnToken += 1
			respawnFlowActive = false
			respawnFlowWaiting = false
			respawnFlowOwner = nil
			respawnLockCFrame = nil
			if respawnLockConn ~= nil then
				local conn = respawnLockConn
				respawnLockConn = nil
				pcall(function()
					conn:Disconnect()
				end)
			end
			if respawnAddedConn ~= nil then
				local conn = respawnAddedConn
				respawnAddedConn = nil
				pcall(function()
					conn:Disconnect()
				end)
			end
		end
		local startRespawnAtLocationFlow
		local autoTryTrigger
		local function handleTrackedDeath(character)
			local char = character or getCharacter()
			local cf = nil
			if char ~= nil then
				cf = makeUprightCFrame(readRootCFrame(char, getHumanoid(char)))
			end
			if cf ~= nil then
				lastDeathCFrame = cf
			end
			if suppressAutoDeathOnce then
				suppressAutoDeathOnce = false
				return
			end
			if autoActive and autoTryTrigger ~= nil then
				autoTryTrigger(char, cf)
			end
		end
		local function refreshDeathTracker()
			local char = getCharacter()
			if deathTrackerCharacter == char and deathTrackerConn ~= nil then
				return
			end
			if deathTrackerConn ~= nil then
				local conn = deathTrackerConn
				deathTrackerConn = nil
				pcall(function()
					conn:Disconnect()
				end)
			end
			if healthTrackerConn ~= nil then
				local conn = healthTrackerConn
				healthTrackerConn = nil
				pcall(function()
					conn:Disconnect()
				end)
			end
			deathTrackerCharacter = char
			if char == nil then
				return
			end
			local hum = getHumanoid(char)
			if hum == nil then
				return
			end
			local okSignal, diedSignal = pcall(function()
				return hum.Died
			end)
			if okSignal and diedSignal ~= nil and diedSignal.Connect ~= nil then
				deathTrackerConn = diedSignal:Connect(function()
					handleTrackedDeath(char)
				end)
			end
			local okHealthSignal, healthSignal = pcall(function()
				return hum.HealthChanged
			end)
			if okHealthSignal and healthSignal ~= nil and healthSignal.Connect ~= nil then
				healthTrackerConn = healthSignal:Connect(function(health)
					local newHealth = tonumber(health)
					if newHealth ~= nil and newHealth <= 0 then
						handleTrackedDeath(char)
					end
				end)
			end
		end


		autoTryTrigger = function(character, cframeOverride)
			if not autoActive or respawnFlowActive then
				return
			end
			if character ~= nil then
				if suppressedDeathChar ~= nil and character == suppressedDeathChar then
					return
				end
				if autoHandledCharacter ~= nil and character == autoHandledCharacter then
					return
				end
			end
			local cf = cframeOverride or lastDeathCFrame or autoLastAliveCFrame
			if cf == nil then
				return
			end
			cf = makeUprightCFrame(cf) or cf
			lastDeathCFrame = cf
			if character ~= nil then
				autoHandledCharacter = character
			end
			if startRespawnAtLocationFlow ~= nil then
				startRespawnAtLocationFlow(cf, false, "auto")
			end
		end
		startRespawnAtLocationFlow = function(cframe, killFirst, owner)
			if cframe == nil then
				return false
			end
			stopRespawnFlow()
			local token = respawnToken
			respawnFlowActive = true
			respawnFlowWaiting = true
			respawnFlowOwner = owner or "manual"
			respawnLockCFrame = cframe
			refreshDeathTracker()
			if LocalPlayer ~= nil and LocalPlayer.CharacterAdded ~= nil and LocalPlayer.CharacterAdded.Connect ~= nil then
				respawnAddedConn = LocalPlayer.CharacterAdded:Connect(function()
					if not respawnFlowActive or token ~= respawnToken then
						return
					end
					respawnFlowWaiting = false
					if respawnAddedConn ~= nil then
						local conn = respawnAddedConn
						respawnAddedConn = nil
						pcall(function()
							conn:Disconnect()
						end)
					end
					applyRespawnLock()
					task.delay(RESPAWN_POSITION_HOLD, function()
						if not respawnFlowActive or token ~= respawnToken then
							return
						end
						stopRespawnFlow()
					end)
				end)
			end
			respawnLockConn = RunService.Heartbeat:Connect(function()
				if not respawnFlowActive or token ~= respawnToken then
					return
				end
				applyRespawnLock()
			end)
			applyRespawnLock()
			if killFirst then
				suppressAutoDeathOnce = true
				local char = getCharacter()
				suppressedDeathChar = char
				local hum = getHumanoid(char)
				if hum ~= nil then
					pcall(function()
						hum.Health = 0
					end)
				end
				task.delay(1, function()
					suppressAutoDeathOnce = false
				end)
			end
			fireRespawnRemote()
			for _, retryDelay in ipairs({ 0.4, 0.8, 1.4 }) do
				task.delay(retryDelay, function()
					if not respawnFlowActive or token ~= respawnToken or not respawnFlowWaiting then
						return
					end
					fireRespawnRemote()
				end)
			end
			task.delay(RESPAWN_FLOW_TIMEOUT, function()
				if respawnFlowActive and token == respawnToken then
					stopRespawnFlow()
				end
			end)
			return true
		end
		local function forceRespawnNormal()
			stopRespawnFlow()
			refreshDeathTracker()
			local char = getCharacter()
			local hum = getHumanoid(char)
			if hum ~= nil and readNumber(hum, "Health", 0) > 0 then
				suppressAutoDeathOnce = true
				suppressedDeathChar = char
				pcall(function()
					hum.Health = 0
				end)
				task.delay(0.5, function()
					suppressAutoDeathOnce = false
				end)
			end
			fireRespawnRemote()
		end
		local function forceRespawnAtLocation()
			refreshDeathTracker()
			local char = getCharacter()
			local hum = getHumanoid(char)
			local root = getRoot(char, hum)
			local targetCFrame = nil
			local killFirst = false
			if hum ~= nil and readNumber(hum, "Health", 0) > 0 then
				targetCFrame = makeUprightCFrame(readRootCFrame(char, hum))
				killFirst = targetCFrame ~= nil
			end
			if targetCFrame == nil and lastDeathCFrame ~= nil then
				targetCFrame = lastDeathCFrame
				killFirst = false
			end
			if targetCFrame == nil and root ~= nil then
				targetCFrame = makeUprightCFrame(readRootCFrame(char, hum))
				killFirst = false
			end
			if targetCFrame == nil then
				RuntimeCleanups.notify("No respawn location available.")
				return
			end
			if not startRespawnAtLocationFlow(targetCFrame, killFirst, "manual") then
				RuntimeCleanups.notify("Unable to respawn at location.")
			end
		end
		local function stopAutoWatcher()
			if autoWatcherConn ~= nil then
				local conn = autoWatcherConn
				autoWatcherConn = nil
				pcall(function()
					conn:Disconnect()
				end)
			end
			if autoRemovingConn ~= nil then
				local conn = autoRemovingConn
				autoRemovingConn = nil
				pcall(function()
					conn:Disconnect()
				end)
			end
			autoLastCharacter = nil
			autoLastAliveCFrame = nil
		end
		local function startAutoWatcher()
			if autoWatcherConn ~= nil then
				return
			end
			autoLastCharacter = nil
			autoLastAliveCFrame = nil
			autoWatcherConn = RunService.Heartbeat:Connect(function()
				if not autoActive then
					return
				end
				local char = getCharacter()
				if char ~= autoLastCharacter then
					if suppressedDeathChar ~= nil and suppressedDeathChar ~= char then
						suppressedDeathChar = nil
					end
					autoLastCharacter = char
					autoLastAliveCFrame = nil
					refreshDeathTracker()
				end
				if char == nil then
					return
				end
				local hum = getHumanoid(char)
				if hum == nil then
					return
				end
				local health = readNumber(hum, "Health", 100)
				if health <= 0 then
					local cf = makeUprightCFrame(readRootCFrame(char, hum)) or lastDeathCFrame or autoLastAliveCFrame
					if autoTryTrigger ~= nil then
						autoTryTrigger(char, cf)
					end
				else
					local cf = makeUprightCFrame(readRootCFrame(char, hum))
					if cf ~= nil then
						autoLastAliveCFrame = cf
					end
				end
			end)
			if LocalPlayer ~= nil and LocalPlayer.CharacterRemoving ~= nil and LocalPlayer.CharacterRemoving.Connect ~= nil then
				autoRemovingConn = LocalPlayer.CharacterRemoving:Connect(function(oldChar)
					if not autoActive or oldChar == nil or respawnFlowActive then
						return
					end
					local cf = makeUprightCFrame(readRootCFrame(oldChar, getHumanoid(oldChar)))
						or lastDeathCFrame
						or autoLastAliveCFrame
					if autoTryTrigger ~= nil then
						autoTryTrigger(oldChar, cf)
					end
				end)
			end
		end
		local function setAutoActive(value)
			value = value == true
			if value == autoActive then
				return
			end
			autoActive = value
			if value then
				refreshDeathTracker()
				startAutoWatcher()
			else
				if respawnFlowActive and respawnFlowOwner == "auto" then
					stopRespawnFlow()
				end
				stopAutoWatcher()
			end
		end

		if forceModule then
			forceModule.actionOnly = true
			forceModule.onTrigger = function()
				if autoActive then
					forceRespawnAtLocation()
				else
					forceRespawnNormal()
				end
			end
		end
		if forceLocModule then
			forceLocModule.actionOnly = true
			forceLocModule.onTrigger = function()
				forceRespawnAtLocation()
			end
		end
		local conn = RunService.Heartbeat:Connect(function()
			setAutoActive(RuntimeCleanups.moduleActive(autoModule))
		end)
		track(conn)
		RuntimeCleanups.respawn = function()
			autoActive = false
			stopAutoWatcher()
			stopRespawnFlow()
			if deathTrackerConn then
				pcall(function()
					deathTrackerConn:Disconnect()
				end)
				deathTrackerConn = nil
			end
			if healthTrackerConn then
				pcall(function()
					healthTrackerConn:Disconnect()
				end)
				healthTrackerConn = nil
			end
		end
	end
	initRespawnRuntime()
end


-- COMBAT: Crowbar Attack Mode + Remove Knife Cooldown (ported from rose.lua).
do
	local function initCombatRuntime()
		local crowbarModule = ModuleByName["Crowbar Attack Mode"]
		local knifeModule = ModuleByName["Remove Knife Cooldown"]

		local function getCharacter()
			if LocalPlayer == nil then
				return nil
			end
			local ok, char = pcall(function()
				return LocalPlayer.Character
			end)
			if ok then
				return char
			end
			return nil
		end
		local function getHumanoid(character)
			if character == nil then
				return nil
			end
			local ok, hum = pcall(function()
				return character:FindFirstChildOfClass("Humanoid")
			end)
			if ok then
				return hum
			end
			return nil
		end
		local function isTool(instance)
			if instance == nil then
				return false
			end
			local ok, result = pcall(function()
				return instance:IsA("Tool")
			end)
			return ok and result == true
		end
		local function findTool(names)
			local containers = {}
			local char = getCharacter()
			if char ~= nil then
				containers[#containers + 1] = char
			end
			if LocalPlayer ~= nil then
				local ok, backpack = pcall(function()
					return LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:FindFirstChild("Backpack")
				end)
				if ok and backpack ~= nil then
					containers[#containers + 1] = backpack
				end
			end
			for _, container in ipairs(containers) do
				for _, toolName in ipairs(names) do
					local ok, child = pcall(function()
						return container:FindFirstChild(toolName)
					end)
					if ok and isTool(child) then
						return child
					end
				end
			end
			return nil
		end
		local function readNumber(object, property, fallback)
			if object == nil then
				return fallback
			end
			local ok, value = pcall(function()
				return object[property]
			end)
			value = tonumber(ok and value or nil)
			if value == nil then
				return fallback
			end
			return value
		end
		local function getMouse()
			if LocalPlayer == nil then
				return nil
			end
			local ok, mouse = pcall(function()
				return LocalPlayer:GetMouse()
			end)
			if ok then
				return mouse
			end
			return nil
		end
		local function fireToolRemote(tool, command)
			if tool == nil then
				return false
			end
			local ok, remote = pcall(function()
				return tool:FindFirstChild("inn")
			end)
			if not ok or remote == nil then
				return false
			end
			local okFire = pcall(function()
				remote:FireServer(command)
			end)
			return okFire
		end
		local function loadToolAnimation(character, tool, animName)
			if tool == nil or character == nil then
				return nil
			end
			local okAnim, anim = pcall(function()
				return tool:FindFirstChild(animName)
			end)
			if not okAnim or anim == nil then
				return nil
			end
			local hum = getHumanoid(character)
			if hum == nil then
				return nil
			end
			local okAnimator, animator = pcall(function()
				return hum:FindFirstChildOfClass("Animator")
			end)
			local okTrack, track = pcall(function()
				if okAnimator and animator ~= nil then
					return animator:LoadAnimation(anim)
				end
				return hum:LoadAnimation(anim)
			end)
			if okTrack then
				return track
			end
			return nil
		end
		local function playTrack(track, ...)
			if track == nil then
				return
			end
			local args = table.pack(...)
			pcall(function()
				track:Play(table.unpack(args, 1, args.n))
			end)
		end
		local function stopTrack(track, ...)
			if track == nil then
				return
			end
			local args = table.pack(...)
			pcall(function()
				track:Stop(table.unpack(args, 1, args.n))
			end)
		end
		local function stopTracks(tracks)
			if type(tracks) ~= "table" then
				return
			end
			for _, track in pairs(tracks) do
				stopTrack(track)
			end
		end
		local function disableToolScript(tool, restoredScripts)
			if tool == nil or restoredScripts == nil or restoredScripts[tool] ~= nil then
				return
			end
			local ok, scriptObj = pcall(function()
				return tool:FindFirstChild("LocalScript")
			end)
			if not ok or scriptObj == nil then
				return
			end
			local okClass, isLocal = pcall(function()
				return scriptObj:IsA("LocalScript")
			end)
			if not okClass or not isLocal then
				return
			end
			local okDisabled, wasDisabled = pcall(function()
				return scriptObj.Disabled
			end)
			restoredScripts[tool] = {
				script = scriptObj,
				disabled = okDisabled and wasDisabled == true or false,
			}
			pcall(function()
				scriptObj.Disabled = true
			end)
		end
		local function restoreToolScripts(restoredScripts)
			if type(restoredScripts) ~= "table" then
				return
			end
			for _, entry in pairs(restoredScripts) do
				if entry and entry.script then
					pcall(function()
						if entry.script.Parent ~= nil then
							entry.script.Disabled = entry.disabled == true
						end
					end)
				end
			end
			for key in pairs(restoredScripts) do
				restoredScripts[key] = nil
			end
		end
		local function renameTool(tool, targetName, renamedTools, fallbackOriginal)
			if tool == nil or targetName == nil or renamedTools == nil then
				return
			end
			if renamedTools[tool] == nil then
				local okName, currentName = pcall(function()
					return tool.Name
				end)
				if not okName then
					return
				end
				if currentName == targetName and fallbackOriginal ~= nil then
					renamedTools[tool] = fallbackOriginal
				else
					renamedTools[tool] = currentName
				end
			end
			pcall(function()
				if tool.Name ~= targetName then
					tool.Name = targetName
				end
			end)
		end
		local function restoreToolNames(renamedTools)
			if type(renamedTools) ~= "table" then
				return
			end
			for tool, originalName in pairs(renamedTools) do
				if tool ~= nil and originalName ~= nil then
					pcall(function()
						if tool.Parent ~= nil then
							tool.Name = originalName
						end
					end)
				end
			end
			for key in pairs(renamedTools) do
				renamedTools[key] = nil
			end
		end
		local function disconnectAll(connections)
			if type(connections) ~= "table" then
				return
			end
			for _, conn in ipairs(connections) do
				if conn ~= nil then
					pcall(function()
						conn:Disconnect()
					end)
				end
			end
			for index = #connections, 1, -1 do
				connections[index] = nil
			end
		end


		local crowbar = {
			active = false, attacking = false, swingBusy = false, token = 0,
			tool = nil, character = nil, swingTrack = nil, restoredScripts = {}, renamedTools = {}, connections = {},
		}
		local function crowbarResetSwing()
			crowbar.token += 1
			crowbar.swingBusy = false
			stopTrack(crowbar.swingTrack)
		end
		local function crowbarEnsureTool()
			if not crowbar.active then
				return nil, nil, nil
			end
			local tool = findTool({ "Crowbar", "OP Crowbar" })
			local char = getCharacter()
			if tool ~= nil then
				disableToolScript(tool, crowbar.restoredScripts)
				renameTool(tool, "OP Crowbar", crowbar.renamedTools, "Crowbar")
			end
			if tool ~= crowbar.tool or char ~= crowbar.character then
				crowbarResetSwing()
				crowbar.tool = tool
				crowbar.character = char
				crowbar.swingTrack = (tool ~= nil and char ~= nil) and loadToolAnimation(char, tool, "swing") or nil
			elseif crowbar.swingTrack == nil and tool ~= nil and char ~= nil then
				crowbar.swingTrack = loadToolAnimation(char, tool, "swing")
			end
			local hum = nil
			if tool ~= nil and char ~= nil and tool.Parent == char then
				hum = getHumanoid(char)
			end
			return tool, char, hum
		end
		local function startCrowbar()
			if crowbar.active then
				return
			end
			crowbar.active = true
			crowbarEnsureTool()
			local mouse = getMouse()
			if mouse ~= nil then
				if mouse.Button1Down ~= nil then
					table.insert(crowbar.connections, mouse.Button1Down:Connect(function()
						if not crowbar.active then
							return
						end
						local tool, char = crowbarEnsureTool()
						if tool ~= nil and char ~= nil and tool.Parent == char then
							crowbar.attacking = true
						end
					end))
				end
				if mouse.Button1Up ~= nil then
					table.insert(crowbar.connections, mouse.Button1Up:Connect(function()
						crowbar.attacking = false
					end))
				end
			end
			if UserInputService ~= nil and UserInputService.InputEnded ~= nil then
				table.insert(crowbar.connections, UserInputService.InputEnded:Connect(function(input)
					if input ~= nil and input.UserInputType == Enum.UserInputType.MouseButton1 then
						crowbar.attacking = false
					end
				end))
			end
			table.insert(crowbar.connections, RunService.RenderStepped:Connect(function()
				if not crowbar.active then
					return
				end
				local tool, char, hum = crowbarEnsureTool()
				if tool == nil or char == nil or hum == nil or tool.Parent ~= char then
					if crowbar.attacking then
						crowbar.attacking = false
					end
					if crowbar.swingBusy then
						crowbarResetSwing()
					end
					return
				end
				if readNumber(hum, "Health", 100) <= 0 then
					crowbar.attacking = false
					crowbarResetSwing()
					return
				end
				if crowbar.attacking and not crowbar.swingBusy then
					crowbar.swingBusy = true
					fireToolRemote(tool, "swing")
					playTrack(crowbar.swingTrack)
					local token = crowbar.token + 1
					crowbar.token = token
					task.delay(0.05, function()
						if not crowbar.active or token ~= crowbar.token then
							return
						end
						stopTrack(crowbar.swingTrack)
						crowbar.swingBusy = false
					end)
				end
			end))
		end
		local function stopCrowbar()
			if not crowbar.active and next(crowbar.connections) == nil and next(crowbar.restoredScripts) == nil and next(crowbar.renamedTools) == nil then
				return
			end
			crowbar.active = false
			disconnectAll(crowbar.connections)
			crowbar.attacking = false
			crowbarResetSwing()
			restoreToolNames(crowbar.renamedTools)
			restoreToolScripts(crowbar.restoredScripts)
			crowbar.tool = nil
			crowbar.character = nil
			crowbar.swingTrack = nil
		end

		local knife = {
			active = false, attacking = false, rotating = false, stabToggle = false, token = 0,
			tool = nil, character = nil, tracks = {}, animTool = nil, animChar = nil, animLoaded = false,
			wasEquipped = false, restoredScripts = {}, connections = {},
		}
		local function knifeClearTracks()
			stopTracks(knife.tracks)
			knife.tracks = {}
			knife.animTool = nil
			knife.animChar = nil
			knife.animLoaded = false
		end
		local function knifeEnsureAnimations(tool, char)
			if tool == nil or char == nil or getHumanoid(char) == nil then
				if next(knife.tracks) ~= nil then
					knifeClearTracks()
				end
				return
			end
			if knife.animLoaded and knife.animTool == tool and knife.animChar == char then
				return
			end
			knifeClearTracks()
			knife.animTool = tool
			knife.animChar = char
			knife.animLoaded = true
			knife.tracks = {
				stab = loadToolAnimation(char, tool, "stab"),
				stab2 = loadToolAnimation(char, tool, "stab2"),
				runlunge = loadToolAnimation(char, tool, "runlunge"),
				rotation = loadToolAnimation(char, tool, "rotation"),
			}
		end
		local function knifeEnsureTool()
			if not knife.active then
				return nil, nil, nil
			end
			local tool = findTool({ "Knife" })
			local char = getCharacter()
			if tool ~= nil then
				disableToolScript(tool, knife.restoredScripts)
			end
			if tool ~= knife.tool or char ~= knife.character then
				knifeClearTracks()
				knife.tool = tool
				knife.character = char
				knife.wasEquipped = false
			end
			knifeEnsureAnimations(tool, char)
			local hum = nil
			if tool ~= nil and char ~= nil and tool.Parent == char then
				hum = getHumanoid(char)
			end
			return tool, char, hum
		end
		local function knifeAttack(hum, token)
			local tracks = knife.tracks
			if readNumber(hum, "WalkSpeed", 16) < 10 then
				local useStab = knife.stabToggle
				knife.stabToggle = not knife.stabToggle
				if useStab then
					fireToolRemote(knife.tool, "stab")
					playTrack(tracks.stab)
				else
					fireToolRemote(knife.tool, "stab2")
					playTrack(tracks.stab2)
				end
				task.delay(0.05, function()
					if not knife.active or knife.token ~= token then
						return
					end
					stopTrack(tracks.stab)
					stopTrack(tracks.stab2)
				end)
			else
				fireToolRemote(knife.tool, "runlunge")
				playTrack(tracks.runlunge)
				task.delay(0.05, function()
					if not knife.active or knife.token ~= token then
						return
					end
					stopTrack(tracks.runlunge)
				end)
			end
		end
		local function knifeRotation(token)
			local tracks = knife.tracks
			fireToolRemote(knife.tool, "rot")
			playTrack(tracks.rotation, 0.1)
			task.delay(0.05, function()
				if not knife.active or knife.token ~= token then
					return
				end
				stopTrack(tracks.rotation)
			end)
		end
		local function startKnife()
			if knife.active then
				return
			end
			knife.active = true
			knife.token += 1
			knife.stabToggle = false
			knife.attacking = false
			knife.rotating = false
			knifeEnsureTool()
			local mouse = getMouse()
			if mouse ~= nil then
				if mouse.Button1Down ~= nil then
					table.insert(knife.connections, mouse.Button1Down:Connect(function()
						if not knife.active then
							return
						end
						local tool, char = knifeEnsureTool()
						if tool ~= nil and char ~= nil and tool.Parent == char then
							knife.attacking = true
						end
					end))
				end
				if mouse.Button1Up ~= nil then
					table.insert(knife.connections, mouse.Button1Up:Connect(function()
						knife.attacking = false
					end))
				end
			end
			table.insert(knife.connections, UserInputService.InputBegan:Connect(function(input, processed)
				if processed or not knife.active then
					return
				end
				local key = input and input.KeyCode and input.KeyCode.Name
				if key ~= "R" then
					return
				end
				local tool, char = knifeEnsureTool()
				if tool ~= nil and char ~= nil and tool.Parent == char then
					knife.rotating = true
				end
			end))
			table.insert(knife.connections, UserInputService.InputEnded:Connect(function(input)
				local key = input and input.KeyCode and input.KeyCode.Name
				if key == "R" then
					knife.rotating = false
				end
			end))
			table.insert(knife.connections, RunService.RenderStepped:Connect(function()
				if not knife.active then
					return
				end
				local tool, char, hum = knifeEnsureTool()
				local equipped = tool ~= nil and char ~= nil and tool.Parent == char
				if knife.wasEquipped and not equipped then
					knife.attacking = false
					knife.rotating = false
					stopTracks(knife.tracks)
				end
				knife.wasEquipped = equipped
				if not equipped or hum == nil then
					return
				end
				if readNumber(hum, "Health", 100) <= 0 then
					return
				end
				if knife.attacking then
					knifeAttack(hum, knife.token)
				end
				if knife.rotating then
					knifeRotation(knife.token)
				end
			end))
		end
		local function stopKnife()
			if not knife.active and next(knife.connections) == nil and next(knife.restoredScripts) == nil then
				return
			end
			knife.active = false
			knife.token += 1
			disconnectAll(knife.connections)
			knife.attacking = false
			knife.rotating = false
			knife.wasEquipped = false
			knifeClearTracks()
			restoreToolScripts(knife.restoredScripts)
			knife.tool = nil
			knife.character = nil
		end

		local conn = RunService.Heartbeat:Connect(function()
			if RuntimeCleanups.moduleActive(crowbarModule) then
				if not crowbar.active then
					startCrowbar()
				end
			elseif crowbar.active then
				stopCrowbar()
			end
			if RuntimeCleanups.moduleActive(knifeModule) then
				if not knife.active then
					startKnife()
				end
			elseif knife.active then
				stopKnife()
			end
		end)
		track(conn)
		RuntimeCleanups.combatTools = function()
			stopCrowbar()
			stopKnife()
		end
	end
	initCombatRuntime()
end



-- WORLD: Door Black Hole (ported from rose.lua).
do
	local function initDoorBlackHole()
		local module = ModuleByName["Door Black Hole"]
		local controller = {
			active = false, folder = nil, part = nil, attachment = nil,
			connections = {}, forced = setmetatable({}, { __mode = "k" }),
			target = nil, savedRadius = {},
		}
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local function getMouse()
			if LocalPlayer == nil then
				return nil
			end
			local ok, mouse = pcall(function()
				return LocalPlayer:GetMouse()
			end)
			if ok then
				return mouse
			end
			return nil
		end
		local function fireRespawnRemote()
			local okRemotes, remotes = pcall(function()
				return ReplicatedStorage:FindFirstChild("Remotes")
			end)
			if not okRemotes or remotes == nil then
				return false
			end
			local okRemote, remote = pcall(function()
				return remotes:FindFirstChild("Respawn")
			end)
			if not okRemote or remote == nil then
				return false
			end
			local ok = pcall(function()
				remote:FireServer()
			end)
			return ok
		end
		local function isForceablePart(v)
			if v == nil then
				return false
			end
			local ok, result = pcall(function()
				if not v:IsA("Part") or v.Anchored then
					return false
				end
				local parent = v.Parent
				if parent == nil then
					return false
				end
				if parent:FindFirstChild("Humanoid") ~= nil or parent:FindFirstChild("Head") ~= nil then
					return false
				end
				return v.Name ~= "Handle"
			end)
			return ok and result == true
		end
		local function forcePart(v)
			if not controller.active or not isForceablePart(v) then
				return
			end
			if controller.forced[v] ~= nil or controller.attachment == nil then
				return
			end
			local entry = {}
			local okSetup = pcall(function()
				for _, child in ipairs(v:GetChildren()) do
					if child:IsA("BodyAngularVelocity") or child:IsA("BodyForce") or child:IsA("BodyGyro")
						or child:IsA("BodyPosition") or child:IsA("BodyThrust") or child:IsA("BodyVelocity")
						or child:IsA("RocketPropulsion")
					then
						child:Destroy()
					end
				end
				for _, name in ipairs({ "Attachment", "AlignPosition", "Torque" }) do
					local existing = v:FindFirstChild(name)
					if existing then
						existing:Destroy()
					end
				end
				entry.collided = v.CanCollide
				v.CanCollide = false
				local torque = Instance.new("Torque")
				torque.Torque = Vector3.new(100000, 100000, 100000)
				torque.Parent = v
				local alignPosition = Instance.new("AlignPosition")
				alignPosition.MaxForce = 9999999999999999
				alignPosition.MaxVelocity = math.huge
				alignPosition.Responsiveness = 200
				alignPosition.Parent = v
				local attachment2 = Instance.new("Attachment")
				attachment2.Parent = v
				torque.Attachment0 = attachment2
				alignPosition.Attachment0 = attachment2
				alignPosition.Attachment1 = controller.attachment
				entry.torque = torque
				entry.alignPosition = alignPosition
				entry.attachment = attachment2
			end)
			if okSetup then
				controller.forced[v] = entry
			end
		end
		local function updateTarget()
			local mouse = getMouse()
			if mouse == nil then
				return
			end
			local okHit, hit = pcall(function()
				return mouse.Hit
			end)
			if not okHit or hit == nil then
				return
			end
			local okTarget, newTarget = pcall(function()
				return hit + Vector3.new(0, 5, 0)
			end)
			if okTarget and newTarget ~= nil then
				controller.target = newTarget
			end
		end
		local function applySimulationRadius()
			if not controller.active then
				return
			end
			if typeof(settings) == "function" then
				pcall(function()
					settings().Physics.AllowSleep = false
				end)
			end
			local okPlayers, players = pcall(function()
				return Players:GetPlayers()
			end)
			if okPlayers and type(players) == "table" then
				for _, pl in ipairs(players) do
					if pl ~= LocalPlayer then
						pcall(function()
							if controller.savedRadius[pl] == nil then
								local original = pl.MaximumSimulationRadius
								controller.savedRadius[pl] = { hasValue = original ~= nil, value = original }
							end
							pl.MaximumSimulationRadius = 0
						end)
						if typeof(sethiddenproperty) == "function" then
							pcall(sethiddenproperty, pl, "SimulationRadius", 0)
						end
					end
				end
			end
			if LocalPlayer ~= nil then
				pcall(function()
					LocalPlayer.MaximumSimulationRadius = math.huge
				end)
			end
			if typeof(setsimulationradius) == "function" then
				pcall(setsimulationradius, math.huge)
			end
		end
		local function scanExistingParts()
			local okDesc, descendants = pcall(function()
				return workspace:GetDescendants()
			end)
			if okDesc and type(descendants) == "table" then
				for _, v in ipairs(descendants) do
					forcePart(v)
				end
				return
			end
			local stack = {}
			local okChildren, rootChildren = pcall(function()
				return workspace:GetChildren()
			end)
			if okChildren and type(rootChildren) == "table" then
				for _, c in ipairs(rootChildren) do
					stack[#stack + 1] = c
				end
			end
			while #stack > 0 do
				local node = stack[#stack]
				stack[#stack] = nil
				forcePart(node)
				local okNodeChildren, nodeChildren = pcall(function()
					return node:GetChildren()
				end)
				if okNodeChildren and type(nodeChildren) == "table" then
					for _, c in ipairs(nodeChildren) do
						stack[#stack + 1] = c
					end
				end
			end
		end
		local function start()
			if controller.active then
				return
			end
			controller.active = true
			controller.forced = setmetatable({}, { __mode = "k" })
			controller.savedRadius = {}
			controller.target = nil
			controller.connections = {}
			local okFolder = pcall(function()
				local folder = Instance.new("Folder")
				folder.Name = "Banana_DoorBlackHole"
				folder.Parent = workspace
				controller.folder = folder
				local part = Instance.new("Part")
				part.Name = "BlackHolePoint"
				part.Anchored = true
				part.CanCollide = false
				part.Transparency = 1
				part.Size = Vector3.new(1, 1, 1)
				part.Parent = folder
				controller.part = part
				local attachment = Instance.new("Attachment")
				attachment.Parent = part
				controller.attachment = attachment
			end)
			if not okFolder or controller.attachment == nil then
				controller.active = false
				return
			end
			updateTarget()
			scanExistingParts()
			local okAdded, addedSignal = pcall(function()
				return workspace.DescendantAdded
			end)
			if okAdded and addedSignal ~= nil and addedSignal.Connect ~= nil then
				controller.connections[#controller.connections + 1] = addedSignal:Connect(function(v)
					if controller.active then
						forcePart(v)
					end
				end)
			end
			if UserInputService ~= nil and UserInputService.InputBegan ~= nil and UserInputService.InputBegan.Connect ~= nil then
				controller.connections[#controller.connections + 1] = UserInputService.InputBegan:Connect(function(input, gameProcessed)
					if controller.active and not gameProcessed and input ~= nil and input.KeyCode == Enum.KeyCode.G then
						updateTarget()
					end
				end)
			end
			controller.connections[#controller.connections + 1] = RunService.RenderStepped:Connect(function()
				if not controller.active then
					return
				end
				applySimulationRadius()
				if controller.attachment ~= nil and controller.target ~= nil then
					pcall(function()
						controller.attachment.WorldCFrame = controller.target
					end)
				end
			end)
			fireRespawnRemote()
			RuntimeCleanups.notify("Door Black Hole active. Press G to move it to your mouse.")
		end
		local function stop()
			if not controller.active then
				return
			end
			controller.active = false
			for _, conn in ipairs(controller.connections) do
				pcall(function()
					conn:Disconnect()
				end)
			end
			controller.connections = {}
			for part, entry in pairs(controller.forced) do
				if type(entry) == "table" then
					if entry.torque ~= nil then
						pcall(function()
							entry.torque:Destroy()
						end)
					end
					if entry.alignPosition ~= nil then
						pcall(function()
							entry.alignPosition:Destroy()
						end)
					end
					if entry.attachment ~= nil then
						pcall(function()
							entry.attachment:Destroy()
						end)
					end
					pcall(function()
						if entry.collided ~= nil then
							part.CanCollide = entry.collided
						end
					end)
				end
			end
			controller.forced = setmetatable({}, { __mode = "k" })
			local okPlayers, players = pcall(function()
				return Players:GetPlayers()
			end)
			if okPlayers and type(players) == "table" then
				for _, pl in ipairs(players) do
					local saved = controller.savedRadius[pl]
					if type(saved) == "table" and saved.hasValue then
						pcall(function()
							pl.MaximumSimulationRadius = saved.value
						end)
					end
				end
			end
			controller.savedRadius = {}
			if controller.attachment ~= nil then
				pcall(function()
					controller.attachment:Destroy()
				end)
			end
			if controller.part ~= nil then
				pcall(function()
					controller.part:Destroy()
				end)
			end
			if controller.folder ~= nil then
				pcall(function()
					controller.folder:Destroy()
				end)
			end
			controller.attachment = nil
			controller.part = nil
			controller.folder = nil
			controller.target = nil
		end
		if module then
			module.confirmToggle = true
		end
		local conn = RunService.Heartbeat:Connect(function()
			if RuntimeCleanups.moduleActive(module) then
				if not controller.active then
					start()
				end
			elseif controller.active then
				stop()
			end
		end)
		track(conn)
		RuntimeCleanups.doorBlackHole = stop
	end
	initDoorBlackHole()
end

-- WORLD: Intercom Anywhere, raises the intercom prompt range so it works from anywhere.
do
	local function initIntercomAnywhere()
		local module = ModuleByName["Intercom Anywhere"]
		if not module then
			return
		end
		local active = false
		local saved = {}
		local conns = {}

		local function isIntercomPrompt(prompt)
			if prompt == nil or prompt.ClassName ~= "ProximityPrompt" then
				return false
			end
			local okText, action = pcall(function()
				return prompt.ActionText
			end)
			if okText and type(action) == "string" and string.find(string.lower(action), "intercom", 1, true) then
				return true
			end
			local okParent, parent = pcall(function()
				return prompt.Parent
			end)
			if not okParent or parent == nil then
				return false
			end
			local current = parent
			for _ = 1, 4 do
				if current == nil then
					break
				end
				local okName, name = pcall(function()
					return tostring(current.Name or "")
				end)
				if okName and string.find(string.lower(name), "landline phone", 1, true) then
					return true
				end
				local okNext, nextParent = pcall(function()
					return current.Parent
				end)
				current = okNext and nextParent or nil
			end
			return false
		end

		local function applyPrompt(prompt)
			if saved[prompt] == nil then
				saved[prompt] = {
					style = prompt.Style,
					distance = prompt.MaxActivationDistance,
					lineOfSight = prompt.RequiresLineOfSight,
					enabled = prompt.Enabled,
					keyCode = prompt.KeyboardKeyCode,
				}
			end
			pcall(function()
				prompt.Style = Enum.ProximityPromptStyle.Custom
				prompt.KeyboardKeyCode = Enum.KeyCode.Unknown
				prompt.Enabled = true
				prompt.RequiresLineOfSight = false
				prompt.MaxActivationDistance = math.max(prompt.MaxActivationDistance or 0, 100000)
			end)
		end

		local function scan()
			local ok, descendants = pcall(function()
				return workspace:GetDescendants()
			end)
			if not ok or type(descendants) ~= "table" then
				return
			end
			for _, inst in ipairs(descendants) do
				if inst.ClassName == "ProximityPrompt" and isIntercomPrompt(inst) then
					applyPrompt(inst)
				end
			end
		end

		local function holdBegin()
			for prompt in pairs(saved) do
				pcall(function()
					if prompt and prompt.Parent ~= nil and typeof(prompt.InputHoldBegin) == "function" then
						prompt:InputHoldBegin()
					end
				end)
			end
		end

		local function holdEnd()
			for prompt in pairs(saved) do
				pcall(function()
					if prompt and prompt.Parent ~= nil and typeof(prompt.InputHoldEnd) == "function" then
						prompt:InputHoldEnd()
					end
				end)
			end
		end

		local function start()
			if active then
				return
			end
			active = true
			scan()
			table.insert(conns, workspace.DescendantAdded:Connect(function(inst)
				if active and inst.ClassName == "ProximityPrompt" and isIntercomPrompt(inst) then
					applyPrompt(inst)
				end
			end))
			table.insert(conns, UserInputService.InputBegan:Connect(function(input)
				if active and input.KeyCode == Enum.KeyCode.E then
					holdBegin()
				end
			end))
			table.insert(conns, UserInputService.InputEnded:Connect(function(input)
				if input.KeyCode == Enum.KeyCode.E then
					holdEnd()
				end
			end))
			RuntimeCleanups.notify("Intercom Anywhere active. Hold E to speak.")
		end

		local function stop()
			if not active then
				return
			end
			active = false
			for _, connection in ipairs(conns) do
				pcall(function()
					connection:Disconnect()
				end)
			end
			conns = {}
			holdEnd()
			for prompt, original in pairs(saved) do
				pcall(function()
					if prompt and prompt.Parent ~= nil then
						if original.style ~= nil then
							prompt.Style = original.style
						end
						if original.distance ~= nil then
							prompt.MaxActivationDistance = original.distance
						end
						if original.lineOfSight ~= nil then
							prompt.RequiresLineOfSight = original.lineOfSight
						end
						if original.enabled ~= nil then
							prompt.Enabled = original.enabled
						end
						if original.keyCode ~= nil then
							prompt.KeyboardKeyCode = original.keyCode
						end
					end
				end)
			end
			saved = {}
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
		end)
		track(conn)
		RuntimeCleanups.intercomAnywhere = stop
	end
	initIntercomAnywhere()
end

-- WORLD: Intercom Spam, preloads each intercom prompt in view before its beat.
do
	local function initIntercomSpam()
		local module = ModuleByName["Intercom Spam"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, {
			interval = 0.75,
		})
		module.confirmToggle = true
		module.confirmMessage = "Intercom Spam plays the intercom sound repeatedly for the whole server. Use with caution."
		local active = false
		local promptIndex = 0
		local prompts = {}
		local originals = {}
		local heldPrompt = nil
		local pendingPrompt = nil
		local releaseAt = 0
		local nextBeat = 0
		local focusPart = nil

		local function isIntercomPrompt(prompt)
			if prompt == nil or prompt.ClassName ~= "ProximityPrompt" then
				return false
			end
			local okText, action = pcall(function()
				return prompt.ActionText
			end)
			if okText and type(action) == "string" and string.find(string.lower(action), "intercom", 1, true) then
				return true
			end
			local okParent, parent = pcall(function()
				return prompt.Parent
			end)
			if not okParent or parent == nil then
				return false
			end
			local current = parent
			for _ = 1, 4 do
				if current == nil then
					break
				end
				local okName, name = pcall(function()
					return tostring(current.Name or "")
				end)
				if okName and string.find(string.lower(name), "landline phone", 1, true) then
					return true
				end
				local okNext, nextParent = pcall(function()
					return current.Parent
				end)
				current = okNext and nextParent or nil
			end
			return false
		end

		local function registerPrompt(prompt)
			if originals[prompt] == nil then
				local original = {}
				pcall(function()
					original.style = prompt.Style
				end)
				pcall(function()
					original.distance = prompt.MaxActivationDistance
				end)
				pcall(function()
					original.lineOfSight = prompt.RequiresLineOfSight
				end)
				pcall(function()
					original.enabled = prompt.Enabled
				end)
				pcall(function()
					original.keyCode = prompt.KeyboardKeyCode
				end)
				pcall(function()
					original.parent = prompt.Parent
				end)
				originals[prompt] = original
				pcall(function()
					prompt.Style = Enum.ProximityPromptStyle.Custom
					prompt.KeyboardKeyCode = Enum.KeyCode.Unknown
					prompt.Enabled = true
					prompt.RequiresLineOfSight = false
					prompt.MaxActivationDistance = 0
				end)
			end
		end

		local function refreshPrompts()
			prompts = {}
			local ok, descendants = pcall(function()
				return workspace:GetDescendants()
			end)
			if not ok or type(descendants) ~= "table" then
				return
			end
			for _, inst in ipairs(descendants) do
				if isIntercomPrompt(inst) then
					registerPrompt(inst)
					prompts[#prompts + 1] = inst
				end
			end
		end

		local function parkAll(keep)
			for _, prompt in ipairs(prompts) do
				if prompt ~= nil and prompt ~= keep and prompt.Parent ~= nil then
					pcall(function()
						prompt.MaxActivationDistance = 0
					end)
				end
			end
		end

		local function ensureFocusPart()
			if focusPart == nil or focusPart.Parent == nil then
				focusPart = make("Part", {
					Name = "BananaIntercomFocus",
					Anchored = true,
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
					Transparency = 1,
					Size = Vector3.new(1, 1, 1),
					Parent = workspace,
				})
			end
			return focusPart
		end

		local function movePromptToFocus(prompt)
			local cam = workspace.CurrentCamera
			if cam == nil then
				return false
			end
			local original = originals[prompt]
			if original == nil or original.parent == nil then
				return false
			end
			local ok = pcall(function()
				local part = ensureFocusPart()
				part.CFrame = cam.CFrame * CFrame.new(0, 0, -2)
				prompt.Parent = part
				prompt.Style = Enum.ProximityPromptStyle.Custom
				prompt.KeyboardKeyCode = Enum.KeyCode.Unknown
				prompt.Enabled = true
				prompt.RequiresLineOfSight = false
				prompt.MaxActivationDistance = math.max(original.distance or 0, 100000)
			end)
			return ok
		end

		local function restorePrompt(prompt)
			local original = originals[prompt]
			if original ~= nil and original.parent ~= nil then
				pcall(function()
					if prompt.Parent ~= original.parent then
						prompt.Parent = original.parent
					end
				end)
			end
			pcall(function()
				prompt.MaxActivationDistance = 0
			end)
		end

		local function prepareNext()
			if pendingPrompt ~= nil then
				return
			end
			if #prompts == 0 then
				refreshPrompts()
				if #prompts == 0 then
					return
				end
			end
			promptIndex = promptIndex % #prompts + 1
			local prompt = prompts[promptIndex]
			if prompt == nil or originals[prompt] == nil then
				return
			end
			parkAll(prompt)
			if movePromptToFocus(prompt) then
				pendingPrompt = prompt
			else
				restorePrompt(prompt)
			end
		end

		local function releaseHeld()
			if heldPrompt ~= nil then
				local prompt = heldPrompt
				heldPrompt = nil
				pcall(function()
					if typeof(prompt.InputHoldEnd) == "function" then
						prompt:InputHoldEnd()
					end
				end)
				restorePrompt(prompt)
			end
		end

		local function firePending(now)
			local prompt = pendingPrompt
			pendingPrompt = nil
			if prompt == nil or originals[prompt] == nil then
				return
			end
			pcall(function()
				if typeof(prompt.InputHoldBegin) ~= "function" then
					return
				end
				prompt:InputHoldBegin()
				heldPrompt = prompt
				releaseAt = now + 0.1
			end)
		end

		local function start()
			if active then
				return
			end
			active = true
			promptIndex = 0
			pendingPrompt = nil
			heldPrompt = nil
			refreshPrompts()
			parkAll(nil)
			local interval = math.clamp(tonumber(S.interval) or 0.75, 0.2, 5)
			nextBeat = os.clock() + interval
			RuntimeCleanups.notify("Intercom Spam active.")
		end

		local function stop()
			if not active then
				return
			end
			active = false
			if pendingPrompt ~= nil then
				restorePrompt(pendingPrompt)
				pendingPrompt = nil
			end
			releaseHeld()
			for prompt, original in pairs(originals) do
				pcall(function()
					if prompt ~= nil then
						if original.parent ~= nil and prompt.Parent ~= original.parent then
							prompt.Parent = original.parent
						end
						if original.style ~= nil then
							prompt.Style = original.style
						end
						if original.distance ~= nil then
							prompt.MaxActivationDistance = original.distance
						end
						if original.lineOfSight ~= nil then
							prompt.RequiresLineOfSight = original.lineOfSight
						end
						if original.enabled ~= nil then
							prompt.Enabled = original.enabled
						end
						if original.keyCode ~= nil then
							prompt.KeyboardKeyCode = original.keyCode
						end
					end
				end)
			end
			originals = {}
			prompts = {}
			if focusPart ~= nil then
				pcall(function()
					focusPart:Destroy()
				end)
				focusPart = nil
			end
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
			if not active then
				return
			end
			local now = os.clock()
			local interval = math.clamp(tonumber(S.interval) or 0.75, 0.2, 5)
			if heldPrompt ~= nil and now >= releaseAt then
				releaseHeld()
			end
			if heldPrompt == nil then
				prepareNext()
				if pendingPrompt ~= nil and now >= nextBeat then
					firePending(now)
					nextBeat += interval
					if nextBeat < now then
						nextBeat = now + interval
					end
				end
			end
		end)
		track(conn)
		RuntimeCleanups.intercomSpam = stop
	end
	initIntercomSpam()
end

-- WORLD: Intercom Morse, plays typed text as Morse code through the intercom prompts.
do
	local function initIntercomMorse()
		local module = ModuleByName["Intercom Morse"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, {
			message = "SOS",
			unit = 0.35,
			loop = false,
		})
		module.confirmToggle = true
		module.confirmMessage = "Intercom Morse plays the typed text as Morse code through the intercoms."
		local active = false
		local runToken = 0
		local prompts = {}
		local originals = {}
		local promptIndex = 0
		local focusPart = nil

		local morse = {
			A = ".-", B = "-...", C = "-.-.", D = "-..", E = ".", F = "..-.",
			G = "--.", H = "....", I = "..", J = ".---", K = "-.-", L = ".-..",
			M = "--", N = "-.", O = "---", P = ".--.", Q = "--.-", R = ".-.",
			S = "...", T = "-", U = "..-", V = "...-", W = ".--", X = "-..-",
			Y = "-.--", Z = "--..",
			["0"] = "-----", ["1"] = ".----", ["2"] = "..---", ["3"] = "...--",
			["4"] = "....-", ["5"] = ".....", ["6"] = "-....", ["7"] = "--...",
			["8"] = "---..", ["9"] = "----.",
			["."] = ".-.-.-", [","] = "--..--", ["?"] = "..--..", ["!"] = "-.-.--",
			["'"] = ".----.", ["-"] = "-....-", ["/"] = "-..-.",
		}

		local hud = make("Frame", {
			Name = "MorseHud",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10),
			Size = UDim2.new(0, 420, 0, 28),
			BackgroundColor3 = Palette.Surface,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 6000,
			Parent = screenGui,
		})
		addCorner(hud, 6)
		addStroke(hud, Palette.Line, 1, 0)
		local hudLabel = make("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 0),
			Size = UDim2.new(1, -24, 1, 0),
			Text = "",
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = hud,
		})

		local function setHud(text)
			hudLabel.Text = text
			hud.Visible = true
		end

		local function isIntercomPrompt(prompt)
			if prompt == nil or prompt.ClassName ~= "ProximityPrompt" then
				return false
			end
			local okText, action = pcall(function()
				return prompt.ActionText
			end)
			if okText and type(action) == "string" and string.find(string.lower(action), "intercom", 1, true) then
				return true
			end
			local okParent, parent = pcall(function()
				return prompt.Parent
			end)
			if not okParent or parent == nil then
				return false
			end
			local current = parent
			for _ = 1, 4 do
				if current == nil then
					break
				end
				local okName, name = pcall(function()
					return tostring(current.Name or "")
				end)
				if okName and string.find(string.lower(name), "landline phone", 1, true) then
					return true
				end
				local okNext, nextParent = pcall(function()
					return current.Parent
				end)
				current = okNext and nextParent or nil
			end
			return false
		end

		local function registerPrompt(prompt)
			if originals[prompt] == nil then
				local original = {}
				pcall(function()
					original.style = prompt.Style
				end)
				pcall(function()
					original.distance = prompt.MaxActivationDistance
				end)
				pcall(function()
					original.lineOfSight = prompt.RequiresLineOfSight
				end)
				pcall(function()
					original.enabled = prompt.Enabled
				end)
				pcall(function()
					original.keyCode = prompt.KeyboardKeyCode
				end)
				pcall(function()
					original.parent = prompt.Parent
				end)
				originals[prompt] = original
				pcall(function()
					prompt.Style = Enum.ProximityPromptStyle.Custom
					prompt.KeyboardKeyCode = Enum.KeyCode.Unknown
					prompt.Enabled = true
					prompt.RequiresLineOfSight = false
					prompt.MaxActivationDistance = 0
				end)
			end
		end

		local function refreshPrompts()
			prompts = {}
			local ok, descendants = pcall(function()
				return workspace:GetDescendants()
			end)
			if not ok or type(descendants) ~= "table" then
				return
			end
			for _, inst in ipairs(descendants) do
				if isIntercomPrompt(inst) then
					registerPrompt(inst)
					prompts[#prompts + 1] = inst
				end
			end
		end

		local function parkAll(keep)
			for _, prompt in ipairs(prompts) do
				if prompt ~= nil and prompt ~= keep and prompt.Parent ~= nil then
					pcall(function()
						prompt.MaxActivationDistance = 0
					end)
				end
			end
		end

		local function ensureFocusPart()
			if focusPart == nil or focusPart.Parent == nil then
				focusPart = make("Part", {
					Name = "BananaIntercomFocus",
					Anchored = true,
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
					Transparency = 1,
					Size = Vector3.new(1, 1, 1),
					Parent = workspace,
				})
			end
			return focusPart
		end

		local function movePromptToFocus(prompt)
			local cam = workspace.CurrentCamera
			local original = originals[prompt]
			if cam == nil or original == nil or original.parent == nil then
				return false
			end
			local ok = pcall(function()
				local part = ensureFocusPart()
				part.CFrame = cam.CFrame * CFrame.new(0, 0, -2)
				prompt.Parent = part
				prompt.Style = Enum.ProximityPromptStyle.Custom
				prompt.KeyboardKeyCode = Enum.KeyCode.Unknown
				prompt.Enabled = true
				prompt.RequiresLineOfSight = false
				prompt.MaxActivationDistance = math.max(original.distance or 0, 100000)
			end)
			return ok
		end

		local function restorePrompt(prompt)
			local original = originals[prompt]
			if original ~= nil and original.parent ~= nil then
				pcall(function()
					if prompt.Parent ~= original.parent then
						prompt.Parent = original.parent
					end
				end)
			end
			pcall(function()
				prompt.MaxActivationDistance = 0
			end)
		end

		local function nextPrompt()
			if #prompts == 0 then
				refreshPrompts()
				if #prompts == 0 then
					return nil
				end
			end
			promptIndex = promptIndex % #prompts + 1
			return prompts[promptIndex]
		end

		local function emit(gap, token)
			local prompt = nextPrompt()
			if prompt ~= nil then
				parkAll(prompt)
				if movePromptToFocus(prompt) then
					task.wait(0.05)
					if not active or runToken ~= token then
						restorePrompt(prompt)
						return
					end
					pcall(function()
						if typeof(prompt.InputHoldBegin) == "function" then
							prompt:InputHoldBegin()
						end
					end)
					task.delay(0.06, function()
						pcall(function()
							if typeof(prompt.InputHoldEnd) == "function" then
								prompt:InputHoldEnd()
							end
						end)
						restorePrompt(prompt)
					end)
					if gap > 0.05 then
						task.wait(gap - 0.05)
					end
					return
				end
			end
			if gap > 0 then
				task.wait(gap)
			end
		end

		local function playText(token)
			local unit = math.clamp(tonumber(S.unit) or 0.35, 0.15, 2)
			local raw = string.upper(tostring(S.message or ""))
			local chars = {}
			for index = 1, #raw do
				chars[#chars + 1] = string.sub(raw, index, index)
			end
			while active and runToken == token do
				if #chars == 0 then
					setHud("Intercom Morse: type a message")
					return
				end
				for index, ch in ipairs(chars) do
					if not active or runToken ~= token then
						return
					end
					if ch == " " then
						setHud(string.format("Intercom Morse  %d/%d  [space]", index, #chars))
						task.wait(unit * 4)
					else
						local code = morse[ch]
						if code ~= nil then
							for symbolIndex = 1, #code do
								if not active or runToken ~= token then
									return
								end
								local symbol = string.sub(code, symbolIndex, symbolIndex)
								setHud(string.format("Intercom Morse  %d/%d  %s  %s  (%d/%d)", index, #chars, ch, code, symbolIndex, #code))
								emit(symbol == "." and unit or unit * 3, token)
							end
							task.wait(unit * 3)
						else
							setHud(string.format("Intercom Morse  %d/%d  %s  [?]", index, #chars, ch))
							task.wait(unit)
						end
					end
				end
				if not S.loop then
					setHud(string.format("Intercom Morse done: %s", raw))
					return
				end
				setHud(string.format("Intercom Morse repeat: %s", raw))
				task.wait(unit * 7)
			end
		end

		local function start()
			if active then
				return
			end
			active = true
			runToken += 1
			local token = runToken
			promptIndex = 0
			refreshPrompts()
			parkAll(nil)
			task.spawn(function()
				playText(token)
			end)
		end

		local function stop()
			if not active then
				return
			end
			active = false
			runToken += 1
			for prompt, original in pairs(originals) do
				pcall(function()
					if prompt ~= nil then
						if original.parent ~= nil and prompt.Parent ~= original.parent then
							prompt.Parent = original.parent
						end
						if original.style ~= nil then
							prompt.Style = original.style
						end
						if original.distance ~= nil then
							prompt.MaxActivationDistance = original.distance
						end
						if original.lineOfSight ~= nil then
							prompt.RequiresLineOfSight = original.lineOfSight
						end
						if original.enabled ~= nil then
							prompt.Enabled = original.enabled
						end
						if original.keyCode ~= nil then
							prompt.KeyboardKeyCode = original.keyCode
						end
					end
				end)
			end
			originals = {}
			prompts = {}
			hud.Visible = false
			if focusPart ~= nil then
				pcall(function()
					focusPart:Destroy()
				end)
				focusPart = nil
			end
		end

		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
		end)
		track(conn)
		RuntimeCleanups.intercomMorse = stop
	end
	initIntercomMorse()
end


-- Always-on client anti-cheat shield, ported from rose.lua ("Disable Anti-Cheat").
do
	local function initAntiCheatShield()
		local StarterGui = game:GetService("StarterGui")
		local auditedPlace = tonumber(game.PlaceId) == 123741324159498
		local shield = { active = false }
		local mt = nil
		pcall(function()
			mt = getrawmetatable(game)
		end)
		local canHook = mt ~= nil
			and typeof(rawget) == "function"
			and typeof(getnamecallmethod) == "function"
			and typeof(checkcaller) == "function"
			and typeof(rawset) == "function"
		local oldNamecall, oldIndex, oldNewindex
		if canHook then
			oldNamecall = rawget(mt, "__namecall")
			oldIndex = rawget(mt, "__index")
			oldNewindex = rawget(mt, "__newindex")
			canHook = type(oldNamecall) == "function"
				and type(oldIndex) == "function"
				and type(oldNewindex) == "function"
		end
		local function wrap(fn)
			if type(newcclosure) == "function" then
				local ok, wrapped = pcall(newcclosure, fn)
				if ok and type(wrapped) == "function" then
					return wrapped
				end
			end
			return fn
		end
		local function isOwnedByCharacter(instance, character)
			if not character then
				return false
			end
			if instance == character then
				return true
			end
			local ok, result = pcall(function()
				return instance:IsDescendantOf(character)
			end)
			return ok and result == true
		end
		local namecallHook, indexHook, newindexHook
		if canHook then
			namecallHook = wrap(function(self, ...)
				if not shield.active then
					return oldNamecall(self, ...)
				end
				if not checkcaller() then
					local method = getnamecallmethod()
					if method == "Kick" and self == LocalPlayer then
						return nil
					end
					if method == "FireServer" or method == "InvokeServer" then
						if self.Name == "banme" then
							return nil
						end
					end
					if method == "Destroy" and LocalPlayer and self == LocalPlayer.Character then
						return nil
					end
					if method == "BreakJoints" and LocalPlayer and isOwnedByCharacter(self, LocalPlayer.Character) then
						return nil
					end
					if auditedPlace and method == "SetCore" and self == StarterGui then
						local a, b = ...
						if a == "ResetButtonCallback" and b == false then
							return nil
						end
					end
				end
				return oldNamecall(self, ...)
			end)
			indexHook = wrap(function(self, key)
				if shield.active and not checkcaller() and key == "WalkSpeed" then
					local ok, isHumanoid = pcall(function()
						return self:IsA("Humanoid")
					end)
					if ok and isHumanoid then
						local actual = oldIndex(self, key)
						if type(actual) == "number" and actual > 18 then
							return 16
						end
						return actual
					end
				end
				return oldIndex(self, key)
			end)
			newindexHook = wrap(function(self, key, value)
				if shield.active and not checkcaller() and key == "Health" and value == 0 then
					local ok, isHumanoid = pcall(function()
						return self:IsA("Humanoid")
					end)
					if ok and isHumanoid then
						return nil
					end
				end
				return oldNewindex(self, key, value)
			end)
		end
		local aaDisabledScripts = {}
		local aaConnections = {}
		local resetToken = 0
		local function disarmCharacter(character)
			if not auditedPlace or not character then
				return
			end
			local ok, aa = pcall(function()
				return character:FindFirstChild("aa")
			end)
			if ok and aa then
				local okClass, isLocal = pcall(function()
					return aa:IsA("LocalScript")
				end)
				if okClass and isLocal then
					pcall(function()
						aa.Disabled = true
					end)
					aaDisabledScripts[aa] = true
				end
			end
		end
		local function bindCharacter(character)
			if not auditedPlace or not character then
				return
			end
			disarmCharacter(character)
			local okConn, conn = pcall(function()
				return character.ChildAdded:Connect(function(child)
					if not shield.active then
						return
					end
					local okName, childName = pcall(function()
						return child.Name
					end)
					if not okName or childName ~= "aa" then
						return
					end
					local okClass, isLocal = pcall(function()
						return child:IsA("LocalScript")
					end)
					if okClass and isLocal then
						pcall(function()
							child.Disabled = true
						end)
						aaDisabledScripts[child] = true
					end
				end)
			end)
			if okConn and conn then
				aaConnections[#aaConnections + 1] = conn
			end
		end
		local function restoreAaScripts()
			for scriptInstance in pairs(aaDisabledScripts) do
				pcall(function()
					if scriptInstance.Parent ~= nil then
						scriptInstance.Disabled = false
					end
				end)
			end
			aaDisabledScripts = {}
		end
		local function installHooks()
			if not canHook or not mt then
				return false
			end
			pcall(setreadonly, mt, false)
			local ok = pcall(function()
				rawset(mt, "__namecall", namecallHook)
				rawset(mt, "__index", indexHook)
				rawset(mt, "__newindex", newindexHook)
			end)
			pcall(setreadonly, mt, true)
			return ok
		end
		local function stopHooks()
			if not canHook or not mt then
				return
			end
			pcall(setreadonly, mt, false)
			pcall(function()
				if namecallHook and rawget(mt, "__namecall") == namecallHook then
					rawset(mt, "__namecall", oldNamecall)
				end
				if indexHook and rawget(mt, "__index") == indexHook then
					rawset(mt, "__index", oldIndex)
				end
				if newindexHook and rawget(mt, "__newindex") == newindexHook then
					rawset(mt, "__newindex", oldNewindex)
				end
			end)
			pcall(setreadonly, mt, true)
		end
		local function scheduleResetEnable()
			resetToken += 1
			local token = resetToken
			task.spawn(function()
				for _, waitTime in ipairs({ 0, 0.4, 1.2, 2.2, 3.5, 6 }) do
					if waitTime > 0 then
						task.wait(waitTime)
					end
					if token ~= resetToken or not shield.active then
						return
					end
					local ok, result = pcall(function()
						return StarterGui:SetCore("ResetButtonCallback", true)
					end)
					if ok and result ~= false then
						return
					end
				end
			end)
		end
		local function startShield()
			if shield.active then
				return
			end
			shield.active = true
			if canHook then
				installHooks()
			end
			if auditedPlace then
				local ok, conn = pcall(function()
					return LocalPlayer.CharacterAdded:Connect(function(character)
						if shield.active then
							bindCharacter(character)
						end
					end)
				end)
				if ok and conn then
					aaConnections[#aaConnections + 1] = conn
				end
				bindCharacter(LocalPlayer.Character)
				scheduleResetEnable()
			end
		end
		local function stopShield()
			if not shield.active then
				return
			end
			shield.active = false
			stopHooks()
			resetToken += 1
			for _, conn in ipairs(aaConnections) do
				pcall(function()
					conn:Disconnect()
				end)
			end
			aaConnections = {}
			if auditedPlace then
				restoreAaScripts()
			end
		end

		startShield()
		local heartbeat = RunService.Heartbeat:Connect(function()
			if not shield.active then
				return
			end
			if canHook and mt then
				local current = rawget(mt, "__namecall")
				if current ~= namecallHook then
					installHooks()
				end
			end
			if auditedPlace then
				disarmCharacter(LocalPlayer.Character)
			end
		end)
		track(heartbeat)
		RuntimeCleanups.antiCheat = stopShield
	end
	initAntiCheatShield()
end


-- COMBAT: Remove Screwdriver Cooldown (based on the Knife controller from rose.lua).
do
	local function initScrewdriverRuntime()
		local module = ModuleByName["Remove Screwdriver Cooldown"]
		local function getCharacter()
			return LocalPlayer and LocalPlayer.Character or nil
		end
		local function getHumanoid(char)
			if not char then
				return nil
			end
			local ok, hum = pcall(function()
				return char:FindFirstChildOfClass("Humanoid")
			end)
			if ok then
				return hum
			end
			return nil
		end
		local function findTool(names)
			local containers = {}
			local char = getCharacter()
			if char then
				containers[#containers + 1] = char
			end
			if LocalPlayer then
				local ok, backpack = pcall(function()
					return LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:FindFirstChild("Backpack")
				end)
				if ok and backpack then
					containers[#containers + 1] = backpack
				end
			end
			for _, container in ipairs(containers) do
				for _, toolName in ipairs(names) do
					local ok, child = pcall(function()
						return container:FindFirstChild(toolName)
					end)
					if ok and child then
						local okTool, isTool = pcall(function()
							return child:IsA("Tool")
						end)
						if okTool and isTool then
							return child
						end
					end
				end
			end
			return nil
		end
		local function readNumber(object, property, fallback)
			if not object then
				return fallback
			end
			local ok, value = pcall(function()
				return object[property]
			end)
			value = tonumber(ok and value or nil)
			return value ~= nil and value or fallback
		end
		local function getMouse()
			if not LocalPlayer then
				return nil
			end
			local ok, mouse = pcall(function()
				return LocalPlayer:GetMouse()
			end)
			if ok then
				return mouse
			end
			return nil
		end
		local function fireToolRemote(tool, command)
			if not tool then
				return false
			end
			local ok, remote = pcall(function()
				return tool:FindFirstChild("inn")
			end)
			if not ok or not remote then
				return false
			end
			return pcall(function()
				remote:FireServer(command)
			end)
		end
		local function loadToolAnimation(char, tool, animName)
			if not tool or not char then
				return nil
			end
			local okAnim, anim = pcall(function()
				return tool:FindFirstChild(animName)
			end)
			if not okAnim or not anim then
				return nil
			end
			local hum = getHumanoid(char)
			if not hum then
				return nil
			end
			local okAnimator, animator = pcall(function()
				return hum:FindFirstChildOfClass("Animator")
			end)
			local okTrack, track = pcall(function()
				if okAnimator and animator then
					return animator:LoadAnimation(anim)
				end
				return hum:LoadAnimation(anim)
			end)
			if okTrack then
				return track
			end
			return nil
		end
		local function playTrack(track, ...)
			if not track then
				return
			end
			local args = table.pack(...)
			pcall(function()
				track:Play(table.unpack(args, 1, args.n))
			end)
		end
		local function stopTrack(track, ...)
			if not track then
				return
			end
			local args = table.pack(...)
			pcall(function()
				track:Stop(table.unpack(args, 1, args.n))
			end)
		end
		local function disableToolScript(tool, restored)
			if not tool or restored[tool] ~= nil then
				return
			end
			local ok, scriptObj = pcall(function()
				return tool:FindFirstChild("LocalScript")
			end)
			if not ok or not scriptObj then
				return
			end
			local okClass, isLocal = pcall(function()
				return scriptObj:IsA("LocalScript")
			end)
			if not okClass or not isLocal then
				return
			end
			local okDisabled, wasDisabled = pcall(function()
				return scriptObj.Disabled
			end)
			restored[tool] = { script = scriptObj, disabled = okDisabled and wasDisabled == true or false }
			pcall(function()
				scriptObj.Disabled = true
			end)
		end
		local function restoreToolScripts(restored)
			for _, entry in pairs(restored) do
				if entry and entry.script then
					pcall(function()
						if entry.script.Parent then
							entry.script.Disabled = entry.disabled == true
						end
					end)
				end
			end
			for key in pairs(restored) do
				restored[key] = nil
			end
		end
		local function disconnectAll(connections)
			for _, conn in ipairs(connections) do
				if conn then
					pcall(function()
						conn:Disconnect()
					end)
				end
			end
			for i = #connections, 1, -1 do
				connections[i] = nil
			end
		end

		local state = {
			active = false, attacking = false, rotating = false, stabToggle = false, token = 0,
			tool = nil, character = nil, tracks = {}, animTool = nil, animChar = nil, animLoaded = false,
			wasEquipped = false, restoredScripts = {}, connections = {},
		}
		local function clearTracks()
			for _, track in pairs(state.tracks) do
				stopTrack(track)
			end
			state.tracks = {}
			state.animTool = nil
			state.animChar = nil
			state.animLoaded = false
		end
		local function ensureAnimations(tool, char)
			if not tool or not char or not getHumanoid(char) then
				if next(state.tracks) ~= nil then
					clearTracks()
				end
				return
			end
			if state.animLoaded and state.animTool == tool and state.animChar == char then
				return
			end
			clearTracks()
			state.animTool = tool
			state.animChar = char
			state.animLoaded = true
			state.tracks = {
				stab = loadToolAnimation(char, tool, "stab"),
				stab2 = loadToolAnimation(char, tool, "stab2"),
				runlunge = loadToolAnimation(char, tool, "runlunge"),
				rotation = loadToolAnimation(char, tool, "rotation"),
			}
		end
		local function ensureTool()
			if not state.active then
				return nil, nil, nil
			end
			local tool = findTool({ "Screwdriver" })
			local char = getCharacter()
			if tool then
				disableToolScript(tool, state.restoredScripts)
			end
			if tool ~= state.tool or char ~= state.character then
				clearTracks()
				state.tool = tool
				state.character = char
				state.wasEquipped = false
			end
			ensureAnimations(tool, char)
			local hum = nil
			if tool and char and tool.Parent == char then
				hum = getHumanoid(char)
			end
			return tool, char, hum
		end
		local function attack(hum, token)
			local tracks = state.tracks
			if readNumber(hum, "WalkSpeed", 16) < 10 then
				local useStab = state.stabToggle
				state.stabToggle = not state.stabToggle
				if useStab then
					fireToolRemote(state.tool, "stab")
					playTrack(tracks.stab)
				else
					fireToolRemote(state.tool, "stab2")
					playTrack(tracks.stab2)
				end
				task.delay(0.05, function()
					if not state.active or state.token ~= token then
						return
					end
					stopTrack(tracks.stab)
					stopTrack(tracks.stab2)
				end)
			else
				fireToolRemote(state.tool, "runlunge")
				playTrack(tracks.runlunge)
				task.delay(0.05, function()
					if not state.active or state.token ~= token then
						return
					end
					stopTrack(tracks.runlunge)
				end)
			end
		end
		local function rotate(token)
			local tracks = state.tracks
			fireToolRemote(state.tool, "rot")
			playTrack(tracks.rotation, 0.1)
			task.delay(0.05, function()
				if not state.active or state.token ~= token then
					return
				end
				stopTrack(tracks.rotation)
			end)
		end
		local function start()
			if state.active then
				return
			end
			state.active = true
			state.token += 1
			state.stabToggle = false
			state.attacking = false
			state.rotating = false
			ensureTool()
			local mouse = getMouse()
			if mouse then
				if mouse.Button1Down then
					table.insert(state.connections, mouse.Button1Down:Connect(function()
						if not state.active then
							return
						end
						local tool, char = ensureTool()
						if tool and char and tool.Parent == char then
							state.attacking = true
						end
					end))
				end
				if mouse.Button1Up then
					table.insert(state.connections, mouse.Button1Up:Connect(function()
						state.attacking = false
					end))
				end
			end
			table.insert(state.connections, UserInputService.InputBegan:Connect(function(input, processed)
				if processed or not state.active then
					return
				end
				local key = input and input.KeyCode and input.KeyCode.Name
				if key ~= "R" then
					return
				end
				local tool, char = ensureTool()
				if tool and char and tool.Parent == char then
					state.rotating = true
				end
			end))
			table.insert(state.connections, UserInputService.InputEnded:Connect(function(input)
				local key = input and input.KeyCode and input.KeyCode.Name
				if key == "R" then
					state.rotating = false
				end
			end))
			table.insert(state.connections, RunService.RenderStepped:Connect(function()
				if not state.active then
					return
				end
				local tool, char, hum = ensureTool()
				local equipped = tool and char and tool.Parent == char
				if state.wasEquipped and not equipped then
					state.attacking = false
					state.rotating = false
					for _, track in pairs(state.tracks) do
						stopTrack(track)
					end
				end
				state.wasEquipped = equipped
				if not equipped or not hum then
					return
				end
				if readNumber(hum, "Health", 100) <= 0 then
					return
				end
				if state.attacking then
					attack(hum, state.token)
				end
				if state.rotating then
					rotate(state.token)
				end
			end))
		end
		local function stop()
			if not state.active and next(state.connections) == nil and next(state.restoredScripts) == nil then
				return
			end
			state.active = false
			state.token += 1
			disconnectAll(state.connections)
			state.attacking = false
			state.rotating = false
			state.wasEquipped = false
			clearTracks()
			restoreToolScripts(state.restoredScripts)
			state.tool = nil
			state.character = nil
		end
		local conn = RunService.Heartbeat:Connect(function()
			if RuntimeCleanups.moduleActive(module) then
				if not state.active then
					start()
				end
			elseif state.active then
				stop()
			end
		end)
		track(conn)
		RuntimeCleanups.screwdriver = stop
	end
	initScrewdriverRuntime()
end


-- COMBAT: Aimbot (camera-based, respects Friends List, team and mod filters).
do
	local function initAimbot()
		local module = ModuleByName["Aimbot"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, {
			fov = 120,
			smoothness = 5,
			targetBone = "Head",
			maxDistance = 250,
			visibleOnly = true,
			teamsMode = "Only Listed",
			teams = "",
			ignoreFriends = true,
		})
		local bindName = "BananaAimbotCamera"
		local bound = false

		local function shouldIgnore(player)
			if player == nil or player == LocalPlayer then
				return true
			end
			if S.ignoreFriends ~= false and type(RuntimeCleanups.isFriendPlayer) == "function" and RuntimeCleanups.isFriendPlayer(player) then
				return true
			end
			if type(RuntimeCleanups.isSameTeam) == "function" and RuntimeCleanups.isSameTeam(player) then
				return true
			end
			if type(RuntimeCleanups.teamFilterPasses) == "function" and not RuntimeCleanups.teamFilterPasses(tostring(S.teamsMode or "Only Listed"), tostring(S.teams or ""), player) then
				return true
			end
			if type(RuntimeCleanups.isModDetected) == "function" and RuntimeCleanups.isModDetected(player) then
				return true
			end
			return false
		end

		local function isVisible(camPos, part, targetChar)
			local localChar = LocalPlayer and LocalPlayer.Character
			local cam = workspace.CurrentCamera
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local filter = { targetChar }
			if localChar then
				filter[#filter + 1] = localChar
			end
			if cam then
				filter[#filter + 1] = cam
			end
			params.FilterDescendantsInstances = filter
			local origin = camPos
			local targetPos = part.Position
			local dir = targetPos - origin
			if dir.Magnitude < 0.01 then
				return true
			end
			for _ = 1, 6 do
				local remaining = targetPos - origin
				if remaining.Magnitude < 0.05 then
					return true
				end
				local ok, result = pcall(function()
					return workspace:Raycast(origin, remaining, params)
				end)
				if not ok or result == nil then
					return true
				end
				local hit = result.Instance
				if hit == nil then
					return true
				end
				local anchored = hit.Anchored == true
				local transparent = (tonumber(hit.Transparency) or 0) > 0
				local noCollide = hit.CanCollide == false
				if anchored and (transparent or noCollide) then
					origin = result.Position + remaining.Unit * 0.05
				else
					return false
				end
			end
			return false
		end

		local function candidateParts(targetChar, boneMode)
			local parts = {}
			local function add(name)
				local part = targetChar:FindFirstChild(name)
				if part and part:IsA("BasePart") then
					parts[#parts + 1] = part
				end
			end
			if boneMode == "Head" then
				add("Head")
			elseif boneMode == "Torso" then
				add("UpperTorso")
				add("Torso")
				add("HumanoidRootPart")
			else
				add("Head")
				add("UpperTorso")
				add("Torso")
			end
			return parts
		end

		local function findTarget(cam, fov, maxDistance, boneMode, visibleOnly)
			local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
			local camPos = cam.CFrame.Position
			local best = nil
			local bestScreen = fov
			for _, player in ipairs(Players:GetPlayers()) do
				if not shouldIgnore(player) then
					local char = player.Character
					if char then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum and (tonumber(hum.Health) or 0) > 0 then
							for _, part in ipairs(candidateParts(char, boneMode)) do
								local pos = part.Position
								local distance = (pos - camPos).Magnitude
								if distance <= maxDistance then
									local screen = cam:WorldToViewportPoint(pos)
									if screen.Z > 0 then
										local screenDist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
										if screenDist <= bestScreen then
											if not visibleOnly or isVisible(camPos, part, char) then
												best = { pos = pos, screenDist = screenDist }
												bestScreen = screenDist
											end
										end
									end
								end
							end
						end
					end
				end
			end
			return best
		end

		local function onRender(dt)
			if Unloaded or not module.active or overlayVisible then
				return
			end
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local target = findTarget(
				cam,
				tonumber(S.fov) or 120,
				tonumber(S.maxDistance) or 250,
				tostring(S.targetBone or "Head"),
				S.visibleOnly ~= false
			)
			if not target then
				return
			end
			local smooth = math.clamp(tonumber(S.smoothness) or 5, 1, 20)
			local alpha = 1
			if smooth > 1 then
				alpha = 1 - math.exp(-(tonumber(dt) or 0.016) * (30 / smooth))
			end
			local current = cam.CFrame
			local desired = CFrame.lookAt(current.Position, target.pos)
			pcall(function()
				cam.CFrame = current:Lerp(desired, alpha)
			end)
		end

		local okBind = pcall(function()
			RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 1, onRender)
		end)
		if okBind then
			bound = true
		else
			local conn = RunService.RenderStepped:Connect(onRender)
			track(conn)
		end
		RuntimeCleanups.aimbot = function()
			if bound then
				pcall(function()
					RunService:UnbindFromRenderStep(bindName)
				end)
				bound = false
			end
		end
	end
	initAimbot()
end

-- COMBAT: TriggerBot (auto-fire when the equipped weapon's shot ray hits a valid target).
do
	local function initTriggerBot()
		local module = ModuleByName["TriggerBot"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, {
			maxDistance = 200,
			delay = 60,
			visibleOnly = true,
			teamsMode = "Only Listed",
			teams = "",
			ignoreFriends = true,
		})
		local holdTime = 0
		local nextClick = 0
		local lastTargetChar = nil

		local function shouldIgnore(player)
			if player == nil or player == LocalPlayer then
				return true
			end
			if S.ignoreFriends ~= false and type(RuntimeCleanups.isFriendPlayer) == "function" and RuntimeCleanups.isFriendPlayer(player) then
				return true
			end
			if type(RuntimeCleanups.isSameTeam) == "function" and RuntimeCleanups.isSameTeam(player) then
				return true
			end
			if type(RuntimeCleanups.teamFilterPasses) == "function" and not RuntimeCleanups.teamFilterPasses(tostring(S.teamsMode or "Only Listed"), tostring(S.teams or ""), player) then
				return true
			end
			if type(RuntimeCleanups.isModDetected) == "function" and RuntimeCleanups.isModDetected(player) then
				return true
			end
			return false
		end

		local function findWeaponAim()
			local char = LocalPlayer and LocalPlayer.Character
			local cam = workspace.CurrentCamera
			local function scan(container)
				if not container then
					return nil
				end
				local ok, descendants = pcall(function()
					return container:GetDescendants()
				end)
				if not ok or type(descendants) ~= "table" then
					return nil
				end
				for _, inst in ipairs(descendants) do
					if inst.Name == "aim" and inst:IsA("BasePart") then
						return inst
					end
				end
				return nil
			end
			local aim = scan(char)
			if aim then
				return aim
			end
			return scan(cam)
		end

		local function getShotRay()
			local cam = workspace.CurrentCamera
			local aim = findWeaponAim()
			if aim then
				return aim.Position, aim.CFrame.LookVector
			end
			if cam then
				return cam.CFrame.Position, cam.CFrame.LookVector
			end
			return nil, nil
		end

		local function raycastTarget(origin, dir, maxDistance)
			local include = {}
			for _, player in ipairs(Players:GetPlayers()) do
				if not shouldIgnore(player) then
					local char = player.Character
					if char then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum and (tonumber(hum.Health) or 0) > 0 then
							include[#include + 1] = char
						end
					end
				end
			end
			if #include == 0 then
				return nil
			end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = include
			local ok, result = pcall(function()
				return workspace:Raycast(origin, dir * maxDistance, params)
			end)
			if not ok or result == nil or result.Instance == nil then
				return nil
			end
			local hit = result.Instance
			for _, targetChar in ipairs(include) do
				if hit == targetChar or hit:IsDescendantOf(targetChar) then
					return { char = targetChar, part = hit, distance = result.Distance }
				end
			end
			return nil
		end

		local function hasLineOfSight(origin, dir, targetChar, hitDistance)
			local localChar = LocalPlayer and LocalPlayer.Character
			local cam = workspace.CurrentCamera
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local filter = { targetChar }
			if localChar then
				filter[#filter + 1] = localChar
			end
			if cam then
				filter[#filter + 1] = cam
			end
			params.FilterDescendantsInstances = filter
			local remaining = hitDistance
			local start = origin
			for _ = 1, 6 do
				if remaining <= 0.05 then
					return true
				end
				local ok, result = pcall(function()
					return workspace:Raycast(start, dir * remaining, params)
				end)
				if not ok or result == nil or result.Instance == nil then
					return true
				end
				local hit = result.Instance
				local anchored = hit.Anchored == true
				local transparent = (tonumber(hit.Transparency) or 0) > 0
				local noCollide = hit.CanCollide == false
				if anchored and (transparent or noCollide) then
					start = result.Position + dir * 0.05
					remaining -= result.Distance + 0.05
				else
					return false
				end
			end
			return false
		end

		local function findTarget(cam, maxDistance, visibleOnly)
			local function passes(origin, dir, target)
				if not target or not origin or not dir then
					return nil
				end
				if visibleOnly and not hasLineOfSight(origin, dir, target.char, target.distance) then
					return nil
				end
				return target
			end
			local origin, dir = getShotRay()
			if origin and dir then
				local target = passes(origin, dir, raycastTarget(origin, dir, maxDistance))
				if target then
					return target
				end
			end
			if not cam then
				return nil
			end
			local camPos = cam.CFrame.Position
			local camDir = cam.CFrame.LookVector
			local direct = passes(camPos, camDir, raycastTarget(camPos, camDir, maxDistance))
			if direct then
				return direct
			end
			local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
			local best = nil
			local bestDist = 6
			for _, player in ipairs(Players:GetPlayers()) do
				if not shouldIgnore(player) then
					local char = player.Character
					if char then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum and (tonumber(hum.Health) or 0) > 0 then
							for _, name in ipairs({ "Head", "UpperTorso", "Torso", "HumanoidRootPart" }) do
								local part = char:FindFirstChild(name)
								if part and part:IsA("BasePart") then
									local pos = part.Position
									local distance = (pos - camPos).Magnitude
									if distance <= maxDistance and distance > 0.01 then
										local screen = cam:WorldToViewportPoint(pos)
										if screen.Z > 0 then
											local screenDist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
											if screenDist <= bestDist then
												local dirToPart = (pos - camPos) / distance
												if passes(camPos, dirToPart, { char = char, part = part, distance = distance }) then
													best = { char = char, part = part, distance = distance }
													bestDist = screenDist
												end
											end
										end
									end
								end
							end
						end
					end
				end
			end
			return best
		end

		local function getMouseFunction(fnName)
			local env = getExecutorEnv()
			if env and type(env[fnName]) == "function" then
				return env[fnName]
			end
			if typeof(getfenv) == "function" then
				local ok, fenv = pcall(getfenv)
				if ok and type(fenv) == "table" and type(fenv[fnName]) == "function" then
					return fenv[fnName]
				end
			end
			local okGlobal, globalFn = pcall(function()
				if fnName == "mouse1click" then
					return mouse1click
				elseif fnName == "mouse1press" then
					return mouse1press
				elseif fnName == "mouse1release" then
					return mouse1release
				end
				return nil
			end)
			if okGlobal and type(globalFn) == "function" then
				return globalFn
			end
			return nil
		end
		local reportedClick = false
		local function reportMethod(method)
			if reportedClick then
				return
			end
			reportedClick = true
			RuntimeCleanups.notify("TriggerBot: click via " .. tostring(method))
		end
		local function fireMouseConnections(signal)
			if signal == nil then
				return false
			end
			if typeof(firesignal) == "function" then
				local okSignal = pcall(firesignal, signal)
				if okSignal then
					return true
				end
			end
			if typeof(getconnections) ~= "function" then
				return false
			end
			local ok, conns = pcall(getconnections, signal)
			if not ok or type(conns) ~= "table" or #conns == 0 then
				return false
			end
			local fired = false
			for _, conn in ipairs(conns) do
				local fn = type(conn) == "table" and (conn.Function or conn.func or conn.Callback or conn.callback) or nil
				if type(fn) == "function" then
					local okCall = pcall(fn)
					if okCall then
						fired = true
					end
				end
			end
			return fired
		end
		local function click()
			if type(RuntimeCleanups.wallbangShot) == "function" then
				task.delay(0.02, function()
					pcall(RuntimeCleanups.wallbangShot)
				end)
			end
			local okMouse, mouse = pcall(function()
				return LocalPlayer:GetMouse()
			end)
			if okMouse and mouse then
				if fireMouseConnections(mouse.Button1Down) then
					task.delay(0.08, function()
						pcall(function()
							fireMouseConnections(mouse.Button1Up)
						end)
					end)
					local localChar = LocalPlayer and LocalPlayer.Character
					local tool = localChar and localChar:FindFirstChildOfClass("Tool")
					if tool then
						pcall(function()
							fireMouseConnections(tool.Activated)
						end)
					end
					reportMethod("mouse connections")
					return
				end
			end
			local clickFn = getMouseFunction("mouse1click")
			if clickFn then
				pcall(clickFn)
				reportMethod("mouse1click")
				return
			end
			local press = getMouseFunction("mouse1press")
			local release = getMouseFunction("mouse1release")
			if press and release then
				pcall(press)
				task.delay(0.08, function()
					pcall(release)
				end)
				reportMethod("mouse1press/release")
				return
			end
			local okVim, vim = pcall(function()
				return game:GetService("VirtualInputManager")
			end)
			if okVim and vim then
				pcall(function()
					vim:SendMouseButtonEvent(0, 0, 0, true, game, 1)
				end)
				task.delay(0.05, function()
					pcall(function()
						vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
					end)
				end)
				reportMethod("VirtualInputManager")
			end
		end

		local function hasToolEquipped()
			local char = LocalPlayer and LocalPlayer.Character
			if not char then
				return false
			end
			local ok, tool = pcall(function()
				return char:FindFirstChildOfClass("Tool")
			end)
			return ok and tool ~= nil
		end

		local conn = RunService.RenderStepped:Connect(function(dt)
			if Unloaded or not module.active or overlayVisible then
				holdTime = 0
				nextClick = 0
				lastTargetChar = nil
				return
			end
			if not hasToolEquipped() then
				holdTime = 0
				nextClick = 0
				lastTargetChar = nil
				return
			end
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local target = findTarget(cam, tonumber(S.maxDistance) or 200, S.visibleOnly ~= false)
			if not target then
				holdTime = 0
				lastTargetChar = nil
				return
			end
			if lastTargetChar ~= target.char then
				lastTargetChar = target.char
				holdTime = 0
			end
			local now = os.clock()
			if nextClick > now then
				return
			end
			holdTime += tonumber(dt) or 0
			local delay = math.clamp(tonumber(S.delay) or 60, 0, 500) / 1000
			if holdTime >= delay then
				click()
				holdTime = 0
				nextClick = now + 0.11
			end
		end)
		track(conn)
		RuntimeCleanups.triggerbot = function()
			pcall(function()
				conn:Disconnect()
			end)
		end
	end
	initTriggerBot()
end

-- COMBAT: Wallbang, sends regular weapon damage to targets blocked by walls.
do
	local function initWallbang()
		local module = ModuleByName["Wallbang"]
		if not module then
			return
		end
		local thirdPersonModule = ModuleByName["Third Person Camera"]
		local S = RuntimeCleanups.settingProxy(module, {
			range = 500,
			fov = 8,
			ignoreFriends = true,
			teamsMode = "Only Listed",
			teams = "",
		})
		module.confirmToggle = true
		module.confirmMessage = "Wallbang sends direct damage through walls. Ban risk."
		local nextShot = 0

		local function isIgnored(player)
			if player == nil or player == LocalPlayer then
				return true
			end
			if S.ignoreFriends ~= false and type(RuntimeCleanups.isFriendPlayer) == "function" and RuntimeCleanups.isFriendPlayer(player) then
				return true
			end
			if type(RuntimeCleanups.isSameTeam) == "function" and RuntimeCleanups.isSameTeam(player) then
				return true
			end
			if type(RuntimeCleanups.teamFilterPasses) == "function" and not RuntimeCleanups.teamFilterPasses(tostring(S.teamsMode or "Only Listed"), tostring(S.teams or ""), player) then
				return true
			end
			if type(RuntimeCleanups.isModDetected) == "function" and RuntimeCleanups.isModDetected(player) then
				return true
			end
			return false
		end

		local function weaponStats(tool)
			local lower = string.lower(tostring(tool and tool.Name or ""))
			if string.find(lower, "ak47", 1, true) or string.find(lower, "ak-47", 1, true) then
				return { damage = 74, headx = 5, wallx = 0.6, rpm = 0.1 }
			end
			if string.find(lower, "mk18", 1, true) then
				return { damage = 70, headx = 5, wallx = 0.6, rpm = 0.0706 }
			end
			if string.find(lower, "svdm", 1, true) then
				return { damage = 115, headx = 8, wallx = 0.7, rpm = 0.4 }
			end
			if string.find(lower, "ak-308", 1, true) or string.find(lower, "ak308", 1, true) then
				return { damage = 76, headx = 5, wallx = 0.7, rpm = 0.0857 }
			end
			if string.find(lower, "1911", 1, true) then
				return { damage = 61, headx = 4.3, wallx = 0.5, rpm = 0.12 }
			end
			if string.find(lower, "glock 18", 1, true) or string.find(lower, "glock18", 1, true) or string.find(lower, "g18", 1, true) then
				return { damage = 50, headx = 4, wallx = 0.5, rpm = 0.06 }
			end
			if string.find(lower, "glock 17", 1, true) or string.find(lower, "glock17", 1, true) or string.find(lower, "g17", 1, true) then
				return { damage = 50, headx = 4, wallx = 0.5, rpm = 0.12 }
			end
			if string.find(lower, "draco", 1, true) then
				return { damage = 65, headx = 5, wallx = 0.54, rpm = 0.12 }
			end
			if string.find(lower, "usp tactical", 1, true) or string.find(lower, "usp", 1, true) then
				return { damage = 61, headx = 4.3, wallx = 0.5, rpm = 0.12 }
			end
			return { damage = 60, headx = 5, wallx = 0.6, rpm = 0.1 }
		end
		RuntimeCleanups.weaponStats = weaponStats

		local function isBlocked(origin, part, targetChar)
			local localChar = LocalPlayer and LocalPlayer.Character
			local cam = workspace.CurrentCamera
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local filter = { targetChar }
			if localChar then
				filter[#filter + 1] = localChar
			end
			if cam then
				filter[#filter + 1] = cam
			end
			params.FilterDescendantsInstances = filter
			local targetPos = part.Position
			local current = origin
			local remaining = targetPos - current
			if remaining.Magnitude < 0.01 then
				return false
			end
			for _ = 1, 6 do
				local ok, result = pcall(function()
					return workspace:Raycast(current, remaining, params)
				end)
				if not ok or result == nil or result.Instance == nil then
					return false
				end
				local hit = result.Instance
				if hit.Anchored == true and ((tonumber(hit.Transparency) or 0) > 0 or hit.CanCollide == false) then
					current = result.Position + remaining.Unit * 0.05
					remaining = targetPos - current
				else
					return true
				end
			end
			return false
		end

		local function findBlockedTarget()
			local cam = workspace.CurrentCamera
			if not cam then
				return nil
			end
			local camPos = cam.CFrame.Position
			local inset = Vector2.new(0, 0)
			pcall(function()
				inset = game:GetService("GuiService"):GetGuiInset()
			end)
			local centers = { Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5) }
			if thirdPersonModule ~= nil and thirdPersonModule.active == true then
				local okMouse, mousePos = pcall(function()
					return UserInputService:GetMouseLocation()
				end)
				if okMouse and mousePos ~= nil then
					centers = {
						mousePos,
						Vector2.new(mousePos.X - inset.X, mousePos.Y - inset.Y),
					}
				end
			end
			local fov = tonumber(S.fov) or 8
			local maxDistance = tonumber(S.range) or 500
			local best = nil
			local bestScreen = fov
			for _, player in ipairs(Players:GetPlayers()) do
				if not isIgnored(player) then
					local char = player.Character
					if char then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum and (tonumber(hum.Health) or 0) > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead then
							for _, name in ipairs({ "Head", "UpperTorso", "Torso" }) do
								local part = char:FindFirstChild(name)
								if part and part:IsA("BasePart") then
									local pos = part.Position
									if (pos - camPos).Magnitude <= maxDistance then
										local screen = cam:WorldToViewportPoint(pos)
										if screen.Z > 0 then
											local sp = Vector2.new(screen.X, screen.Y)
											local screenDist = math.huge
											for _, center in ipairs(centers) do
												local d = (sp - center).Magnitude
												if d < screenDist then
													screenDist = d
												end
											end
											if screenDist <= bestScreen and isBlocked(camPos, part, char) then
												best = { char = char, part = part }
												bestScreen = screenDist
											end
										end
									end
								end
							end
						end
					end
				end
			end
			return best
		end

		local function tryShot()
			if Unloaded or module.active ~= true or overlayVisible then
				return
			end
			local now = os.clock()
			if now < nextShot then
				return
			end
			local char = LocalPlayer and LocalPlayer.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			if not tool then
				return
			end
			local target = findBlockedTarget()
			if not target then
				return
			end
			local stats = weaponStats(tool)
			nextShot = now + math.max(tonumber(stats.rpm) or 0.08, 0.06)
			local base = stats.damage
			if target.part.Name == "Head" then
				base = base * stats.headx
			end
			local damage = base * stats.wallx
			local coms = game:GetService("ReplicatedStorage"):FindFirstChild("Coms")
			if coms then
				pcall(function()
					coms:FireServer("damage", damage, tool, target.char, target.part)
				end)
			end
		end
		RuntimeCleanups.wallbangShot = tryShot

		local conn = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				tryShot()
			end
		end)
		track(conn)
		RuntimeCleanups.wallbang = function()
			pcall(function()
				conn:Disconnect()
			end)
		end
	end
	initWallbang()
end

-- COMBAT: Silent Aim, fires at targets in the circle and redirects damage.
do
	local function initSilentAim()
		local module = ModuleByName["Silent Aim"]
		if not module then
			return
		end
		local thirdPersonModule = ModuleByName["Third Person Camera"]
		local S = RuntimeCleanups.settingProxy(module, {
			circleSize = 80,
			maxDistance = 500,
			delay = 60,
			visibleOnly = true,
			ignoreFriends = true,
			teamsMode = "Only Listed",
			teams = "",
			autoReload = true,
			autoCock = true,
		})
		module.confirmToggle = true
		module.confirmMessage = "Silent Aim fires at targets in the circle and redirects shots. Ban risk."
		local holdTime = 0
		local nextShot = 0
		local lastTargetChar = nil

		local circle = make("Frame", {
			Name = "SilentAimCircle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(160, 160),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 4000,
			Parent = screenGui,
		})
		make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = circle })
		make("UIStroke", { Color = Palette.Highlight, Thickness = 1.5, Transparency = 0.15, Parent = circle })
		local dot = make("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(3, 3),
			BackgroundColor3 = Palette.Highlight,
			BorderSizePixel = 0,
			Parent = circle,
		})
		make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })

		local weaponKeywords = { "glock", "1911", "draco", "ak-47", "ak47", "ak-308", "ak308", "svdm", "remington", "mk18", "usp", "g18" }
		local function isWeaponTool(tool)
			if not tool then
				return false
			end
			local lower = string.lower(tostring(tool.Name or ""))
			for _, keyword in ipairs(weaponKeywords) do
				if string.find(lower, keyword, 1, true) then
					return true
				end
			end
			return false
		end

		local function isIgnored(player)
			if player == nil or player == LocalPlayer then
				return true
			end
			if S.ignoreFriends ~= false and type(RuntimeCleanups.isFriendPlayer) == "function" and RuntimeCleanups.isFriendPlayer(player) then
				return true
			end
			if type(RuntimeCleanups.isSameTeam) == "function" and RuntimeCleanups.isSameTeam(player) then
				return true
			end
			if type(RuntimeCleanups.teamFilterPasses) == "function" and not RuntimeCleanups.teamFilterPasses(tostring(S.teamsMode or "Only Listed"), tostring(S.teams or ""), player) then
				return true
			end
			if type(RuntimeCleanups.isModDetected) == "function" and RuntimeCleanups.isModDetected(player) then
				return true
			end
			return false
		end

		local function isBlocked(origin, targetPos, targetChar)
			local localChar = LocalPlayer and LocalPlayer.Character
			local cam = workspace.CurrentCamera
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local filter = { targetChar }
			if localChar then
				filter[#filter + 1] = localChar
			end
			if cam then
				filter[#filter + 1] = cam
			end
			params.FilterDescendantsInstances = filter
			local dir = targetPos - origin
			if dir.Magnitude < 0.01 then
				return false
			end
			local start = origin
			local remaining = dir
			for _ = 1, 6 do
				local ok, result = pcall(function()
					return workspace:Raycast(start, remaining, params)
				end)
				if not ok or result == nil or result.Instance == nil then
					return false
				end
				local hit = result.Instance
				if hit.Anchored == true and ((tonumber(hit.Transparency) or 0) > 0 or hit.CanCollide == false) then
					start = result.Position + remaining.Unit * 0.05
					remaining = targetPos - start
				else
					return true
				end
			end
			return false
		end

		local ammoCount = nil
		local ammoToolName = nil
		local reloadingUntil = 0

		local function magCapacity(tool)
			local lower = string.lower(tostring(tool and tool.Name or ""))
			if string.find(lower, "svdm", 1, true) then
				return 10
			end
			if string.find(lower, "1911", 1, true) then
				return 7
			end
			if string.find(lower, "glock 17", 1, true) or string.find(lower, "glock17", 1, true) or string.find(lower, "g17", 1, true) then
				return 17
			end
			if string.find(lower, "glock 18", 1, true) or string.find(lower, "glock18", 1, true) or string.find(lower, "g18", 1, true) then
				return 17
			end
			if string.find(lower, "usp", 1, true) then
				return 12
			end
			if string.find(lower, "ak-308", 1, true) or string.find(lower, "ak308", 1, true) then
				return 20
			end
			return 30
		end

		local function pressKey(keyCode)
			local env = getExecutorEnv()
			if env and type(env.keypress) == "function" then
				pcall(env.keypress, keyCode)
				task.delay(0.08, function()
					if type(env.keyrelease) == "function" then
						pcall(env.keyrelease, keyCode)
					end
				end)
				return
			end
			local okVim, vim = pcall(function()
				return game:GetService("VirtualInputManager")
			end)
			if okVim and vim then
				pcall(function()
					vim:SendKeyEvent(true, keyCode, false, game)
				end)
				task.delay(0.08, function()
					pcall(function()
						vim:SendKeyEvent(false, keyCode, false, game)
					end)
				end)
			end
		end

		local function syncAmmo(tool)
			local name = tostring(tool and tool.Name or "")
			if ammoToolName ~= name or ammoCount == nil then
				ammoToolName = name
				ammoCount = magCapacity(tool)
				reloadingUntil = 0
			end
		end

		local function scheduleCock(toolName, delay)
			task.delay(delay, function()
				if Unloaded or module.active ~= true or overlayVisible then
					return
				end
				local char = LocalPlayer and LocalPlayer.Character
				local tool = char and char:FindFirstChildOfClass("Tool")
				if tool == nil or tostring(tool.Name or "") ~= toolName then
					return
				end
				if S.autoCock == false then
					return
				end
				pressKey(Enum.KeyCode.T)
				reloadingUntil = math.max(reloadingUntil, os.clock() + 0.8)
			end)
		end

		local function startReload(tool, now)
			ammoCount = magCapacity(tool)
			reloadingUntil = now + 2.0
			pressKey(Enum.KeyCode.R)
			scheduleCock(tostring(tool.Name or ""), 2.0)
		end

		local function findTarget(cam, center)
			center = center or Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
			local camPos = cam.CFrame.Position
			local radius = tonumber(S.circleSize) or 80
			local maxDistance = tonumber(S.maxDistance) or 500
			local visibleOnly = S.visibleOnly ~= false
			local best = nil
			local bestScreen = radius
			for _, player in ipairs(Players:GetPlayers()) do
				if not isIgnored(player) then
					local char = player.Character
					if char then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum and (tonumber(hum.Health) or 0) > 0 then
							for _, name in ipairs({ "Head", "UpperTorso", "Torso" }) do
								local part = char:FindFirstChild(name)
								if part and part:IsA("BasePart") then
									local pos = part.Position
									local distance = (pos - camPos).Magnitude
									if distance <= maxDistance then
										local screen = cam:WorldToViewportPoint(pos)
										if screen.Z > 0 then
											local screenDist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
											if screenDist <= bestScreen then
												if not visibleOnly or not isBlocked(camPos, pos, char) then
													best = { char = char, part = part, distance = distance }
													bestScreen = screenDist
												end
											end
										end
									end
								end
							end
						end
					end
				end
			end
			return best
		end

		local function getMouseFunction(fnName)
			local env = getExecutorEnv()
			if env and type(env[fnName]) == "function" then
				return env[fnName]
			end
			if typeof(getfenv) == "function" then
				local ok, fenv = pcall(getfenv)
				if ok and type(fenv) == "table" and type(fenv[fnName]) == "function" then
					return fenv[fnName]
				end
			end
			local okGlobal, globalFn = pcall(function()
				if fnName == "mouse1click" then
					return mouse1click
				elseif fnName == "mouse1press" then
					return mouse1press
				elseif fnName == "mouse1release" then
					return mouse1release
				end
				return nil
			end)
			if okGlobal and type(globalFn) == "function" then
				return globalFn
			end
			return nil
		end
		local function fireMouseConnections(signal)
			if signal == nil then
				return false
			end
			if typeof(firesignal) == "function" then
				local okSignal = pcall(firesignal, signal)
				if okSignal then
					return true
				end
			end
			if typeof(getconnections) ~= "function" then
				return false
			end
			local ok, conns = pcall(getconnections, signal)
			if not ok or type(conns) ~= "table" or #conns == 0 then
				return false
			end
			local fired = false
			for _, conn in ipairs(conns) do
				local fn = type(conn) == "table" and (conn.Function or conn.func or conn.Callback or conn.callback) or nil
				if type(fn) == "function" then
					local okCall = pcall(fn)
					if okCall then
						fired = true
					end
				end
			end
			return fired
		end
		local function clickWeapon()
			local okMouse, mouse = pcall(function()
				return LocalPlayer:GetMouse()
			end)
			if okMouse and mouse then
				if fireMouseConnections(mouse.Button1Down) then
					task.delay(0.08, function()
						pcall(function()
							fireMouseConnections(mouse.Button1Up)
						end)
					end)
					local localChar = LocalPlayer and LocalPlayer.Character
					local tool = localChar and localChar:FindFirstChildOfClass("Tool")
					if tool then
						pcall(function()
							fireMouseConnections(tool.Activated)
						end)
					end
					return true
				end
			end
			local clickFn = getMouseFunction("mouse1click")
			if clickFn then
				pcall(clickFn)
				return true
			end
			local press = getMouseFunction("mouse1press")
			local release = getMouseFunction("mouse1release")
			if press and release then
				pcall(press)
				task.delay(0.08, function()
					pcall(release)
				end)
				return true
			end
			local okVim, vim = pcall(function()
				return game:GetService("VirtualInputManager")
			end)
			if okVim and vim then
				pcall(function()
					vim:SendMouseButtonEvent(0, 0, 0, true, game, 1)
				end)
				task.delay(0.05, function()
					pcall(function()
						vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
					end)
				end)
				return true
			end
			return false
		end

		local function rayHitsTarget(cam, targetChar)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { targetChar }
			local ok, result = pcall(function()
				return workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 1000, params)
			end)
			return ok and result ~= nil and result.Instance ~= nil
		end

		local function sendDamage(tool, target, cam)
			local stats = RuntimeCleanups.weaponStats and RuntimeCleanups.weaponStats(tool) or { damage = 60, headx = 5, wallx = 0.6 }
			local base = stats.damage
			if target.part.Name == "Head" then
				base = base * stats.headx
			end
			if isBlocked(cam.CFrame.Position, target.part.Position, target.char) then
				base = base * stats.wallx
			end
			local coms = game:GetService("ReplicatedStorage"):FindFirstChild("Coms")
			if coms then
				pcall(function()
					coms:FireServer("damage", base, tool, target.char, target.part)
				end)
			end
		end

		local conn = RunService.RenderStepped:Connect(function(dt)
			local active = module.active == true and not Unloaded and not overlayVisible
			if not active then
				if circle.Visible then
					circle.Visible = false
				end
				holdTime = 0
				lastTargetChar = nil
				nextShot = 0
				return
			end
			local radius = tonumber(S.circleSize) or 80
			local diameter = radius * 2
			if circle.Size ~= UDim2.fromOffset(diameter, diameter) then
				circle.Size = UDim2.fromOffset(diameter, diameter)
			end
			if not circle.Visible then
				circle.Visible = true
			end
			local cam = workspace.CurrentCamera
			local char = LocalPlayer and LocalPlayer.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			local center = cam and Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5) or Vector2.new(0, 0)
			local followCursor = cam ~= nil and tool ~= nil and isWeaponTool(tool) and thirdPersonModule ~= nil and thirdPersonModule.active == true
			if followCursor then
				pcall(function()
					local mousePos = UserInputService:GetMouseLocation()
					circle.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
					center = mousePos
				end)
			else
				circle.Position = UDim2.fromScale(0.5, 0.5)
			end
			if not cam or not tool or not isWeaponTool(tool) then
				holdTime = 0
				lastTargetChar = nil
				return
			end
			syncAmmo(tool)
			local nowAmmo = os.clock()
			if reloadingUntil > nowAmmo then
				return
			end
			if ammoCount ~= nil and ammoCount <= 0 then
				if S.autoReload == true then
					startReload(tool, nowAmmo)
				end
				return
			end
			local target = findTarget(cam, center)
			if not target then
				holdTime = 0
				lastTargetChar = nil
				return
			end
			if lastTargetChar ~= target.char then
				lastTargetChar = target.char
				holdTime = 0
			end
			local now = os.clock()
			if nextShot > now then
				return
			end
			holdTime += tonumber(dt) or 0
			local delay = math.clamp(tonumber(S.delay) or 60, 0, 500) / 1000
			if holdTime < delay then
				return
			end
			holdTime = 0
			local stats = RuntimeCleanups.weaponStats and RuntimeCleanups.weaponStats(tool) or { rpm = 0.1 }
			nextShot = now + math.max(tonumber(stats.rpm) or 0.1, 0.06)
			if not clickWeapon() then
				return
			end
			if ammoCount ~= nil then
				ammoCount -= 1
			end
			local blocked = isBlocked(cam.CFrame.Position, target.part.Position, target.char)
			if not (rayHitsTarget(cam, target.char) and not blocked) then
				task.delay(0.02, function()
					if not Unloaded then
						sendDamage(tool, target, cam)
					end
				end)
			end
		end)
		track(UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.R and module.active == true and not overlayVisible then
				if os.clock() >= reloadingUntil then
					local char = LocalPlayer and LocalPlayer.Character
					local tool = char and char:FindFirstChildOfClass("Tool")
					if tool and isWeaponTool(tool) then
						ammoCount = magCapacity(tool)
						ammoToolName = tostring(tool.Name or "")
						reloadingUntil = os.clock() + 2.0
						scheduleCock(tostring(tool.Name or ""), 2.0)
					end
				end
			end
		end))
		track(conn)
		RuntimeCleanups.silentAim = function()
			pcall(function()
				conn:Disconnect()
			end)
			pcall(function()
				circle:Destroy()
			end)
		end
	end
	initSilentAim()
end

-- COMBAT: Taser Aimbot, fires the Taser remote at filtered targets near the crosshair.
do
	local function initTaserAimbot()
		local module = ModuleByName["Taser Aimbot"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, {
			fov = 60,
			maxDistance = 200,
			delay = 500,
			targetPart = "Torso",
			visibleOnly = true,
			ignoreFriends = true,
			teamsMode = "Only Listed",
			teams = "",
		})
		module.confirmToggle = true
		module.confirmMessage = "Taser Aimbot fires the Taser directly at targets near the crosshair. Ban risk."
		local holdTime = 0
		local nextShot = 0
		local lastTargetChar = nil

		local function isIgnored(player)
			if player == nil or player == LocalPlayer then
				return true
			end
			if S.ignoreFriends ~= false and type(RuntimeCleanups.isFriendPlayer) == "function" and RuntimeCleanups.isFriendPlayer(player) then
				return true
			end
			if type(RuntimeCleanups.isSameTeam) == "function" and RuntimeCleanups.isSameTeam(player) then
				return true
			end
			if type(RuntimeCleanups.teamFilterPasses) == "function" and not RuntimeCleanups.teamFilterPasses(tostring(S.teamsMode or "Only Listed"), tostring(S.teams or ""), player) then
				return true
			end
			if type(RuntimeCleanups.isModDetected) == "function" and RuntimeCleanups.isModDetected(player) then
				return true
			end
			return false
		end

		local function findTaser(char)
			local tool = char and char:FindFirstChildOfClass("Tool")
			if tool == nil then
				return nil, nil
			end
			local lower = string.lower(tostring(tool.Name or ""))
			if not string.find(lower, "taser", 1, true) and not string.find(lower, "stun gun", 1, true) then
				return nil, nil
			end
			local remote = nil
			pcall(function()
				local scriptObj = tool:FindFirstChild("Script")
				if scriptObj then
					remote = scriptObj:FindFirstChild("RemoteEvent")
				end
				if remote == nil then
					for _, desc in ipairs(tool:GetDescendants()) do
						if desc:IsA("RemoteEvent") then
							remote = desc
							break
						end
					end
				end
			end)
			return tool, remote
		end

		local function isVisible(camPos, part, targetChar)
			local localChar = LocalPlayer and LocalPlayer.Character
			local cam = workspace.CurrentCamera
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local filter = { targetChar }
			if localChar then
				filter[#filter + 1] = localChar
			end
			if cam then
				filter[#filter + 1] = cam
			end
			params.FilterDescendantsInstances = filter
			local origin = camPos
			local targetPos = part.Position
			local dir = targetPos - origin
			if dir.Magnitude < 0.01 then
				return true
			end
			for _ = 1, 6 do
				local remaining = targetPos - origin
				if remaining.Magnitude < 0.05 then
					return true
				end
				local ok, result = pcall(function()
					return workspace:Raycast(origin, remaining, params)
				end)
				if not ok or result == nil or result.Instance == nil then
					return true
				end
				local hit = result.Instance
				if hit.Anchored == true and ((tonumber(hit.Transparency) or 0) > 0 or hit.CanCollide == false) then
					origin = result.Position + remaining.Unit * 0.05
				else
					return false
				end
			end
			return false
		end

		local function candidatePart(char, mode)
			if mode == "Head" then
				local head = char:FindFirstChild("Head")
				if head and head:IsA("BasePart") then
					return head
				end
			end
			for _, name in ipairs({ "Torso", "UpperTorso", "HumanoidRootPart", "Head" }) do
				local part = char:FindFirstChild(name)
				if part and part:IsA("BasePart") then
					return part
				end
			end
			return nil
		end

		local function findTarget(cam)
			local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
			local camPos = cam.CFrame.Position
			local maxDistance = tonumber(S.maxDistance) or 200
			local fov = tonumber(S.fov) or 60
			local mode = tostring(S.targetPart or "Torso")
			local visibleOnly = S.visibleOnly ~= false
			local best = nil
			local bestScreen = fov
			for _, player in ipairs(Players:GetPlayers()) do
				if not isIgnored(player) then
					local char = player.Character
					if char then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum and (tonumber(hum.Health) or 0) > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead then
							local part = candidatePart(char, mode)
							if part then
								local pos = part.Position
								if (pos - camPos).Magnitude <= maxDistance then
									local screen = cam:WorldToViewportPoint(pos)
									if screen.Z > 0 then
										local screenDist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
										if screenDist <= bestScreen then
											if not visibleOnly or isVisible(camPos, part, char) then
												best = { char = char, part = part }
												bestScreen = screenDist
											end
										end
									end
								end
							end
						end
					end
				end
			end
			return best
		end

		local conn = RunService.RenderStepped:Connect(function(dt)
			if Unloaded or module.active ~= true or overlayVisible then
				holdTime = 0
				nextShot = 0
				lastTargetChar = nil
				return
			end
			local cam = workspace.CurrentCamera
			local char = LocalPlayer and LocalPlayer.Character
			if cam == nil or char == nil then
				return
			end
			local tool, remote = findTaser(char)
			if tool == nil or remote == nil then
				holdTime = 0
				lastTargetChar = nil
				return
			end
			local target = findTarget(cam)
			if target == nil then
				holdTime = 0
				lastTargetChar = nil
				return
			end
			if lastTargetChar ~= target.char then
				lastTargetChar = target.char
				holdTime = 0
			end
			local now = os.clock()
			if nextShot > now then
				return
			end
			holdTime += tonumber(dt) or 0
			local delay = math.clamp(tonumber(S.delay) or 500, 0, 3000) / 1000
			if holdTime >= delay then
				holdTime = 0
				nextShot = now + math.max(delay, 0.1)
				local pos = target.part.Position
				pcall(function()
					remote:FireServer(pos)
				end)
			end
		end)
		track(conn)
		RuntimeCleanups.taserAimbot = function()
			pcall(function()
				conn:Disconnect()
			end)
		end
	end
	initTaserAimbot()
end

-- COMBAT: Ziptie Aura, uses the Zipties tool remote ("use", target) on filtered players in range.
do
	local function initZiptieAura()
		local module = ModuleByName["Ziptie Aura"]
		if not module then
			return
		end
		local S = RuntimeCleanups.settingProxy(module, {
			range = 15,
			backCuffOnly = true,
			teamsMode = "Only Listed",
			teams = "",
			playersMode = "Only Listed",
			players = "",
		})
		local active = false
		local elapsed = 0
		local lastIndex = 0
		local lastFired = {}
		local INTERVAL = 0.25

		local function parseTokens(raw)
			local tokens = {}
			for piece in string.gmatch(tostring(raw or ""), "[^,;\\n]+") do
				local token = string.match(piece, "^%s*(.-)%s*$")
				token = string.lower(token)
				if token ~= "" then
					if string.sub(token, 1, 1) == "@" then
						token = string.sub(token, 2)
					end
					tokens[#tokens + 1] = token
				end
			end
			return tokens
		end
		local function listMatches(tokens, values)
			for _, token in ipairs(tokens) do
				for _, value in ipairs(values) do
					if value ~= "" and string.find(value, token, 1, true) then
						return true
					end
				end
			end
			return false
		end
		local function passesRule(mode, tokens, values)
			if #tokens == 0 then
				return true
			end
			local listed = listMatches(tokens, values)
			if mode == "Except Listed" then
				return not listed
			end
			return listed
		end
		local function playerAllowed(player)
			if type(RuntimeCleanups.isFriendPlayer) == "function" and RuntimeCleanups.isFriendPlayer(player) then
				return false
			end
			if type(RuntimeCleanups.isSameTeam) == "function" and RuntimeCleanups.isSameTeam(player) then
				return false
			end
			local teamValues = {}
			local okTeam, team = pcall(function()
				return player.Team
			end)
			if okTeam and team then
				teamValues[#teamValues + 1] = string.lower(tostring(team.Name or ""))
				local okColor, teamColor = pcall(function()
					return player.TeamColor
				end)
				if okColor and teamColor then
					teamValues[#teamValues + 1] = string.lower(tostring(teamColor.Name or ""))
				end
			end
			local teamTokens = parseTokens(S.teams)
			if not passesRule(S.teamsMode, teamTokens, teamValues) then
				return false
			end
			local playerValues = {
				string.lower(tostring(player.Name or "")),
				string.lower(tostring(player.DisplayName or "")),
				tostring(player.UserId or ""),
			}
			local playerTokens = parseTokens(S.players)
			return passesRule(S.playersMode, playerTokens, playerValues)
		end
		local lastMissingToast = 0
		local function getTool()
			local char = LocalPlayer and LocalPlayer.Character
			if not char then
				return nil, nil, nil, nil
			end
			local tool = char:FindFirstChild("Zipties")
			if not tool and LocalPlayer then
				local okB, backpack = pcall(function()
					return LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:FindFirstChild("Backpack")
				end)
				if okB and backpack then
					tool = backpack:FindFirstChild("Zipties")
				end
			end
			if not tool then
				return nil, char, nil, nil
			end
			local okTool, isTool = pcall(function()
				return tool:IsA("Tool")
			end)
			if not okTool or not isTool then
				return nil, char, nil, nil
			end
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum and tool.Parent ~= char and type(hum.EquipTool) == "function" then
				pcall(function()
					hum:EquipTool(tool)
				end)
			end
			if tool.Parent ~= char then
				return tool, char, hum, nil
			end
			local okEv, ev = pcall(function()
				return tool:FindFirstChild("ev")
			end)
			if not okEv or not ev then
				return tool, char, hum, nil
			end
			return tool, char, hum, ev
		end

		local conn = RunService.Heartbeat:Connect(function(dt)
			local want = RuntimeCleanups.moduleActive(module)
			if want ~= active then
				if want then
					active = true
					RuntimeCleanups.notify("Ziptie Aura active.")
				else
					active = false
					lastFired = {}
				end
			end
			if not active then
				return
			end
			elapsed += tonumber(dt) or 0
			if elapsed < INTERVAL then
				return
			end
			elapsed = 0
			local tool, char, hum, ev = getTool()
			if not tool or not char or not hum or not ev or tool.Parent ~= char then
				local now = os.clock()
				if not tool and now - lastMissingToast > 5 then
					lastMissingToast = now
					RuntimeCleanups.notify("Ziptie Aura requires Zipties in your inventory.")
				end
				return
			end
			local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso")
			if not root then
				return
			end
			local range = tonumber(S.range) or 15
			local myPos = root.Position
			local candidates = {}
			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= LocalPlayer and playerAllowed(player) then
					local targetChar = player.Character
					if targetChar then
						local targetHum = targetChar:FindFirstChildOfClass("Humanoid")
						local targetRoot = targetChar:FindFirstChild("HumanoidRootPart") or targetChar:FindFirstChild("UpperTorso") or targetChar:FindFirstChild("Torso") or targetChar:FindFirstChild("Head")
						if targetHum and targetRoot and (tonumber(targetHum.Health) or 0) > 0 then
							local okDist, dist = pcall(function()
								return (targetRoot.Position - myPos).Magnitude
							end)
							local behindOk = true
							if S.backCuffOnly ~= false then
								local okDot, dot = pcall(function()
									local look = targetRoot.CFrame.LookVector
									local toMe = (myPos - targetRoot.Position)
									if toMe.Magnitude < 0.01 then
										return 0
									end
									return look:Dot(toMe.Unit)
								end)
								behindOk = okDot and dot ~= nil and dot < -0.15
							end
							if okDist and dist ~= nil and dist <= range and behindOk then
								candidates[#candidates + 1] = { player = player, part = targetRoot }
							end
						end
					end
				end
			end
			if #candidates == 0 then
				return
			end
			lastIndex = (lastIndex % #candidates) + 1
			local chosen = candidates[lastIndex]
			local now = os.clock()
			local last = lastFired[chosen.player]
			if last and now - last < 0.5 then
				return
			end
			lastFired[chosen.player] = now
			pcall(function()
				ev:FireServer("use", chosen.part)
			end)
		end)
		track(conn)
		RuntimeCleanups.ziptieAura = function()
			active = false
			lastFired = {}
		end
	end
	initZiptieAura()
end



-- MOVEMENT: Speed, JumpPower, Gravity.
do
	local function initBasicMovement()
		local speedModule = ModuleByName["Speed"]
		local jumpModule = ModuleByName["JumpPower"]
		local gravityModule = ModuleByName["Gravity"]
		local function defaultSpeed()
			return 16
		end
		local function defaultJump()
			return 25
		end
		local function bindResetButton(module, buttonId, settingId, defaultValue)
			if not module then
				return
			end
			local button = module.settingById and module.settingById[buttonId]
			if not button then
				return
			end
			button.onClick = function()
				local setting = module.settingById and module.settingById[settingId]
				if setting then
					setting.value = defaultValue
					refreshSetting(setting)
					saveState()
				end
			end
		end
		bindResetButton(speedModule, "resetSpeed", "speed", defaultSpeed())
		bindResetButton(jumpModule, "resetJumpPower", "jumpPower", defaultJump())
		bindResetButton(gravityModule, "resetGravity", "gravity", 170)
		local origGravity = workspace.Gravity
		local speedOrig = nil
		local jumpOrigPower = nil
		local jumpOrigUse = nil
		local speedActive = false
		local jumpActive = false
		local gravityActive = false

		local function getHum()
			local char = LocalPlayer and LocalPlayer.Character
			if not char then
				return nil
			end
			return char:FindFirstChildOfClass("Humanoid")
		end

		local conn = RunService.Heartbeat:Connect(function()
			if speedModule then
				local want = RuntimeCleanups.moduleActive(speedModule)
				local hum = getHum()
				if want then
					speedActive = true
					if hum then
						local value = tonumber(speedModule.settingById.speed and speedModule.settingById.speed.value) or defaultSpeed()
						if hum.WalkSpeed ~= value then
							pcall(function()
								hum.WalkSpeed = value
							end)
						end
					end
				elseif speedActive then
					speedActive = false
					if hum then
						pcall(function()
							hum.WalkSpeed = defaultSpeed()
						end)
					end
				end
			end
			if jumpModule then
				local want = RuntimeCleanups.moduleActive(jumpModule)
				local hum = getHum()
				if want then
					if not jumpActive then
						jumpActive = true
						if hum then
							jumpOrigPower = hum.JumpPower
							jumpOrigUse = hum.UseJumpPower
						end
					end
					if hum then
						local value = tonumber(jumpModule.settingById.jumpPower and jumpModule.settingById.jumpPower.value) or defaultJump()
						if hum.UseJumpPower ~= true then
							pcall(function()
								hum.UseJumpPower = true
							end)
						end
						if hum.JumpPower ~= value then
							pcall(function()
								hum.JumpPower = value
							end)
						end
					end
				elseif jumpActive then
					jumpActive = false
					if hum and jumpOrigPower ~= nil then
						pcall(function()
							hum.JumpPower = jumpOrigPower
							if jumpOrigUse ~= nil then
								hum.UseJumpPower = jumpOrigUse
							end
						end)
					end
					jumpOrigPower = nil
					jumpOrigUse = nil
				end
			end
			if gravityModule then
				local want = RuntimeCleanups.moduleActive(gravityModule)
				if want then
					gravityActive = true
					local value = tonumber(gravityModule.settingById.gravity and gravityModule.settingById.gravity.value) or 170
					if workspace.Gravity ~= value then
						pcall(function()
							workspace.Gravity = value
						end)
					end
				elseif gravityActive then
					gravityActive = false
					pcall(function()
						workspace.Gravity = origGravity
					end)
				end
			end
		end)
		track(conn)
		RuntimeCleanups.basicMovement = function()
			speedActive = false
			jumpActive = false
			gravityActive = false
			local hum = getHum()
			if hum then
				pcall(function()
					hum.WalkSpeed = defaultSpeed()
				end)
				if jumpOrigPower ~= nil then
					pcall(function()
						hum.JumpPower = jumpOrigPower
						if jumpOrigUse ~= nil then
							hum.UseJumpPower = jumpOrigUse
						end
					end)
				end
			end
			pcall(function()
				workspace.Gravity = origGravity
			end)
		end
	end
	initBasicMovement()
end


-- RENDER: Remove Viewbob (locally disables the character's bob LocalScript).
do
	local function initRemoveViewbob()
		local module = ModuleByName["Remove Viewbob"]
		if not module then
			return
		end
		local disabledScripts = {}
		local conn = RunService.Heartbeat:Connect(function()
			local char = LocalPlayer and LocalPlayer.Character
			local bobScript = char and char:FindFirstChild("bob")
			local isScript = bobScript ~= nil and bobScript:IsA("LocalScript")
			local want = module.active == true and not Unloaded
			if want then
				if isScript and bobScript.Disabled ~= true then
					if disabledScripts[bobScript] == nil then
						disabledScripts[bobScript] = bobScript.Disabled == true
					end
					pcall(function()
						bobScript.Disabled = true
					end)
				end
			elseif next(disabledScripts) ~= nil then
				for scriptObj, wasDisabled in pairs(disabledScripts) do
					pcall(function()
						if scriptObj ~= nil and scriptObj.Parent ~= nil then
							scriptObj.Disabled = wasDisabled
						end
					end)
				end
				disabledScripts = {}
			end
		end)
		track(conn)
		RuntimeCleanups.removeViewbob = function()
			for scriptObj, wasDisabled in pairs(disabledScripts) do
				pcall(function()
					if scriptObj ~= nil and scriptObj.Parent ~= nil then
						scriptObj.Disabled = wasDisabled
					end
				end)
			end
			disabledScripts = {}
		end
	end
	initRemoveViewbob()
end

-- RENDER: Third Person Camera, free right-drag orbit camera with cursor crosshair.
do
	local function initThirdPersonCamera()
		local module = ModuleByName["Third Person Camera"]
		if not module then
			return
		end
		local silentModule = ModuleByName["Silent Aim"]
		local S = RuntimeCleanups.settingProxy(module, {
			distance = 7,
			height = 1.5,
			side = 1.5,
			mouseSensitivity = 5,
			redirectAim = true,
		})
		local keywords = { "glock", "1911", "draco", "ak-47", "ak47", "ak-308", "ak308", "svdm", "remington", "mk18", "usp", "g18", "g17" }

		local function isWeaponTool(tool)
			if not tool then
				return false
			end
			local okHas, has = pcall(function()
				return tool:FindFirstChild("ispg")
			end)
			if okHas and has then
				return true
			end
			local lower = string.lower(tostring(tool.Name or ""))
			for _, keyword in ipairs(keywords) do
				if string.find(lower, keyword, 1, true) then
					return true
				end
			end
			return false
		end

		local yaw = nil
		local pitch = nil
		local aimYaw = nil
		local applied = false
		local original = {}
		local hidCrosshair = false
		local rightHeld = false
		local spinX = 0
		local spinY = 0
		local lastMouseX = nil
		local lastMouseY = nil
		local aimSwaps = {}

		local cursorGui = make("ScreenGui", {
			Name = "BananaThirdPersonCrosshair",
			ResetOnSpawn = false,
			IgnoreGuiInset = false,
			DisplayOrder = 2147483645,
			Enabled = false,
			Parent = PlayerGui,
		})
		local cursorRoot = make("Frame", {
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(16, 16),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = cursorGui,
		})
		local function addBar(x, y, w, h)
			make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, h),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Parent = cursorRoot,
			})
		end
		addBar(0, 0, 2, 10)
		addBar(0, 0, 10, 2)
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(2, 2),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BorderSizePixel = 0,
			Parent = cursorRoot,
		})

		local function restoreCamera()
			if applied then
				applied = false
				pcall(function()
					if original.camType ~= nil and workspace.CurrentCamera ~= nil then
						workspace.CurrentCamera.CameraType = original.camType
					end
				end)
				pcall(function()
					if original.mode ~= nil then
						LocalPlayer.CameraMode = original.mode
					end
				end)
				pcall(function()
					if not overlayVisible then
						UserInputService.MouseBehavior = Enum.MouseBehavior.Default
						UserInputService.MouseIconEnabled = true
					end
				end)
				original = {}
			end
			if cursorGui.Enabled then
				cursorGui.Enabled = false
			end
			restoreAimProxy()
			if hidCrosshair then
				local banana = PlayerGui:FindFirstChild("BananaCrosshair")
				if banana then
					pcall(function()
						banana.Enabled = true
					end)
				end
				hidCrosshair = false
			end
		end

		local function currentForward()
			local cosP = math.cos(pitch)
			return Vector3.new(-math.sin(yaw) * cosP, math.sin(pitch), -math.cos(yaw) * cosP)
		end

		local function computeAimPoint(cam, viewportPos, char)
			local ray = nil
			pcall(function()
				ray = cam:ViewportPointToRay(viewportPos.X, viewportPos.Y)
			end)
			if ray == nil then
				return nil
			end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { char, cam }
			local ok, result = pcall(function()
				return workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
			end)
			if ok and result ~= nil and result.Instance ~= nil then
				return result.Position
			end
			return nil
		end

		local function restoreAimProxy()
			for _, state in pairs(aimSwaps) do
				pcall(function()
					if state.fake ~= nil then
						state.fake:Destroy()
					end
				end)
				pcall(function()
					if state.orig ~= nil and state.orig.Parent ~= nil then
						state.orig.Name = "aim"
					end
				end)
			end
			aimSwaps = {}
		end

		local function ensureAimProxy(char)
			local proxies = {}
			if char == nil then
				return proxies
			end
			local ok, children = pcall(function()
				return char:GetChildren()
			end)
			if not ok or type(children) ~= "table" then
				return proxies
			end
			for _, child in ipairs(children) do
				if child:IsA("Model") then
					local state = aimSwaps[child]
					if state == nil then
						local real = child:FindFirstChild("aim_banana_real")
						if real ~= nil and real:IsA("BasePart") then
							local fake = child:FindFirstChild("aim")
							if fake ~= nil and fake:IsA("BasePart") then
								local isFake = false
								pcall(function()
									isFake = fake:GetAttribute("BananaFakeAim") == true
								end)
								if isFake then
									pcall(function()
										fake:Destroy()
									end)
								end
							end
							pcall(function()
								real.Name = "aim"
							end)
						end
						local original = child:FindFirstChild("aim")
						if original ~= nil and original:IsA("BasePart") then
							local isFake = false
							pcall(function()
								isFake = original:GetAttribute("BananaFakeAim") == true
							end)
							if not isFake then
								local fake = Instance.new("Part")
								fake.Name = "aim"
								fake.Transparency = 1
								fake.Anchored = true
								fake.CanCollide = false
								fake.CanQuery = false
								fake.CanTouch = false
								fake.Massless = true
								fake.Size = Vector3.new(0.2, 0.2, 0.2)
								fake.CFrame = original.CFrame
								pcall(function()
									fake:SetAttribute("BananaFakeAim", true)
								end)
								local renamed = pcall(function()
									original.Name = "aim_banana_real"
								end)
								if renamed then
									fake.Parent = child
									state = { model = child, orig = original, fake = fake }
									aimSwaps[child] = state
								else
									pcall(function()
										fake:Destroy()
									end)
								end
							end
						end
						state = aimSwaps[child]
					end
					if state ~= nil and state.model ~= nil and state.model.Parent ~= nil and state.orig ~= nil and state.orig.Parent ~= nil and state.fake ~= nil and state.fake.Parent ~= nil then
						proxies[#proxies + 1] = state
					end
				end
			end
			return proxies
		end

		track(UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				rightHeld = true
			end
		end))
		track(UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				rightHeld = false
			end
		end))
		track(UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				spinX += input.Delta.X
				spinY += input.Delta.Y
			end
		end))

		local bindName = "BananaThirdPersonCamera"
		local bound = pcall(function()
			RunService:BindToRenderStep(bindName, Enum.RenderPriority.Last.Value, function()
				local want = module.active == true and not Unloaded and not overlayVisible
				local char = LocalPlayer and LocalPlayer.Character
				local tool = char and char:FindFirstChildOfClass("Tool")
				if not want or not isWeaponTool(tool) then
					restoreCamera()
					return
				end
				local cam = workspace.CurrentCamera
				if cam == nil then
					return
				end
				if not applied then
					applied = true
					pcall(function()
						original.mode = LocalPlayer.CameraMode
						original.camType = cam.CameraType
					end)
					local look = cam.CFrame.LookVector
					yaw = math.atan2(-look.X, -look.Z)
					pitch = math.asin(math.clamp(look.Y, -1, 1))
				end
				pcall(function()
					if LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then
						LocalPlayer.CameraMode = Enum.CameraMode.Classic
					end
					if cam.CameraType ~= Enum.CameraType.Scriptable then
						cam.CameraType = Enum.CameraType.Scriptable
					end
					if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
						UserInputService.MouseBehavior = Enum.MouseBehavior.Default
					end
					if not UserInputService.MouseIconEnabled then
						UserInputService.MouseIconEnabled = true
					end
				end)
				local banana = PlayerGui:FindFirstChild("BananaCrosshair")
				if banana ~= nil and banana.Enabled then
					hidCrosshair = true
					pcall(function()
						banana.Enabled = false
					end)
				end
				local rawMousePos = UserInputService:GetMouseLocation()
				local inset = Vector2.new(0, 0)
				pcall(function()
					inset = game:GetService("GuiService"):GetGuiInset()
				end)
				local mousePos = Vector2.new(rawMousePos.X - inset.X, rawMousePos.Y - inset.Y)
				if not cursorGui.Enabled then
					cursorGui.Enabled = true
				end
				cursorRoot.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
				local rotatingNow = rightHeld
				pcall(function()
					if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
						rotatingNow = true
					end
				end)
				local posDx, posDy = 0, 0
				if lastMouseX ~= nil and lastMouseY ~= nil then
					posDx = mousePos.X - lastMouseX
					posDy = mousePos.Y - lastMouseY
				end
				lastMouseX, lastMouseY = mousePos.X, mousePos.Y
				if rotatingNow and yaw ~= nil and pitch ~= nil then
					local dx, dy = spinX, spinY
					if dx == 0 and dy == 0 then
						dx, dy = posDx, posDy
					end
					if dx == 0 and dy == 0 then
						local okDelta, delta = pcall(function()
							return UserInputService:GetMouseDelta()
						end)
						if okDelta and delta ~= nil then
							dx, dy = delta.X, delta.Y
						end
					end
					local sens = math.clamp(tonumber(S.mouseSensitivity) or 5, 0.5, 20) * 0.001
					yaw -= dx * sens
					pitch = math.clamp(pitch - dy * sens, math.rad(-80), math.rad(80))
				end
				spinX = 0
				spinY = 0
				if yaw == nil or pitch == nil then
					return
				end
				local ray = nil
				pcall(function()
					ray = cam:ViewportPointToRay(rawMousePos.X, rawMousePos.Y)
				end)
				local aimPoint = computeAimPoint(cam, rawMousePos, char)
				local aimDir = nil
				if aimPoint ~= nil then
					local d = aimPoint - cam.CFrame.Position
					if d.Magnitude > 0.05 then
						aimDir = d.Unit
					end
				end
				if aimDir == nil and ray ~= nil then
					aimDir = ray.Direction
				end
				if aimDir ~= nil then
					aimYaw = math.atan2(-aimDir.X, -aimDir.Z)
				end
				if aimYaw ~= nil then
					pcall(function()
						local hrp = char:FindFirstChild("HumanoidRootPart")
						if hrp then
							local pos = hrp.Position
							hrp.CFrame = CFrame.new(pos) * CFrame.Angles(0, aimYaw, 0)
						end
					end)
				end
				local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
				if head == nil then
					return
				end
				local focus = head.Position + Vector3.new(0, 1.2, 0)
				local distance = math.clamp(tonumber(S.distance) or 7, 1, 20)
				local height = math.clamp(tonumber(S.height) or 1.5, -5, 10)
				local side = math.clamp(tonumber(S.side) or 1.5, -10, 10)
				local forward = currentForward()
				local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
				local pos = focus - forward * distance + right * side + Vector3.new(0, height, 0)
				pcall(function()
					cam.CFrame = CFrame.lookAt(pos, focus + forward * 100)
				end)
				if aimDir ~= nil then
					local finalRay = nil
					pcall(function()
						finalRay = cam:ViewportPointToRay(rawMousePos.X, rawMousePos.Y)
					end)
					local finalPoint = computeAimPoint(cam, rawMousePos, char)
					local finalDir = aimDir
					if finalPoint ~= nil then
						local fd = finalPoint - cam.CFrame.Position
						if fd.Magnitude > 0.05 then
							finalDir = fd.Unit
						end
					elseif finalRay ~= nil then
						finalDir = finalRay.Direction
					end
					local headObj = char:FindFirstChild("Head")
					local headPos = headObj and headObj.Position or cam.CFrame.Position
					if headObj and headObj.LocalTransparencyModifier == 1 then
						headPos = cam.CFrame.Position
					end
					local nearParams = RaycastParams.new()
					nearParams.FilterType = Enum.RaycastFilterType.Exclude
					nearParams.FilterDescendantsInstances = { char }
					local nearOk, nearHit = pcall(function()
						return workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 6, nearParams)
					end)
					local useHeadOrigin = nearOk and nearHit ~= nil
					local proxies = ensureAimProxy(char)
					for _, proxy in ipairs(proxies) do
						local barrel = proxy.model:FindFirstChild("barrel")
						local origin = proxy.orig.Position
						if barrel ~= nil and barrel:IsA("BasePart") then
							origin = barrel.Position
						end
						if useHeadOrigin then
							origin = headPos - Vector3.new(0, 0.18, 0)
						end
						local target = finalPoint
						if target == nil then
							target = origin + finalDir * 1000
						end
						local dir = target - origin
						if dir.Magnitude > 0.05 then
							local u = dir.Unit
							pcall(function()
								proxy.fake.CFrame = CFrame.lookAt(proxy.orig.Position, proxy.orig.Position + u * 10)
							end)
						end
					end
				end
			end)
		end)
		RuntimeCleanups.thirdPersonCamera = function()
			restoreCamera()
			if cursorGui ~= nil then
				pcall(function()
					cursorGui:Destroy()
				end)
			end
			if bound then
				pcall(function()
					RunService:UnbindFromRenderStep(bindName)
				end)
			end
		end
	end
	initThirdPersonCamera()
end

-- RENDER: Crosshair module with an editor window, preview and local image support.
do
	local function initCrosshair()
		local module = ModuleByName["Crosshair"]
		if not module then
			return
		end

		local ColorPresets = {
			White = Color3.fromRGB(255, 255, 255),
			Red = Color3.fromRGB(255, 60, 60),
			Green = Color3.fromRGB(60, 255, 90),
			Cyan = Color3.fromRGB(0, 255, 255),
			Yellow = Color3.fromRGB(255, 225, 60),
			Pink = Color3.fromRGB(255, 105, 180),
			Violet = Color3.fromRGB(170, 110, 255),
		}

		local styleSetting = dropdown("style", "Style", "Cross + Dot", { "Cross", "Dot", "Cross + Dot", "Circle", "Image" })
		local lengthSetting = slider("length", "Length", 10, 2, 40, 1, " px")
		local thicknessSetting = slider("thickness", "Thickness", 2, 1, 10, 1, " px")
		local gapSetting = slider("gap", "Gap", 6, 0, 40, 1, " px")
		local dotSizeSetting = slider("dotSize", "Dot Size", 3, 1, 12, 1, " px")
		local outlineSetting = slider("outline", "Outline", 1, 0, 6, 1, " px")
		local opacitySetting = slider("opacity", "Opacity", 100, 10, 100, 5, "%")
		local rotationSetting = slider("rotation", "Rotation", 0, 0, 360, 5, "°")
		local offsetXSetting = slider("offsetX", "Offset X", 0, -200, 200, 1, " px")
		local offsetYSetting = slider("offsetY", "Offset Y", 0, -200, 200, 1, " px")
		local colorSetting = dropdown("color", "Color", "White", { "White", "Red", "Green", "Cyan", "Yellow", "Pink", "Violet", "Custom" })
		local colorHexSetting = textSetting("colorHex", "Custom Hex", "FF00FF", "FF00FF")
		local imagePathSetting = textSetting("imagePath", "Image Path", "", "crosshair.png")
		local imageSizeSetting = slider("imageSize", "Image Size", 32, 8, 200, 1, " px")

		local settingList = {
			styleSetting, lengthSetting, thicknessSetting, gapSetting, dotSizeSetting,
			outlineSetting, opacitySetting, rotationSetting, offsetXSetting, offsetYSetting,
			colorSetting, colorHexSetting, imagePathSetting, imageSizeSetting,
		}
		local settingById = {}
		local defaultValues = {}
		for _, setting in ipairs(settingList) do
			settingById[setting.id] = setting
			defaultValues[setting.id] = setting.value
		end

		local SettingsPath = "banana_cache/crosshair_settings.json"
		local function loadEditorSettings()
			if not CacheSystem.available then
				return
			end
			local raw = CacheSystem.readFile(SettingsPath)
			if type(raw) ~= "string" or raw == "" then
				return
			end
			local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
			if not ok or type(decoded) ~= "table" then
				return
			end
			for id, value in pairs(decoded) do
				local setting = settingById[id]
				if setting then
					if setting.kind == "slider" and type(value) == "number" then
						setting.value = math.clamp(value, setting.min, setting.max)
					elseif setting.kind == "dropdown" and type(value) == "string" then
						for _, option in ipairs(setting.options) do
							if option == value then
								setting.value = value
								break
							end
						end
					elseif setting.kind == "text" and type(value) == "string" then
						setting.value = value
					end
				end
			end
		end
		local function saveEditorSettings()
			if not CacheSystem.available then
				return
			end
			local data = {}
			for _, setting in ipairs(settingList) do
				data[setting.id] = setting.value
			end
			local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data)
			if ok and type(encoded) == "string" then
				CacheSystem.writeFile(SettingsPath, encoded)
			end
		end
		loadEditorSettings()

		local editorWin = createWindow({
			id = "crosshairEditor",
			title = "CROSSHAIR EDITOR",
			titleSize = 14,
			width = 320,
			kind = "panel",
			bodyHeight = 640,
			defaultCollapsed = false,
			visibleByDefault = false,
		})
		local savedEditor = savedWindow("crosshairEditor")
		if not (savedEditor and type(savedEditor.x) == "number") then
			editorWin.pos = clampWindowPos(Vector2.new(Layout.positions.settings.X, Layout.positions.settings.Y + 60), editorWin)
			editorWin.frame.Position = UDim2.fromOffset(editorWin.pos.X, editorWin.pos.Y)
		end
		make("UIListLayout", {
			Parent = editorWin.body,
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 4),
		})
		addSpacer(editorWin.body, 4, 0)

		local preview = make("Frame", {
			Name = "Preview",
			LayoutOrder = 1,
			Size = UDim2.new(1, -16, 0, 150),
			BackgroundColor3 = Palette.Ink,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Parent = editorWin.body,
		})
		addCorner(preview, 4)
		addStroke(preview, Palette.Line, 1, 0)

		local order = 2
		for _, setting in ipairs(settingList) do
			createSettingControl(editorWin.body, setting, order)
			order += 1
		end

		local lastSignature = nil
		local buttonRow = make("Frame", {
			Name = "Actions",
			LayoutOrder = order,
			Size = UDim2.new(1, -16, 0, 26),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = editorWin.body,
		})
		local resetButton = make("TextButton", {
			Name = "ResetDefaults",
			Position = UDim2.new(0, 0, 0, 0),
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Palette.Header,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "Reset to Defaults",
			Font = FontBody,
			TextSize = 12,
			TextColor3 = Palette.Text,
			Parent = buttonRow,
		})
		addCorner(resetButton, 4)
		track(resetButton.MouseButton1Click:Connect(function()
			playSfx("click")
			for _, setting in ipairs(settingList) do
				setting.value = defaultValues[setting.id]
				refreshSetting(setting)
			end
			saveEditorSettings()
			lastSignature = nil
		end))

		local crosshairGui = Instance.new("ScreenGui")
		crosshairGui.Name = "BananaCrosshair"
		crosshairGui.ResetOnSpawn = false
		crosshairGui.IgnoreGuiInset = true
		crosshairGui.DisplayOrder = 2147483646
		crosshairGui.Enabled = false
		crosshairGui.Parent = PlayerGui

		local imageCachePath = nil
		local imageCacheAsset = nil
		local function resolveImage(path)
			local trimmed = string.match(tostring(path or ""), "^%s*(.-)%s*$")
			if trimmed == "" then
				return nil
			end
			if trimmed == imageCachePath then
				return imageCacheAsset
			end
			imageCachePath = trimmed
			imageCacheAsset = nil
			local existsOk = true
			if typeof(isfile) == "function" then
				local ok, result = pcall(isfile, trimmed)
				existsOk = ok and result == true
			end
			if not existsOk then
				RuntimeCleanups.notify("Crosshair image not found: " .. trimmed)
				return nil
			end
			local assetFn = customAssetFunction()
			if not assetFn then
				RuntimeCleanups.notify("This executor does not support custom images.", "alert")
				return nil
			end
			local ok, asset = pcall(assetFn, trimmed)
			if ok and type(asset) == "string" and asset ~= "" then
				imageCacheAsset = asset
				return asset
			end
			RuntimeCleanups.notify("Could not load the crosshair image.", "alert")
			return nil
		end

		local function resolveColor()
			local preset = tostring(colorSetting.value or "White")
			if preset ~= "Custom" then
				return ColorPresets[preset] or ColorPresets.White
			end
			local hex = string.gsub(tostring(colorHexSetting.value or ""), "#", "")
			if #hex == 6 then
				local r = tonumber(string.sub(hex, 1, 2), 16)
				local g = tonumber(string.sub(hex, 3, 4), 16)
				local b = tonumber(string.sub(hex, 5, 6), 16)
				if r and g and b then
					return Color3.fromRGB(r, g, b)
				end
			end
			return ColorPresets.White
		end

		local function buildCrosshair(container)
			for _, child in ipairs(container:GetChildren()) do
				child:Destroy()
			end
			local style = tostring(styleSetting.value or "Cross + Dot")
			local color = resolveColor()
			local opacity = math.clamp(tonumber(opacitySetting.value) or 100, 10, 100)
			local transparency = 1 - opacity / 100
			local outline = math.clamp(tonumber(outlineSetting.value) or 0, 0, 6)

			local wrapper = Instance.new("Frame")
			wrapper.Name = "CrosshairRoot"
			wrapper.AnchorPoint = Vector2.new(0.5, 0.5)
			wrapper.Position = UDim2.new(0.5, tonumber(offsetXSetting.value) or 0, 0.5, tonumber(offsetYSetting.value) or 0)
			wrapper.Size = UDim2.fromOffset(80, 80)
			wrapper.BackgroundTransparency = 1
			wrapper.BorderSizePixel = 0
			wrapper.Rotation = tonumber(rotationSetting.value) or 0
			wrapper.Parent = container

			local function addRect(dx, dy, w, h, c, transp, z)
				local f = Instance.new("Frame")
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.Position = UDim2.new(0.5, dx, 0.5, dy)
				f.Size = UDim2.fromOffset(math.max(1, w), math.max(1, h))
				f.BackgroundColor3 = c
				f.BackgroundTransparency = transp
				f.BorderSizePixel = 0
				f.ZIndex = z
				f.Parent = wrapper
				return f
			end

			if style == "Image" then
				local asset = resolveImage(imagePathSetting.value)
				if asset then
					local size = math.clamp(tonumber(imageSizeSetting.value) or 32, 4, 400)
					local img = Instance.new("ImageLabel")
					img.AnchorPoint = Vector2.new(0.5, 0.5)
					img.Position = UDim2.new(0.5, 0, 0.5, 0)
					img.Size = UDim2.fromOffset(size, size)
					img.BackgroundTransparency = 1
					img.BorderSizePixel = 0
					img.Image = asset
					img.ImageColor3 = color
					img.ImageTransparency = transparency
					img.ScaleType = Enum.ScaleType.Fit
					img.Parent = wrapper
				end
				return
			end

			if style == "Circle" then
				local diameter = math.max(4, (tonumber(lengthSetting.value) or 10) * 2)
				local thick = math.max(1, tonumber(thicknessSetting.value) or 2)
				local radius = math.floor(diameter / 2)
				if outline > 0 then
					local outer = Instance.new("Frame")
					outer.AnchorPoint = Vector2.new(0.5, 0.5)
					outer.Position = UDim2.new(0.5, 0, 0.5, 0)
					outer.Size = UDim2.fromOffset(diameter, diameter)
					outer.BackgroundTransparency = 1
					outer.BorderSizePixel = 0
					outer.ZIndex = 1
					addCorner(outer, radius)
					addStroke(outer, Color3.fromRGB(0, 0, 0), thick + outline * 2, transparency)
					outer.Parent = wrapper
				end
				local inner = Instance.new("Frame")
				inner.AnchorPoint = Vector2.new(0.5, 0.5)
				inner.Position = UDim2.new(0.5, 0, 0.5, 0)
				inner.Size = UDim2.fromOffset(diameter, diameter)
				inner.BackgroundTransparency = 1
				inner.BorderSizePixel = 0
				inner.ZIndex = 2
				addCorner(inner, radius)
				addStroke(inner, color, thick, transparency)
				inner.Parent = wrapper
				return
			end

			if style == "Dot" or style == "Cross + Dot" then
				local dot = math.clamp(tonumber(dotSizeSetting.value) or 3, 1, 12)
				if outline > 0 then
					addRect(0, 0, dot + outline * 2, dot + outline * 2, Color3.fromRGB(0, 0, 0), transparency, 1)
				end
				addRect(0, 0, dot, dot, color, transparency, 2)
			end

			if style == "Cross" or style == "Cross + Dot" then
				local len = math.clamp(tonumber(lengthSetting.value) or 10, 2, 40)
				local thick = math.clamp(tonumber(thicknessSetting.value) or 2, 1, 10)
				local gapSize = math.clamp(tonumber(gapSetting.value) or 6, 0, 40)
				local off = gapSize + len * 0.5
				if outline > 0 then
					local olen = len + outline * 2
					local othick = thick + outline * 2
					local black = Color3.fromRGB(0, 0, 0)
					addRect(-off, 0, olen, othick, black, transparency, 1)
					addRect(off, 0, olen, othick, black, transparency, 1)
					addRect(0, -off, othick, olen, black, transparency, 1)
					addRect(0, off, othick, olen, black, transparency, 1)
				end
				addRect(-off, 0, len, thick, color, transparency, 2)
				addRect(off, 0, len, thick, color, transparency, 2)
				addRect(0, -off, thick, len, color, transparency, 2)
				addRect(0, off, thick, len, color, transparency, 2)
			end
		end

		local function settingsSignature()
			local parts = {}
			for _, setting in ipairs(settingList) do
				parts[#parts + 1] = tostring(setting.value)
			end
			return table.concat(parts, "|")
		end

		local function toggleEditor()
			if isPanelOpen(editorWin) then
				hidePanel(editorWin, true)
			else
				openPanel(editorWin, true)
			end
			refreshPanelToggles()
		end
		local editorSetting = module.settingById and module.settingById.crosshairEditor
		if editorSetting then
			editorSetting.onClick = toggleEditor
		end

		local lastVisible = nil
		local lastEditorVisible = nil
		local conn = RunService.Heartbeat:Connect(function()
			local signature = settingsSignature()
			if signature ~= lastSignature then
				lastSignature = signature
				buildCrosshair(crosshairGui)
				if editorWin.frame.Visible then
					buildCrosshair(preview)
				end
				saveEditorSettings()
			end
			local visible = module.active == true and not overlayVisible and not Unloaded
			if visible ~= lastVisible then
				lastVisible = visible
				crosshairGui.Enabled = visible
			end
			local editorVisible = editorWin.frame.Visible and not Unloaded
			if editorVisible ~= lastEditorVisible then
				lastEditorVisible = editorVisible
				if editorVisible then
					buildCrosshair(preview)
				end
			end
		end)
		track(conn)
		RuntimeCleanups.crosshair = function()
			pcall(function()
				crosshairGui:Destroy()
			end)
			pcall(function()
				editorWin.frame:Destroy()
			end)
		end
	end
	initCrosshair()
end

-- RENDER: Block Illnesses extra cleanup for local hallucination figures.
do
	local function initIllnessExtras()
		local module = ModuleByName["Block Illnesses"]
		local SoundService = game:GetService("SoundService")
		local Lighting = game:GetService("Lighting")
		local active = false
		local conns = {}
		local ghostNames = { ghost = true, halluc = true, illusion = true, shade = true, statue = true }
		local schizoSoundIds = {
			"1228230799", "9125674407", "9069161602", "114485615098578", "9119806923",
			"9042348996", "1845391099", "3355609532", "6891548543", "80345507609839",
			"6543930617", "108785574832835", "109263303377273", "9067086414", "115850774400580",
		}
		local mutedSounds = setmetatable({}, { __mode = "k" })

		local function isSchizoSound(inst)
			if not inst or inst.ClassName ~= "Sound" then
				return false
			end
			local okId, id = pcall(function()
				return tostring(inst.SoundId or "")
			end)
			if not okId then
				return false
			end
			for _, known in ipairs(schizoSoundIds) do
				if string.find(id, known, 1, true) then
					return true
				end
			end
			local node = inst.Parent
			local depth = 0
			while node ~= nil and depth < 8 do
				local okClass, className = pcall(function()
					return node.ClassName
				end)
				local okName, nodeName = pcall(function()
					return string.lower(tostring(node.Name or ""))
				end)
				if okClass and okName and className == "ScreenGui" and nodeName == "ill" then
					return true
				end
				node = node.Parent
				depth += 1
			end
			return false
		end
		local function muteSound(inst)
			if not active or not isSchizoSound(inst) then
				return
			end
			if mutedSounds[inst] == nil then
				local okVol, volume = pcall(function()
					return inst.Volume
				end)
				mutedSounds[inst] = okVol and volume or 0
			end
			pcall(function()
				inst.Volume = 0
				inst:Stop()
			end)
		end

		local function isPlayerCharacter(model)
			local okPlayers, players = pcall(function()
				return Players:GetPlayers()
			end)
			if okPlayers and type(players) == "table" then
				for _, pl in ipairs(players) do
					local char = pl.Character
					if char and (model == char or model:IsDescendantOf(char)) then
						return true
					end
				end
			end
			return false
		end
		local function isHallucinationModel(inst)
			if not inst or inst.Parent ~= workspace then
				return false
			end
			if inst.ClassName ~= "Model" then
				return false
			end
			if isPlayerCharacter(inst) then
				return false
			end
			local okHum, hasHum = pcall(function()
				return inst:FindFirstChildOfClass("Humanoid") ~= nil
			end)
			if not okHum or hasHum then
				return false
			end
			local name = string.lower(tostring(inst.Name or ""))
			for kw in pairs(ghostNames) do
				if string.find(name, kw, 1, true) then
					return true
				end
			end
			return false
		end
		local function removeFigure(inst)
			if not active or not isHallucinationModel(inst) then
				return
			end
			pcall(function()
				inst:Destroy()
			end)
		end
		local function scanContainer(container)
			if not container then
				return
			end
			local ok, descendants = pcall(function()
				return container:GetDescendants()
			end)
			if not ok or type(descendants) ~= "table" then
				return
			end
			for _, inst in ipairs(descendants) do
				if inst.ClassName == "Sound" then
					muteSound(inst)
				end
			end
		end
		local function scanWorkspace()
			local ok, children = pcall(function()
				return workspace:GetChildren()
			end)
			if not ok or type(children) ~= "table" then
				return
			end
			for _, inst in ipairs(children) do
				if inst.ClassName == "Model" then
					removeFigure(inst)
				end
			end
			scanContainer(workspace)
			scanContainer(SoundService)
		end
		local function start()
			if active then
				return
			end
			active = true
			conns = {}
			table.insert(conns, workspace.ChildAdded:Connect(function(inst)
				if not active then
					return
				end
				if inst.ClassName == "Model" then
					removeFigure(inst)
				end
			end))
			table.insert(conns, workspace.DescendantAdded:Connect(function(inst)
				if active and inst.ClassName == "Sound" then
					muteSound(inst)
				end
			end))
			table.insert(conns, SoundService.DescendantAdded:Connect(function(inst)
				if active and inst.ClassName == "Sound" then
					muteSound(inst)
				end
			end))
			scanWorkspace()
		end
		local function stop()
			if not active then
				return
			end
			active = false
			for _, conn in ipairs(conns) do
				pcall(function()
					conn:Disconnect()
				end)
			end
			conns = {}
			for sound, volume in pairs(mutedSounds) do
				pcall(function()
					if sound.Parent ~= nil then
						sound.Volume = volume
					end
				end)
			end
			mutedSounds = setmetatable({}, { __mode = "k" })
		end
		local function neutralizeIllnessLighting()
			local cl = Lighting:FindFirstChild("cl")
			if cl then
				pcall(function()
					if cl.Saturation ~= 0 then cl.Saturation = 0 end
					if cl.Contrast ~= 0 then cl.Contrast = 0 end
					if cl.Brightness ~= 0 then cl.Brightness = 0 end
					cl.TintColor = Color3.fromRGB(255, 255, 255)
				end)
			end
			local bl = Lighting:FindFirstChild("bl")
			if bl then
				pcall(function()
					if bl.Intensity ~= 0 then bl.Intensity = 0 end
					if bl.Size ~= 0 then bl.Size = 0 end
				end)
			end
			local mental = Lighting:FindFirstChild("mental")
			if mental then
				pcall(function()
					if mental.Size ~= 0 then mental.Size = 0 end
				end)
			end
		end
		local lastRescan = 0
		local conn = RunService.Heartbeat:Connect(function()
			local want = RuntimeCleanups.moduleActive(module)
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
			if active then
				neutralizeIllnessLighting()
				local lp = LocalPlayer
				local pg = lp and (lp:FindFirstChild("PlayerGui") or lp.PlayerGui)
				if pg then
					for _, child in ipairs(pg:GetChildren()) do
						if child.Name == "ill" and child:IsA("ScreenGui") and child.Enabled then
							pcall(function()
								child.Enabled = false
							end)
						end
					end
				end
				local now = os.clock()
				if now - lastRescan >= 0.2 then
					lastRescan = now
					scanContainer(pg)
				end
			end
		end)
		track(conn)
		RuntimeCleanups.illnessExtras = stop
	end
	initIllnessExtras()
end

applySavedModules()
refreshPanelToggles()
if refreshActiveModulesHud then
	refreshActiveModulesHud(true)
end
if currentMusicEngine() then
	applyMusicVolume()
end
for _, module in ipairs(OrderedModules) do
	refreshRow(module)
	if module.settingsOpen then
		setModuleSettingsOpen(module, true, false, true)
	end
end
for _, win in ipairs(listWindows) do
	refreshList(win)
end
-- Refresh once more after saved panels changed content heights.
task.defer(function()
	if not Unloaded then
		for _, win in ipairs(listWindows) do
			refreshList(win)
		end
	end
end)

local function showSettingsWindow()
	openPanel(settingsWin, true)
end

toggleSettingsWindow = function()
	if isPanelOpen(settingsWin) then
		hidePanel(settingsWin, true)
	else
		showSettingsWindow()
	end
end

resetLayout = function()
	local fresh = computeLayout(BaseViewport)
	Layout = fresh
	if resetActiveModulesHud then
		resetActiveModulesHud()
	end
	for _, win in ipairs(WindowList) do
		cancelWindowMotion(win)
		local pos = fresh.positions[win.id]
		if pos then
			win.pos = clampWindowPos(pos, win)
		end
		if win.kind == "list" then
			win.width = fresh.listWidth
			win.frame.Size = UDim2.new(0, win.width, 0, 0)
			win.heightLimit = fresh.defaultLimit
			win.heightCustomized = false
			setCollapsed(win, win.defaultCollapsed, false, true)
			refreshList(win)
			if pos then
				local target = UDim2.fromOffset(win.pos.X, win.pos.Y)
				local tween = tweenProps(win.frame, "windowMove", ResetTweenInfo, { Position = target })
				win.resetTween = tween
				if not tween then
					win.frame.Position = target
				end
			end
		else
			win.hideToken += 1
			win.hiding = false
			win.frame.Visible = false
			win.frame.Position = UDim2.fromOffset(win.pos.X, win.pos.Y)
			setCollapsed(win, false, false, true)
		end
	end
	if listWindows.banana then
		bringToFront(listWindows.banana)
	end
	refreshPanelToggles()
	saveState()
	showToast("Layout reset.")
end

resetModules = function()
	for _, module in ipairs(OrderedModules) do
		module.active = false
		refreshRow(module)
		if module.settingsOpen then
			setModuleSettingsOpen(module, false, false, true)
		end
	end
	refreshActiveModulesHud(true)
	saveState()
	showToast("Modules reset.")
end

-- Global pointer handling for dragging, resizing, sliders, and dragging-versus-clicking.
local function updateWindowDrag(input)
	if not activeWindowDrag or input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local win = activeWindowDrag.win
	local mouse = Vector2.new(input.Position.X, input.Position.Y)
	local rawDelta = mouse - activeWindowDrag.startMouse
	local delta = Vector2.new(rawDelta.X / Scale, rawDelta.Y / Scale)
	if not activeWindowDrag.moved then
		if math.abs(delta.X) < DragThreshold and math.abs(delta.Y) < DragThreshold then
			return
		end
		activeWindowDrag.moved = true
	end
	activeWindowDrag.pendingPos = clampWindowPos(activeWindowDrag.startPos + delta, win)
end

local function finishWindowDrag()
	if not activeWindowDrag then
		return
	end
	local drag = activeWindowDrag
	activeWindowDrag = nil
	if drag.moved then
		drag.win.pos = drag.pendingPos
		drag.win.frame.Position = UDim2.fromOffset(drag.win.pos.X, drag.win.pos.Y)
		saveState()
	else
		playSfx(drag.win.collapsed and "listOpen" or "listClose")
		setCollapsed(drag.win, not drag.win.collapsed, true, false)
	end
end

local function updateResizeDrag(input)
	if not activeResizeDrag or input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local drag = activeResizeDrag
	local win = drag.win
	local deltaY = (input.Position.Y - drag.startMouseY) / Scale
	local upper = maxHeightLimit(win)
	local newLimit = math.clamp(drag.startLimit + deltaY, MinListLimit, upper)
	win.heightLimit = newLimit
	win.heightCustomized = true
	if not win.collapsed and not win.animatingCollapse then
		local target = math.min(win.contentHeight, win.heightLimit)
		win.visibleHeight = target
		win.scroller.Size = UDim2.new(1, 0, 0, target)
	end
end

local function updateSliderDrag(input)
	if not activeSliderDrag or input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local drag = activeSliderDrag
	local setting = drag.setting
	local delta = input.Position.X - drag.startMouseX
	local alpha = math.clamp(drag.startAlpha + delta / drag.width, 0, 1)
	local raw = setting.min + alpha * (setting.max - setting.min)
	local snapped = setting.min + math.floor((raw - setting.min) / setting.step + 0.5) * setting.step
	setting.value = math.clamp(snapped, setting.min, setting.max)
	refreshSetting(setting)
	if setting == UiScaleSettings.scale then
		updateViewport(false)
	elseif setting == MusicSettings.master or setting == MusicPlayerMaster then
		local other = setting == MusicSettings.master and MusicPlayerMaster or MusicSettings.master
		other.value = setting.value
		refreshSetting(other)
		applyMusicVolume()
	elseif setting == MusicSettings.volume or setting == MusicPlayerVolume then
		local other = setting == MusicSettings.volume and MusicPlayerVolume or MusicSettings.volume
		other.value = setting.value
		refreshSetting(other)
	elseif setting == MusicSettings.background or setting == MusicBackgroundVolume then
		local other = setting == MusicSettings.background and MusicBackgroundVolume or MusicSettings.background
		other.value = setting.value
		refreshSetting(other)
	end
end

track(UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	if activeWindowDrag then
		updateWindowDrag(input)
	elseif activeResizeDrag then
		updateResizeDrag(input)
	elseif activeMusicSeek then
		updateMusicSeek(input)
	elseif activeSliderDrag then
		updateSliderDrag(input)
	end
end))

track(UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if activeMusicSeek then
		activeMusicSeek = nil
	end
	if activeWindowDrag then
		finishWindowDrag()
	elseif activeResizeDrag then
		local win = activeResizeDrag.win
		activeResizeDrag = nil
		refreshResizeHandle(win)
		saveState()
	elseif activeSliderDrag then
		local sliderSetting = activeSliderDrag.setting
		activeSliderDrag = nil
		if sliderSetting == SfxSettings.volume
			or sliderSetting == MusicSettings.master
			or sliderSetting == MusicPlayerMaster
			or sliderSetting == MusicSettings.volume
			or sliderSetting == MusicPlayerVolume
			or sliderSetting == MusicSettings.background
			or sliderSetting == MusicBackgroundVolume
		then
			playSfx("toggle")
		end
		if sliderSetting == MusicSettings.master or sliderSetting == MusicPlayerMaster then
			local engine = musicEngine or currentMusicEngine()
			if engine then
				pcall(function()
					engine.Transport.CommitVolume()
				end)
			end
		end
		saveState()
	end
end))

local function isOverlayKey(input)
	local key = input.KeyCode
	return key == Enum.KeyCode.Period or key == Enum.KeyCode.KeypadPeriod
end

track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if Unloaded then
		return
	end

	if listeningSetting then
		if input.UserInputType == Enum.UserInputType.Keyboard then
			local setting = listeningSetting
			if input.KeyCode == Enum.KeyCode.Escape then
				listeningSetting = nil
				refreshSetting(setting)
			else
				listeningSetting = nil
				setting.value = input.KeyCode.Name
				refreshSetting(setting)
				saveState()
			end
		end
		return
	end

	if typeof(UserInputService.GetFocusedTextBox) == "function" then
		local focusOk, focusedBox = pcall(UserInputService.GetFocusedTextBox, UserInputService)
		if focusOk and focusedBox ~= nil then
			return
		end
	end

	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local keyName = input.KeyCode.Name
		for _, module in ipairs(OrderedModules) do
			local keySetting = module.settingById and module.settingById.keybind
			if keySetting and type(keySetting.value) == "string" and keySetting.value ~= "" and keySetting.value ~= "None" and keySetting.value == keyName then
				module.active = not module.active
				refreshRow(module)
				playSfx(module.active and "toggleOn" or "toggleOff")
				refreshActiveModulesHud(true)
				saveState()
				return
			end
		end
	end
	if input.UserInputType == Enum.UserInputType.Keyboard and isOverlayKey(input) then
		setOverlayVisible(not overlayVisible)
	end
end))

setOverlayVisible = function(visible)
	if overlayVisible == visible then
		return
	end
	overlayVisible = visible
	playSfx(visible and "overlayOpen" or "overlayClose")

	if visible then
		root.Visible = true
		previousMouseBehavior = UserInputService.MouseBehavior
		previousMouseIconEnabled = UserInputService.MouseIconEnabled
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		bindOverlayCursor()
	else
		unbindOverlayCursor()
		if activeWindowDrag and activeWindowDrag.moved and activeWindowDrag.pendingPos then
			activeWindowDrag.win.pos = activeWindowDrag.pendingPos
			activeWindowDrag.win.frame.Position = UDim2.fromOffset(
				activeWindowDrag.pendingPos.X,
				activeWindowDrag.pendingPos.Y
			)
		end
		if activeResizeDrag then
			refreshResizeHandle(activeResizeDrag.win)
		end
		activeWindowDrag = nil
		activeResizeDrag = nil
		activeSliderDrag = nil
		if cancelActiveModulesHudDrag then
			cancelActiveModulesHudDrag()
		end
		if listeningSetting then
			local setting = listeningSetting
			listeningSetting = nil
			refreshSetting(setting)
		end
		saveState()
		closeTeamPopup()
		hideToastInstant()
		root.Visible = false
		pcall(function()
			UserInputService.MouseBehavior = previousMouseBehavior
		end)
		pcall(function()
			UserInputService.MouseIconEnabled = previousMouseIconEnabled
		end)
	end
end

-- Viewport and UI scale changes update window widths, limits, and clamping.
updateViewport = function(persist)
	currentViewport = getViewport()
	Scale = computeScale(currentViewport)
	BaseViewport = Vector2.new(currentViewport.X / Scale, currentViewport.Y / Scale)
	root.Size = UDim2.fromScale(1 / Scale, 1 / Scale)
	uiScale.Scale = Scale
	Layout = computeLayout(BaseViewport)
	for _, win in ipairs(WindowList) do
		if win.kind == "list" then
			win.width = Layout.listWidth
			win.frame.Size = UDim2.new(0, win.width, 0, 0)
			if win.heightCustomized then
				win.heightLimit = math.clamp(win.heightLimit, MinListLimit, maxHeightLimit(win))
			else
				win.heightLimit = Layout.defaultLimit
			end
		end
		win.pos = clampWindowPos(win.pos, win)
		cancelWindowMotion(win)
		win.frame.Position = UDim2.fromOffset(win.pos.X, win.pos.Y)
	end
	for _, win in ipairs(listWindows) do
		refreshList(win)
	end
	if updateActiveModulesHudLayout then
		updateActiveModulesHudLayout()
	end
	if persist ~= false then
		saveState()
	end
end

if workspace.CurrentCamera then
	track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateViewport))
end

-- Per-frame housekeeping: smooth drag application and cursor ownership while open.
track(RunService.RenderStepped:Connect(function()
	if Unloaded or not overlayVisible then
		return
	end
	if activeWindowDrag and activeWindowDrag.moved then
		local win = activeWindowDrag.win
		win.frame.Position = UDim2.fromOffset(activeWindowDrag.pendingPos.X, activeWindowDrag.pendingPos.Y)
	end
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	if not UserInputService.MouseIconEnabled then
		UserInputService.MouseIconEnabled = true
	end
end))

-- Start with the overlay visible so the skeleton can be previewed immediately.
overlayVisible = true
previousMouseBehavior = UserInputService.MouseBehavior
previousMouseIconEnabled = UserInputService.MouseIconEnabled
root.Visible = true
UserInputService.MouseBehavior = Enum.MouseBehavior.Default
UserInputService.MouseIconEnabled = true
bindOverlayCursor()

track(RunService.RenderStepped:Connect(function(dt)
	musicTick(dt)
	if moduleTick then
		moduleTick(dt)
	end
end))

bringToFront(listWindows.banana)
print("[Banana] UI skeleton V3 loaded. Press . to toggle the overlay.")
