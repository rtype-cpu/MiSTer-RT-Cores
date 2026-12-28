-- MAME autoboot script: saves the picture of every frame and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] mame ladyfrog -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 8 MHz ticks, kind, address, value" of the watched writes
-- OUT.ram: per frame c000-c87f, dc00-dcff, e000-ffff
-- NOPIC=1: only the log and the sound
-- script lines: "frame port value", port is p1, sys, dsw1 or dsw2, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", p1 = ":INPUTS", dsw1 = ":DSW1", dsw2 = ":DSW2"}
-- by bit: the list of fields is keyed by name and several switches are called "Unknown"
local function set(name, value)
	local port = ports[tags[name]]
	for b = 0, 7 do
		local f = port:field(1 << b)
		if f then
			if f.type_class == "dipswitch" then f.user_value = value & f.mask
			else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
		end
	end
end
for _, d in ipairs{"DSW1", "DSW2"} do if os.getenv(d) then set(d:lower(), tonumber(os.getenv(d))) end end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main = manager.machine.devices[":maincpu"].spaces.program
local snd = manager.machine.devices[":audiocpu"].spaces.program
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m)
		log:write(string.format("%d %s %04x %02x\n", manager.machine.time:as_ticks(8000000), kind, o & 0xffff, d)) end)
end
-- The tile memory is 2K, seen again at c800 (Touche Me draws the first row of its maze at c048). MAME keeps
-- c000-c07f apart and shows an old row in its place: the writes are copied here. NOMIRROR=1: MAME as it is.
local MIRROR = main:install_write_tap(0xc000, 0xc07f, "low", function(o, d, m)
	if not os.getenv("NOMIRROR") and not busy then busy = true; main:write_u8(o + 0x800, d); busy = false end end)
-- and the other way round, for what the program reads back at c000-c07f. ONEWAY=1: not this
local MIRROR2 = main:install_write_tap(0xc800, 0xc87f, "low2", function(o, d, m)
	if not os.getenv("NOMIRROR") and not os.getenv("ONEWAY") and not busy then busy = true; main:write_u8(o - 0x800, d); busy = false end end)
TAPS = {tap(main, 0xd000, 0xd403, "reg"), tap(main, 0xdf00, 0xdfff, "reg"), tap(snd, 0xc800, 0xca00, "snd"), tap(snd, 0xd600, 0xd600, "snd"),
	MIRROR, MIRROR2, main:install_write_tap(0xdd00, 0xdeff, "pal", function() pal = pal + 1 end), tap(main, 0xc880, 0xcfff, "odd")}
pal = 0
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = not os.getenv("NOPIC") and screen:pixels()
	if p ~= last and not os.getenv("NOPIC") then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x %02x\n", manager.machine.time:as_ticks(8000000), fr, math.min(pal, 255))); pal = 0
	if not os.getenv("NOPIC") then ram:write(main:read_range(0xc000, 0xc87f, 8), main:read_range(0xdc00, 0xdcff, 8), main:read_range(0xe000, 0xffff, 8)) end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
