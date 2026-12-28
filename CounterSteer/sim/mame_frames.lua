-- MAME autoboot script: saves the picture and memory of every frame and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] mame cntsteer -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (32 bit, before rotation), OUT.siz: its width and height
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 2 MHz clocks, kind, address, value" of the watched writes
-- OUT.ram: per frame 0000-0fff (shared), 1000-11ff (sprites), 2000-27ff (text), 1000-1fff of the second processor (map)
-- script lines: "frame port value": p1, steer, coin (as the program reads them), dsw,
-- or a hex address of the shared memory (to set up a test)
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local dev = manager.machine.devices
local mem, sub, snd = dev[":maincpu"].spaces.program, dev[":subcpu"].spaces.program, dev[":audiocpu"].spaces.program
local STEER = {[0xff]=0x80, [0xfe]=0xa0, [0xfc]=0xc0, [0xf8]=0xe0, [0xf0]=0xff, [0xef]=0x60, [0xcf]=0x40, [0x8f]=0x20, [0x0f]=0x00}
local function analog(tag, v) for _, f in pairs(ports[tag].fields) do f:set_value(v) end end
local function set(name, value)
	if name == "steer" then analog(":AN_STEERING", STEER[value]) return end
	if name == "p1" then analog(":AN_THROTTLE", 15 - (value & 15)) end
	local tag = ({p1 = ":P1", coin = ":COINS", dsw = ":DSW0"})[name]
	if not tag then sub:write_u8(tonumber(name, 16), value) return end
	for b = 0, 7 do                                         -- by bit: .fields is keyed by name and several are called "Unknown"
		local f = (tag ~= ":P1" or b > 3) and (tag ~= ":COINS" or b < 3) and ports[tag]:field(1 << b)
		if not f then
		elseif f.type_class == "dipswitch" then if value then f.user_value = value & f.mask end
		elseif f.type_class ~= "internal" and f.mask & 0x8f ~= 0x0f then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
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
fr_ = 0
local function now() return manager.machine.time:as_ticks(2000000) end
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d & 0xff)) end)
end
TAPS = {tap(mem, 0x3000, 0x3001, "main"), tap(sub, 0x3000, 0x3007, "sub"),
	tap(snd, 0x2000, 0x2000, "snd"), tap(snd, 0x4000, 0x4000, "snd"), tap(snd, 0x6000, 0x6000, "snd"), tap(snd, 0x8000, 0x8000, "snd")}
if os.getenv("TRACE") then                                     -- reads that show where the processors are
	local from = tonumber(os.getenv("TRACE"))
	local function rd(space, a, kind) return space:install_read_tap(a, a, kind .. a, function(o, d, m) if fr_ >= from then log:write(string.format("%d %s %04x 00\n", now(), kind, a)) end end) end
	for _, a in ipairs{0xfff8, 0xfffc, 0x416} do table.insert(TAPS, rd(mem, a, "mrd")); table.insert(TAPS, rd(sub, a, "srd")) end
end
if os.getenv("BUS") then                                       -- everything the first processor does, for 60 cycles
	local from = tonumber(os.getenv("BUS"))
	table.insert(TAPS, mem:install_read_tap(0, 0xffff, "bus", function(o, d, m) local t = now(); if t >= from and t < from + 60 then log:write(string.format("%d busr %04x %02x\n", t, o, d)) end end))
end
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
emu.register_frame_done(function()
	if fr >= frames then return end
	local p, w, h = screen:pixels()
	if fr == 0 then local s = io.open(out .. ".siz", "w"); s:write(w, " ", h, "\n"); s:close() end
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(mem:read_range(0x0000, 0x11ff, 8), mem:read_range(0x2000, 0x27ff, 8), sub:read_range(0x1000, 0x1fff, 8))
	fr = fr + 1; fr_ = fr
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
