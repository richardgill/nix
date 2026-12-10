local rexPrefix = {}
local eventTags = require("keyboard-event-tags")
local eventTypes = hs.eventtap.event.types
local properties = hs.eventtap.event.properties
local consumed = {}

local function f12(isDown)
	return hs.eventtap.event
		.newKeyEvent({}, "f12", isDown)
		:setFlags({})
		:setProperty(properties.eventSourceUserData, eventTags.rexPrefix)
end

local function rexFocused()
	local app = hs.application.frontmostApplication()
	return app ~= nil and app:bundleID() == "com.superlogical.rex"
end

local function remap(event)
	local tag = event:getProperty(properties.eventSourceUserData)
	if tag == eventTags.hyper or tag == eventTags.rexPrefix then
		return false
	end

	local code = event:getKeyCode()
	local isDown = event:getType() == eventTypes.keyDown
	local isRepeat = event:getProperty(properties.keyboardEventAutorepeat) ~= 0
	-- Swallow the repeats and release of a press already sent as F12; a fresh key-down means the release was missed.
	if consumed[code] then
		if isDown and isRepeat then
			return true
		end
		consumed[code] = nil
		if not isDown then
			return true
		end
	end
	if not isDown or isRepeat or event:getCharacters() ~= "§" then
		return false
	end

	local flags = event:getFlags()
	if flags.cmd or flags.ctrl or not rexFocused() then
		return false
	end

	-- Send a single tap so holding the prefix does not restart the key sequence.
	consumed[code] = true
	return true, { f12(true), f12(false) }
end

function rexPrefix.start()
	-- Related international-key support issue: https://discord.com/channels/1546797889009881158/1566024263410909214
	rexPrefix.eventTap = hs.eventtap.new({ eventTypes.keyDown, eventTypes.keyUp }, remap):start()
end

function rexPrefix.stop()
	rexPrefix.eventTap:stop()
	consumed = {}
end

return rexPrefix
