hs.window.animationDuration = 0 -- Disable animations globally

local hyperMode = require("hyper-mode")
local homeEnd = require("home-end")
local rexPrefix = require("rex-prefix")
local delayedAppVisibility = require("delayed-app-visibility")

homeEnd.start()
rexPrefix.start()
-- Event taps are inserted at the head: Hyper must route before Home/End.
hyperMode.start()
hs.shutdownCallback = function()
	hyperMode.stop()
	rexPrefix.stop()
	homeEnd.stop()
end

local audio = hs.audiodevice
local fiioConnected = false

local function preferFiio(event)
	if event and event ~= "dev#" then
		return
	end

	local fiio = audio.findOutputByName("FiiO K11 R2R")
	if fiio and not fiioConnected then
		fiio:setDefaultOutputDevice()
	end
	fiioConnected = fiio ~= nil
end

audio.watcher.setCallback(preferFiio)
audio.watcher.start()
preferFiio()

delayedAppVisibility.register("slack", {
	appName = "Slack",
	bundleID = "com.tinyspeck.slackmacgap",
	gateSeconds = 8,
	graceSeconds = 180,
})

hs.hotkey.bind({ "alt", "cmd" }, "up", function()
	local window = hs.window.focusedWindow()
	if window then
		window:maximize()
	end
end)

-- Application bindings

hyperMode.bind("a", function()
	hs.application.launchOrFocus("Activity Monitor")
end)

hyperMode.bind("b", function()
	hs.application.launchOrFocus("Finder")
end)

hyperMode.bind("c", function()
	hs.urlevent.openURL("https://chatgpt.com/new")
end)

hyperMode.bind("d", function()
	hs.application.launchOrFocus("Discord")
end)

hyperMode.bind("f", function()
	-- Opening firefox whilst holding hyper is holding shift, which launches firefox in safe mode.
	local app = hs.application.get("org.mozilla.firefox")
	if app then
		app:activate()
	else
		hs.task
			.new("/usr/bin/open", nil, function(exitCode, stdOut, stdErr)
				return true
			end, { "-a", "Firefox" })
			:setEnvironment({ MOZ_DISABLE_SAFE_MODE_KEY = "1" })
			:start()
	end
end)

hyperMode.bind("i", function()
	local app = hs.application.get("com.google.Chrome")
	if app then
		app:activate()
	else
		hs.task
			.new(
				"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
				nil,
				function()
					return true
				end,
				{
					"--remote-debugging-port=9222",
					"--remote-debugging-address=127.0.0.1",
					"--user-data-dir=" .. os.getenv("HOME") .. "/.config/google-chrome-remote-debug",
				}
			)
			:start()
	end
end)

local function focusSpotify()
	local app = hs.application.get("Spotify")
	if not app then
		return false
	end

	app:activate()
	return true
end

local function focusCmusWindow()
	for _, win in ipairs(hs.window.allWindows()) do
		local title = string.lower(win:title() or "")
		if string.find(title, "cmus", 1, true) then
			win:focus()
			return true
		end
	end

	return false
end

local function launchCmus()
	hs.task
		.new("/Applications/Ghostty.app/Contents/MacOS/ghostty", nil, function()
			return true
		end, { "--title=cmus", "-e", "/bin/zsh", "-lc", "exec cmus" })
		:start()
end

hyperMode.bind("g", function()
	hs.application.launchOrFocusByBundleID("com.superlogical.rex")
end)

hyperMode.bind("m", function()
	if focusSpotify() then
		return
	end

	if focusCmusWindow() then
		return
	end

	launchCmus()
end)

hyperMode.bind("n", function()
	local configDir = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
	if hs.fs.attributes(configDir .. "/notify/ntfy.json") then
		hs.urlevent.openURL("https://ntfy.sh/app")
	end
end)

hyperMode.bind("h", function()
	hs.application.launchOrFocus("1Password")
end)

hyperMode.bind("t", function()
	hs.application.launchOrFocus("Todoist")
end)

hyperMode.bind("s", function()
	delayedAppVisibility.open("slack")
end)

hyperMode.bind("w", function()
	hs.application.launchOrFocus("Beeper Desktop")
end)

hyperMode.bind("z", function()
	local meetApp = os.getenv("HOME") .. "/Applications/Chrome Apps.localized/Google Meet.app"
	if not hs.application.launchOrFocus(meetApp) then
		hs.application.launchOrFocus("zoom.us.app")
	end
end)

local menu = hs.menubar.new()

function startFocus()
	hs.task.new("/Users/rich/Scripts/cold-turkey-focus-start", nil):start()
	menu:setTitle("🔒")
end

function stopFocus()
	hs.task.new("/Users/rich/Scripts/cold-turkey-focus-stop", nil):start()
	menu:setTitle("🔓")
end

function stopLinkedIn()
	hs.task.new("/Users/rich/Scripts/cold-turkey-linked-in-stop", nil):start()
end

menu:setMenu({
	{ title = "Start Focus", fn = startFocus },
	{ title = "Stop Focus", fn = stopFocus },
	{
		title = "Stop LinkedIn",
		fn = stopLinkedIn,
	},
})

menu:setTitle("🔓")

local function shouldMaximizeWindow(win)
	return win and win:isStandard() and win:isMaximizable() and win:subrole() ~= "AXSystemDialog"
end

local function maximizeWindow(win)
	if shouldMaximizeWindow(win) then
		win:maximize(0) -- 0ms duration
	end
end

local function maximizeAllWindows()
	local allWindows = hs.window.allWindows()
	for _, win in ipairs(allWindows) do
		maximizeWindow(win)
	end
end

-- Maximize new windows as they are created
hs.window.filter.default:subscribe(hs.window.filter.windowCreated, function(win)
	hs.timer.doAfter(0.1, function()
		maximizeWindow(win)
	end)
end)

-- Watch for screen changes (e.g., connecting an external monitor)
-- This maybe cannot be local because the watcher gets garbage collected
screenWatcher = hs.screen.watcher.new(function()
	hs.timer.doAfter(2, maximizeAllWindows) -- Add slight delay to handle screen updates
end)
screenWatcher:start()

-- This cannot be local because the watcher gets garbage collected
watcher = hs.caffeinate.watcher.new(function(event)
	print(
		event,
		hs.caffeinate.watcher.screensaverDidStop,
		hs.caffeinate.watcher.systemDidWake,
		hs.caffeinate.watcher.screensDidUnlock
	)
	if
		event == hs.caffeinate.watcher.screensaverDidStop
		or event == hs.caffeinate.watcher.systemDidWake
		or event == hs.caffeinate.watcher.screensDidUnlock
	then
		hs.execute("/Users/rich/Scripts/cold-turkey-on", true)
	end
end)

watcher:start()
