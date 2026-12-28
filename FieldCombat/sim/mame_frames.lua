-- MAME autoboot script: saves the picture of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW0=n] [DSW1=n] [CHIP=1] mame fcombat -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (320 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in ticks of the crystal, kind, address, value" of the watched writes
-- OUT.ram: per frame c000-c7ff, d000-d7ff, d800-d8ff, sound 4000-47ff
-- script lines: "frame port value", port is p1, p2, sys, dsw0, dsw1 (value as the program reads it),
-- coin (1 = the NMI pin goes low) or a hex address of the work memory (to set up a test)
-- CHIP=1: e400 answers like the counter chip of the core, instead of always FF
local every = tonumber(os.getenv("EVERY") or 1)     -- save only every n-th picture
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local cpu, snd = manager.machine.devices[":maincpu"].spaces.program, manager.machine.devices[":audiocpu"].spaces.program
local tags = {sys = ":IN0", p1 = ":IN1", p2 = ":IN2", dsw0 = ":DSW0", dsw1 = ":DSW1", coin = ":COIN"}
local function set(name, value)
	if not tags[name] then cpu:write_u8(tonumber(name, 16), value) return end
	if name == "coin" then value = 1 - value end     -- MAME pulls the NMI pin when the switch opens
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif not name:match("^dsw") then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW0") then set("dsw0", tonumber(os.getenv("DSW0"))) end
if os.getenv("DSW1") then set("dsw1", tonumber(os.getenv("DSW1"))) end
set("coin", 0)
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local function now() return manager.machine.time:as_ticks(20000000) end
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d)) end)
end
TAPS = {tap(cpu, 0xe800, 0xed00, "reg"), tap(cpu, 0xef00, 0xef00, "latch"), tap(snd, 0x8002, 0xc003, "ay")}
if os.getenv("CHIP") then
	local seg, digit, old = {[0] = 0x0f, 2, 0x17, 0x13, 0x1a, 0x19, 0x1d, 0x0b, 0x1f, 0x1b}, 0, 0
	table.insert(TAPS, cpu:install_write_tap(0xee00, 0xee00, "chipw", function(o, d, m)
		if d & 2 ~= 0 and old == 0 then digit = (digit + 1) % 10 end; old = d & 2 end))
	table.insert(TAPS, cpu:install_read_tap(0xe400, 0xe400, "chipr", function(o, d, m) return 0xc1 | seg[digit] << 1 end))
end
-- MAME 0.276 still has a 20 MHz crystal and 424 pixels per line. Newer versions have what was
-- measured on a board: 19.968 MHz and 448 pixels. Times are counted in crystal ticks, the sound is
-- recorded at 48077 Hz to be compared with 48000 Hz, and the core is built with 424 pixels for this.
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
emu.register_frame_done(function()
	if fr >= frames then return end
	if fr % every == 0 then
		local p = screen:pixels()
		if p ~= last then raw:write(p); last = p; pics = pics + 1 end
		idx:write(pics - 1, "\n")
	else idx:write("-1\n") end
	log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(cpu:read_range(0xc000, 0xc7ff, 8), cpu:read_range(0xd000, 0xd7ff, 8), cpu:read_range(0xd800, 0xd8ff, 8), snd:read_range(0x4000, 0x47ff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
