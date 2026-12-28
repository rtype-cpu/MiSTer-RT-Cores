-- MAME autoboot script: saves the picture and memory of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW0=n] [DSW1=n] [NORAND=1] mame <set> -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in processor clocks, kind, address, value" of the watched writes
-- OUT.ram: per frame c400-dfff and e000-ffff
-- script lines: "frame port value", port is p1, p2, sys, dsw0, dsw1 (value as the program reads it),
-- or a hex address of the work memory (to set up a test)
-- NORAND=1: the program takes its random numbers from the refresh counter of the processor, which depends on
-- the exact clock of every interrupt. This puts a fixed value there, for runs with a different frame length
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local cpu = manager.machine.devices[":maincpu"]
local mem, io_ = cpu.spaces.program, cpu.spaces.io
local jp = emu.romname() == "gundealrt"
local tags = {sys = jp and ":IN2" or ":IN0", p2 = ":IN1", p1 = jp and ":IN0" or ":IN2", dsw0 = ":DSW0", dsw1 = ":DSW1"}
if os.getenv("NORAND") then
	local r = manager.machine.memory.regions[":maincpu"]
	for i = 0, 0x7ffe do if r:read_u8(i) == 0xed and r:read_u8(i + 1) == 0x5f then r:write_u8(i, 0x7d); r:write_u8(i + 1, 0) end end
end
local function set(name, value)
	if not tags[name] then mem:write_u8(tonumber(name, 16), value) return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif not name:match("^dsw") then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW0") then set("dsw0", tonumber(os.getenv("DSW0"))) end
if os.getenv("DSW1") then set("dsw1", tonumber(os.getenv("DSW1"))) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local function now() return manager.machine.time:as_ticks(6000000) end
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d & 0xff)) end)
end
TAPS = {tap(mem, 0xc010, 0xc023, "reg"), tap(io_, 0x00, 0x01, "ym")}
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(mem:read_range(0xc400, 0xdfff, 8), mem:read_range(0xe000, 0xffff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
