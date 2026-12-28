-- MAME autoboot script: saves the picture and memory of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] mame <set> -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in clocks of 3.072 MHz, kind, address, value"
-- OUT.ram: per frame 1000-1fff
-- script lines: "frame port value", port is in0, in1, in2, svc, dsw (value as the program reads it)
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local cpu = manager.machine.devices[":maincpu"]
local mem, io_, dat = cpu.spaces.program, cpu.spaces.io, cpu.spaces.data
local tags = {in0 = ":IN0", in1 = ":IN1", in2 = ":IN2", svc = ":SERVICE1", dsw = ":DSW0"}
local function set(name, value)
	if name:sub(1, 1) == "@" then mem:write_u8(tonumber(name:sub(2), 16), value); return end      -- "@1cf3": a byte of the RAM
	if name == "dsw" then                     -- bit by bit: two switches have the same name, and the list of fields only holds one of them
		for b = 0, 7 do local f = ports[tags.dsw]:field(1 << b); f.user_value = value & f.mask end
		return
	end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		else f:set_value((value & f.mask) ~= 0 and 1 or 0) end
	end
end
if os.getenv("DSW") then set("dsw", tonumber(os.getenv("DSW"))) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(@?%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local function now() return manager.machine.time:as_ticks(3072000) end
local function line(kind, o, d) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d & 0xff)) end
local function w(space, lo, hi, kind) return space:install_write_tap(lo, hi, kind, function(o, d, m) line(kind, o, d) end) end
local function r(space, lo, hi, kind) return space:install_read_tap(lo, hi, kind, function(o, d, m) line(kind, o, d) end) end
-- MUTE=1: the SN76496 only gets "volume off", so that the sound file holds the Donkey Kong part alone; no pictures
local mute = os.getenv("MUTE")
TAPS = {mute and dat:install_write_tap(0, 1, "sn", function() return 0xff end) or w(dat, 0, 1, "sn"), w(io_, 0, 255, "iow")}
if os.getenv("READS") then TAPS[3] = r(io_, 0, 255, "ior"); TAPS[4] = r(dat, 0, 1, "dr") end
for m = 0, 0x6000, 0x2000 do                                  -- every place appears four times
	table.insert(TAPS, w(mem, 0x1400 + m, 0x15ff + m, "reg")); table.insert(TAPS, w(mem, 0x1f80 + m, 0x1fff + m, "dma"))
	if os.getenv("READS") then table.insert(TAPS, r(mem, 0x1f80 + m, 0x1fff + m, "dmar")); table.insert(TAPS, r(mem, 0x1400 + m, 0x15ff + m, "inr")) end
end
-- PICLOG=1: OUT.pw, every write to what the picture is made of: time, address, value (8 bytes each)
local pw
if os.getenv("PICLOG") then
	pw = io.open(out .. ".pw", "wb"); PW = {}
	local function p(o, d, m) pw:write(string.pack("<I4I2I2", now(), o & 0x1fff, d & 0xff)) end
	for m = 0, 0x6000, 0x2000 do for _, a in ipairs({{0x1000, 0x13ff}, {0x1580, 0x1587}, {0x1800, 0x1bff}}) do table.insert(PW, mem:install_write_tap(a[1] + m, a[2] + m, "pw", p)) end end
end
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last and not mute then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(mem:read_range(0x1000, 0x13ff, 8), string.rep("\0", 512), mem:read_range(0x1600, 0x1f7f, 8), string.rep("\0", 128))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); if pw then pw:close() end; manager.machine:exit() end
end)
