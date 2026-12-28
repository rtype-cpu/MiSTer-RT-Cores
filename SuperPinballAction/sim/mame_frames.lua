-- MAME autoboot script: saves the picture of every frame, the memories and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] mame spbactn -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw.gz: each picture that differs from the one before (512 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 45.312 MHz ticks, kind, address, value"
-- OUT.ram.gz: per frame foreground, background, colours, sprites, work memory, big endian
-- script lines: "frame port value", port is p1, p2, sys, dsw1 or dsw2, value as the program reads it,
-- or memXXXX: the word at 40000 + XXXX of the work memory
-- MAME 0.276 has the two switch banks exchanged: its DSW1 is read at 90030, which is SW2.
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local every = tonumber(os.getenv("EVERY") or "1")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", p1 = ":IN0", p2 = ":IN1", dsw1 = ":DSW2", dsw2 = ":DSW1"}
local function set(name, value)
	if name:match("^mem") then manager.machine.devices[":maincpu"].spaces["program"]:write_u16(0x40000 + tonumber(name:sub(4), 16), value); return end
	if not tags[name] then return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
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
local main, snd = manager.machine.devices[":maincpu"].spaces["program"], manager.machine.devices[":audiocpu"].spaces["program"]
local function now() return manager.machine.time:as_ticks(45312000) end
TAPS = {
	main:install_write_tap(0x90000, 0xa0fff, "io", function(o, d, m) log:write(string.format("%d main %05x %04x\n", now(), o, d)) end),
	snd:install_write_tap(0xf800, 0xf800, "oki", function(o, d, m) log:write(string.format("%d oki 0 %02x\n", now(), d)) end),
	snd:install_write_tap(0xf810, 0xf811, "ym", function(o, d, m) log:write(string.format("%d ym %x %02x\n", now(), o & 1, d)) end)}
local raw, idx, ram = io.popen("gzip -1 > " .. out .. ".raw.gz", "w"), io.open(out .. ".idx", "w"), io.popen("gzip -1 > " .. out .. ".ram.gz", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 0\n", now(), fr))
	if fr % every == 0 then
		for _, r in ipairs{{0x60000, 0x67fff}, {0x70000, 0x77fff}, {0x80000, 0x827ff}, {0x50000, 0x50fff}, {0x40000, 0x43fff}} do ram:write(main:read_range(r[1], r[2], 8)) end
	end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
