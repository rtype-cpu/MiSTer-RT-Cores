-- MAME autoboot script: saves the picture and the memory of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] [EVERY=n]
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 6 MHz ticks, kind, address, value"
-- OUT.ram: per frame d000-d7ff, d800-d8ff, da00-daff, dc00-dc0f, e000-ffff at the start of the blanking
-- script lines: "frame port value", port is p1, p2, sys, coin, dsw1, dsw2; value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
-- the program reads the inputs through taps, so every bit can be set, also those MAME does not list
local val = {p1 = 0xff, p2 = 0xff, sys = 0xff, coin = 0xfc, dsw1 = tonumber(os.getenv("DSW1") or "0xff"), dsw2 = tonumber(os.getenv("DSW2") or "0xff")}
local at = {[0xc000] = "p1", [0xc001] = "p2", [0xc002] = "sys", [0xc003] = "dsw2", [0xc004] = "dsw1", [0x4013] = "coin"}
local function set(name, value) val[name] = value end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local mp = manager.machine.devices[":maincpu"].spaces.program
local sp = manager.machine.devices[":audiocpu"].spaces.program
local function t() return manager.machine.time:as_ticks(6000000) end
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d) log:write(string.format("%d %s %04x %02x\n", t(), kind, o, d)) end)
end
local function inp(o, d) return val[at[o]] end
TAPS = {mp:install_read_tap(0xc000, 0xc004, "in", inp), sp:install_read_tap(0x4013, 0x4013, "coin", inp), tap(mp, 0xdc00, 0xdc1f, "reg"), tap(mp, 0xde00, 0xde06, "cmd"), tap(sp, 0x4008, 0x4009, "ym"), tap(sp, 0x4018, 0x4019, "ans"), tap(sp, 0x401b, 0x401b, "cnt")}
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
local every = tonumber(os.getenv("EVERY") or "1")
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	if fr % every == 0 then
		local p = screen:pixels()
		if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", t(), fr))
	ram:write(mp:read_range(0xd000, 0xd8ff, 8), mp:read_range(0xda00, 0xdaff, 8), mp:read_range(0xdc00, 0xdc0f, 8), mp:read_range(0xe000, 0xffff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
