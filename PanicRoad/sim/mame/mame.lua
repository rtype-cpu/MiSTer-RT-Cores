-- MAME autoboot script: saves the picture and the memory of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] [EVERY=n] [COL=n]
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 8 MHz ticks, kind, address, value"
-- OUT.ram: per frame 0000-3fff, c000-cfff at the start of the blanking
-- script lines: "frame port value", port is p1, p2, sys, coin, dsw1, dsw2; value as the program reads it
-- COL=1: collision area answered as the program expects it (leftmost pixel in the lowest bits) and in its place
local E = os.getenv
local frames, out = tonumber(E("FRAMES")), E("OUT")
local val = {p1 = 0xff, p2 = 0xff, sys = 0xff, coin = 0, dsw1 = tonumber(E("DSW1") or "0xbf"), dsw2 = tonumber(E("DSW2") or "0xbe")}
local at = {[0xd400] = "p1", [0xd402] = "p2", [0xd404] = "sys", [0xd406] = "dsw1", [0xd407] = "dsw2"}
local script = {}
if E("SCRIPT") then
	for line in io.lines(E("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local dev = manager.machine.devices
local mp = dev[":maincpu"].spaces.program
local sp = dev[":t5182:t5182_z80"].spaces.program
local si = dev[":t5182:t5182_z80"].spaces.io
local function t() return manager.machine.time:as_ticks(8000000) end
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d) log:write(string.format("%d %s %04x %02x\n", t(), kind, o, d)) end)
end
local fr = 0
local scroll, turned = 0, false
local function reg(o, d)
	if o == 0xd804 then scroll = (scroll & 0xff00) | (d << 1 & 0xfe) | (d >> 7) end
	if o == 0xd802 then scroll = (scroll & 0xff) | ((d & 0xf0) << 4) | ((d & 0x0f) << 12) end
	if o == 0xd80a then turned = d & 4 ~= 0 end
	log:write(string.format("%d reg %04x %02x\n", t(), o, d))
end
TAPS = {mp:install_read_tap(0xd400, 0xd407, "in", function(o, d) if at[o] then return val[at[o]] end end),
	si:install_read_tap(0x30, 0x30, "coin", function(o, d) return val.coin end),
	mp:install_write_tap(0xd800, 0xd80f, "reg", reg), tap(mp, 0xd000, 0xd006, "cmd"), tap(si, 0x00, 0x01, "ym"), tap(sp, 0x4000, 0x40ff, "shs"), tap(mp, 0xd200, 0xd2ff, "shm")}
local tiles, map, attr = manager.machine.memory.regions[":tiles"], manager.machine.memory.regions[":tilerom"], manager.machine.memory.regions[":attrrom"]
local function quad(x, y)      -- 4 pixels from map position x on, leftmost in the lowest bits
	local r = 0
	for n = 0, 3 do
		local m = (x + n) & 0x3fff
		local i = ((y >> 4) << 10) | (m >> 4)
		local a = (((attr:read_u8(i) & 7) << 8 | map:read_u8(i)) << 6) | (y & 15) << 2 | (m >> 2 & 3)
		local b = 3 - (m & 3)
		r = r | ((tiles:read_u8(a) >> b & 1) | (tiles:read_u8(a + 0x20000) >> b & 1) << 1) << (2 * n)
	end
	return r
end
if E("COL") then
	TAPS[#TAPS + 1] = mp:install_read_tap(0x8000, 0xbfff, "col", function(o, d)
		local c = o & 0x3f
		c = turned and (c ~ 1) + 2 or c - 1
		return quad(((scroll >> 2) + ((c - (scroll >> 2)) & 0x3f)) << 2, o >> 6 & 0xff)
	end)
end
-- LAG=n: at picture 100 the processor stands still for n clocks once, LAGE=n: n clocks in each picture from 100 on; to see how much of the game hangs on its timing
local lagt = emu.item(dev[":maincpu"].items["0/m_localtime.attoseconds"])
-- SLAG=n: at picture SLAGF (1) the sound processor stands still for n clocks (3.58 MHz) once: another start phase against the timers and the main processor
local slag = emu.item(dev[":t5182:t5182_z80"].items["0/m_localtime.attoseconds"])
local w0, w1 = tonumber(E("WK0") or "0"), tonumber(E("WK1") or "0")   -- all writes of the pictures WK0 to WK1
if w1 > 0 then TAPS[#TAPS + 1] = mp:install_write_tap(0x0000, 0x3fff, "wk", function(o, d) if fr >= w0 and fr < w1 then log:write(string.format("%d wk %04x %02x\n", t(), o, d)) end end)
	TAPS[#TAPS + 1] = mp:install_write_tap(0xc000, 0xcfff, "wkt", function(o, d) if fr >= w0 and fr < w1 then log:write(string.format("%d wk %04x %02x\n", t(), o, d)) end end) end
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local pics, last = 0, nil
local every = tonumber(E("EVERY") or "1")
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	if fr % every == 0 then
		local p = screen:pixels()
		if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", t(), fr))
	ram:write(mp:read_range(0x0000, 0x3fff, 8), mp:read_range(0xc000, 0xcfff, 8))
	fr = fr + 1
	if fr == tonumber(E("SLAGF") or "1") and E("SLAG") then slag:write(0, slag:read(0) + tonumber(E("SLAG")) * 279365114840) end
	if fr == 100 and E("LAG") then lagt:write(0, lagt:read(0) + tonumber(E("LAG")) * 125000000000) end
	if fr >= 100 and E("LAGE") then lagt:write(0, lagt:read(0) + tonumber(E("LAGE")) * 125000000000) end
	for _, s in ipairs(script[fr] or {}) do val[s[1]] = s[2]; local w = s[1]:match("^w(%x%x%x%x)$"); if w then mp:write_u16(tonumber(w, 16), s[2]) end end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
