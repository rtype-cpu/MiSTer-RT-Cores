-- MAME autoboot script: saves every picture, the memory and the outputs of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] mame <set> -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw pictures (32 bit, before rotation), OUT.ram 1800-1fff and 4000-5fff per picture,
-- OUT.log "time in processor clocks, io, port, value"
-- script lines: "frame port value", port is in0, in1, in2 or dsw, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local function set(name, value)
	if name == "dsw" and not ports[":DSW"] then
		for _, b in ipairs({0x20, 0x40, 0x80}) do ports[":IN0"]:field(b).user_value = value & b end -- all three have the same name
		return
	end
	local port = ports[":" .. name:upper()]
	if not port then return end -- joy and pot are for tb only
	for _, f in pairs(port.fields) do
		if f.is_analog then f:set_value(value)
		elseif f.type_class == "dipswitch" then if name == "dsw" then f.user_value = value & f.mask end
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW") then set("dsw", tonumber(os.getenv("DSW"))) end
if os.getenv("PADDLE") then set("in1", tonumber(os.getenv("PADDLE"))); set("in2", tonumber(os.getenv("PADDLE"))) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main = manager.machine.devices[":maincpu"].spaces
TAP = main.io:install_write_tap(0x00, 0xff, "io", function(o, d, m)
	log:write(string.format("%d io %02x %02x\n", manager.machine.time:as_ticks(2433000), o & 0xff, d)) end)
-- OUT.vw every write to the picture memory and every output: time (8 bytes), address (2), value, 0 = memory or 1 = output
local vw = io.open(out .. ".vw", "wb")
TAPV = main.program:install_write_tap(0x4000, 0x5fff, "vw", function(o, d, m) vw:write(string.pack("<i8I2BB", manager.machine.time:as_ticks(2433000), o, d, 0)) end)
TAPO = main.io:install_write_tap(0x00, 0xff, "vo", function(o, d, m) vw:write(string.pack("<i8I2BB", manager.machine.time:as_ticks(2433000), o & 0xff, d, 1)) end)
local raw, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".ram", "wb")
local fr = 0
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	raw:write((screen:pixels())); vw:write(string.pack("<i8I2BB", manager.machine.time:as_ticks(2433000), fr & 0xffff, 0, 2))
	log:write(string.format("%d frame %d\n", manager.machine.time:as_ticks(2433000), fr))
	local m = main.program
	ram:write(m:read_range(0x1800, 0x1fff, 8), m:read_range(0x4000, 0x5fff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); ram:close(); log:close(); vw:close(); manager.machine:exit() end
end)
