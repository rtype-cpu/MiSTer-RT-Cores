-- MAME autoboot script: saves the picture of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] mame gemcrush -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (320 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 7 MHz ticks, kind, address, value" of the watched writes
-- OUT.ram: per frame video RAM 4000-ffff, colours, 8000-9fff
-- script lines: "frame port value", port is in0, in1, in2 or dsw, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {in0 = ":IN0", in1 = ":IN1", in2 = ":IN2", dsw = ":DSW"}
local function set(name, value)
	if not tags[name] then return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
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
local cpu = manager.machine.devices[":maincpu"]
if (os.getenv("RND") or "") ~= "" then   -- same change as make_rom.py with a third argument
	local r = manager.machine.memory.regions[":maincpu"]
	for i, v in ipairs({0x3a, 0xc4, 0x90, 0xc9}) do r:write_u8(0x27 + i, v) end
	for _, p in ipairs({0x1fbf1, 0x1fc31, 0x3023a, 0x394e0, 0x3c576, 0x3d4fe}) do assert(r:read_u8(p) == 0xed); r:write_u8(p, 0xef); r:write_u8(p + 1, 0) end
end
local main, data = cpu.spaces["program"], cpu.spaces["vram_space"]
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m)
		log:write(string.format("%d %s %04x %02x\n", manager.machine.time:as_ticks(7000000), kind, o & 0xffff, d)) end)
end
TAPS = {tap(main, 0xfe00, 0xfe04, "reg"), tap(main, 0xff00, 0xff03, "reg"), tap(main, 0xa004, 0xa005, "snd"), tap(main, 0xa000, 0xa003, "ppi"),
	tap(main, 0xfe05, 0xfeff, "vrg"), tap(data, 0x40000, 0x5ffff, "bitmap"), tap(data, 0x10000, 0x13fff, "low")}
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", manager.machine.time:as_ticks(7000000), fr))
	ram:write(data:read_range(0x14000, 0x1ffff, 8), data:read_range(0x80000, 0x801ff, 8), main:read_range(0x8000, 0x9fff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
