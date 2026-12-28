-- MAME autoboot script: saves the screen bitmap (before rotation) of every frame.
--
--   FRAMES=n OUT=prefix [SCRIPT=file] mame <set> -video none -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
--
-- OUT.raw holds each picture that differs from the one before (272 x 224, 32 bit),
-- OUT.idx one line per frame with the number of its picture. The input script is the
-- one that tb reads: "frame name value", value as the program reads it from the port.
-- OUT.log has every register write like the log of "tb ... log=1 align=1".
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sw0 = {":SW0", ":IN0"}, sw1 = {":SW1"}, dsw = {":DSW2", ":DSW1"}, vol = {":IN1", ":VOLIN1"}}
-- sticks that make a voltage: port bits for the value that the program reads
local volts = {[0x0f] = 1, [0x9f] = 2, [0x60] = 0}
if ports[":VOLIN1"] then volts = {[0x0f] = 1, [0x3f] = 2, [0x6f] = 4, [0x9f] = 8, [0xff] = 0} end

local function set(name, value)
	local port
	for _, t in ipairs(tags[name]) do port = port or ports[t] end
	for _, f in pairs(port.fields) do
		if f.is_analog then f:set_value(value)
		else
			local v = value
			if name == "vol" then v = volts[value] end
			f:set_value((v & f.mask) ~= (f.defvalue & f.mask) and 1 or 0)
		end
	end
end

local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then
			script[tonumber(fr)] = script[tonumber(fr)] or {}
			table.insert(script[tonumber(fr)], {n, tonumber(v)})
		end
	end
end

local log = io.open(out .. ".log", "w")
local function tap(space, lo, hi, mul)
	return manager.machine.devices[":maincpu"].spaces[space]:install_write_tap(lo, hi, "log", function(o, d, m)
		log:write(string.format("%d %04x %02x\n", manager.machine.time:as_ticks(2048000), o * mul, d))
	end)
end
local game = manager.machine.system.name
if game:match("^warpwarp") then TAPS = {tap("program", 0xc000, 0xc03f, 1)}
elseif ports[":VOLIN1"] then TAPS = {tap("program", 0x6000, 0x603f, 1)}
else TAPS = {tap("program", 0x6000, 0x7fff, 1), tap("io", 0x60, 0x7f, 0x101)} end

local raw, idx = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); log:close(); manager.machine:exit() end
end)
