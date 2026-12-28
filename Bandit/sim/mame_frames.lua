-- MAME autoboot script: saves the picture of every frame, the memories and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] [EVERY=n] [NOPIX=1] mame bandit -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw.gz: each picture that differs from the one before (256 x 240, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 48 MHz ticks, kind, address, value"
-- OUT.ram.gz: per saved frame text, layer 1, layer 2, colours, colours 2, sprites, work memory, big endian
-- script lines: "frame port value", port is in, sys, dsw, tx0 ty0 tx1 ty1, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local every, nopix = tonumber(os.getenv("EVERY") or "1"), os.getenv("NOPIX")
local ports = manager.machine.ioport.ports
local tags = {["in"] = ":INPUTS", sys = ":SYSTEM", dsw = ":DSW", tx0 = ":track_0", ty0 = ":track_1", tx1 = ":track_2", ty1 = ":track_3"}
local function set(name, value)
	if not tags[name] then return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif f.is_analog then f:set_value(value & f.mask)
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW") then set("dsw", tonumber(os.getenv("DSW"))) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main, snd = manager.machine.devices[":maincpu"].spaces["program"], manager.machine.devices[":audiocpu"].spaces["program"]
local cpu = manager.machine.devices[":maincpu"]
local function now() return manager.machine.time:as_ticks(48000000) end
local vals = {}
local function w(o, d) log:write(string.format("%d main %06x %04x\n", now(), o, d)) end
TAPS = {
	main:install_write_tap(0x240000, 0x240017, "c0", function(o, d, m) w(o, d) end),
	main:install_write_tap(0x246000, 0x246017, "c1", function(o, d, m) w(o, d) end),
	main:install_write_tap(0x24c000, 0x24c017, "c2", function(o, d, m) w(o, d) end),
	main:install_write_tap(0x300000, 0x30ffff, "io", function(o, d, m) w(o, d) end),
	snd:install_write_tap(0x0800, 0x3fff, "snd", function(o, d, m) log:write(string.format("%d snd %04x %02x\n", now(), o, d)) end)}
if os.getenv("PROBE") then
	local seen = {}
	local function r(o, d, m)
		local k = string.format("read %06x mask %04x pc %06x", o, m, cpu.state["CURPC"].value)
		if not seen[k] then seen[k] = true; print(k) end
	end
	TAPS[#TAPS + 1] = main:install_read_tap(0x300000, 0x30ffff, "rio", r)
	TAPS[#TAPS + 1] = main:install_read_tap(0x100000, 0x1fffff, "r1", r)
	TAPS[#TAPS + 1] = main:install_write_tap(0x100000, 0x1fffff, "w1", r)
	local rs = {}
	local function sc(o, d, m) local k = string.format("scroll %06x", o & 0xffff00); if d ~= 0 and not rs[k] then rs[k] = true; print(k, string.format("%04x", d)) end end
	TAPS[#TAPS + 1] = main:install_write_tap(0x242000, 0x2427ff, "s0", sc)
	TAPS[#TAPS + 1] = main:install_write_tap(0x248000, 0x2487ff, "s1", sc)
	TAPS[#TAPS + 1] = main:install_write_tap(0x24c800, 0x24cfff, "s2", sc)
end
-- WFROM WTO: every write of the 68000 to the memories in these frames, to OUT.wr
local wfrom, wto, wf, wfr = tonumber(os.getenv("WFROM") or "0"), tonumber(os.getenv("WTO") or "0"), nil, 0
if wto > 0 then
	wf = io.open(out .. ".wr", "w")
	TAPS[#TAPS + 1] = main:install_read_tap(0x300000, 0x3000ff, "balls", function(o, d, m) local t = now(); local f = t / 835584; if f >= wfrom and f < wto then wf:write(string.format("%d read %06x %04x\n", t, o, d)) end end)
	TAPS[#TAPS + 1] = main:install_write_tap(0x240000, 0x31ffff, "all", function(o, d, m) local t = now(); local f = t / 835584; if f >= wfrom and f < wto then wf:write(string.format("%d %06x %04x\n", t, o, d)) end end)
end
local raw, idx, ram = io.popen("gzip -1 > " .. out .. ".raw.gz", "w"), io.open(out .. ".idx", "w"), io.popen("gzip -1 > " .. out .. ".ram.gz", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	if not nopix then
		local p = screen:pixels()
		if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 0\n", now(), fr))
	if fr % every == 0 and not nopix then
		for _, r in ipairs{{0x244000, 0x245fff}, {0x24a000, 0x24a7ff}, {0x24d000, 0x24d7ff}, {0x310000, 0x3107ff}, {0x314000, 0x3147ff}, {0x31c000, 0x31c7ff}, {0x318000, 0x31bfff}} do ram:write(main:read_range(r[1], r[2], 8)) end
	end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
