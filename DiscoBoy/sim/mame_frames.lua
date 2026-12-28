-- MAME autoboot script: saves the picture of every frame and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] mame discoboy -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw.gz: each picture that differs from the one before (384 x 240, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 48 MHz ticks, kind, address, value" of the port writes of both processors
-- OUT.ram.gz: per frame tiles d000, colours c800, sprites d000, colour values c000, work memory e000
-- script lines: "frame port value", port is p1, p2, sys, dsw1 or dsw2, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", p1 = ":P1", p2 = ":P2", dsw1 = ":DSWA", dsw2 = ":DSWB"}
local function set(name, value)
	if not tags[name] then return end       -- for the core only
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif name ~= "dsw1" and name ~= "dsw2" then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW1") then set("dsw1", tonumber(os.getenv("DSW1"))) end
if os.getenv("DSW2") then set("dsw2", tonumber(os.getenv("DSW2"))) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main, snd = manager.machine.devices[":maincpu"].spaces, manager.machine.devices[":audiocpu"].spaces
local function tap(space, lo, hi, kind, mask)
	return space:install_write_tap(lo, hi, kind, function(o, d, m)
		log:write(string.format("%d %s %02x %02x\n", manager.machine.time:as_ticks(48000000), kind, o & mask, d)) end)
end
TAPS = {tap(main.io, 0x01, 0x07, "main", 255), tap(snd.program, 0xe000, 0xe000, "bank", 0), tap(snd.program, 0xe400, 0xe400, "adp", 0), tap(snd.program, 0xec00, 0xec01, "ym", 1)}
local raw, idx, ram = io.popen("gzip -1 > " .. out .. ".raw.gz", "w"), io.open(out .. ".idx", "w"), io.popen("gzip -1 > " .. out .. ".ram.gz", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
local shares = {}
for _, n in ipairs{"tileram", "att_ram", "spriteram", "palram_1", "palram_2"} do shares[#shares + 1] = manager.machine.memory.shares[":" .. n] or error(n) end
local function dump(s) local t = {}; for i = 0, s.size - 1, 4 do t[#t + 1] = string.pack("<I4", s:read_u32(i)) end; return table.concat(t) end
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", manager.machine.time:as_ticks(48000000), fr))
	for _, s in ipairs(shares) do ram:write(dump(s)) end
	ram:write(main.program:read_range(0xe000, 0xffff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
