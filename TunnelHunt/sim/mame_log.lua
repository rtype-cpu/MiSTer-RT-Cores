-- MAME autoboot script: what the program does in MAME, in the form of tb.
--   FRAMES=n OUT=prefix [SCRIPT=file] [B4=n] [B3=n] mame tunhunt -video none -sound none -autoboot_delay 0 -autoboot_script sim/mame_log.lua
-- OUT.log: "frame time address value" for each write to the registers (1000-4FFF).
-- OUT.ram: RAM 0000-03FF at the end of each picture.
-- OUT.raw/.idx (with PICS=n): every n-th picture, 32 bit.
-- Same inputs as tb: script lines "frame name value" with in0 (0 = pressed), px, py, b4, b3.
-- The random number register (400A) gives the same fixed sequence as "tb random=1", because the real
-- one depends on the exact time of each read. MAME's wiring of the switches on B3 is not the one of
-- the board (switches 1 and 2), so the switches and the stick are answered here.
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local o = {in0 = 0x7f, px = 81, py = 81, b4 = tonumber(os.getenv("B4") or 2), b3 = tonumber(os.getenv("B3") or 0x11)}
local own = os.getenv("OWNDIPS")        -- 1: MAME's own switches and stick
local cfg = os.getenv("CFGDIPS")        -- 1: switches from MAME's cfg file (mame_cfg.py), only the stick and switch 1 of B3 from here
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local cpu = manager.machine.devices[":maincpu"]
local mem = cpu.spaces["program"]
local function apply(fr) for _, s in ipairs(script[fr] or {}) do
	local a = s[1]:match("^m(%x%x%x%x)$"); if a then mem:write_u8(tonumber(a, 16), s[2]) else o[s[1]] = s[2] end end end
local screen = manager.machine.screens:at(1)
local log, ram = io.open(out .. ".log", "w"), io.open(out .. ".ram", "wb")
local fr, lfsr = 0, 0xACE1
apply(0)
TAPS = {
	mem:install_write_tap(0x1000, 0x4fff, "log", function(a, d, m) log:write(string.format("%d %d %04x %02x\n", fr, manager.machine.time:as_ticks(2016000), a, d)) end),
	mem:install_read_tap(0x2000, 0x2006, "sw", function(a, d, m) return (d & 0x7f) | (((o.in0 >> (a & 7)) & 1) << 7) end),
	mem:install_read_tap(0x400a, 0x400a, "rnd", function(a, d, m)
		lfsr = (lfsr >> 1) ~ ((lfsr & 1) * 0xB400); return lfsr & 0xff end),
}
if not own then
	table.insert(TAPS, mem:install_read_tap(0x3008, 0x3008, "b4", function(a, d, m) return cfg and d or o.b4 end))
	table.insert(TAPS, mem:install_read_tap(0x4000, 0x4007, "pot", function(a, d, m)
		-- a switch that is on: 128 from MAME's driver, 228 from a POKEY that counts to the end. The program writes it back to 400B
		if cfg and a > 0x4001 and a < 0x4007 then return d >= 128 and 228 or 0 end
		if a == 0x4000 then return o.py elseif a == 0x4001 then return o.px elseif a == 0x4002 then return 0 end
		return ((o.b3 >> (0x4007 - a)) & 1) * 228
	end))
end
local pics = tonumber(os.getenv("PICS") or 0)
local raw = pics > 0 and io.open(out .. ".raw", "wb")
emu.register_frame_done(function()
	if fr >= frames then return end
	for i = 0, 0x3ff do ram:write(string.char(mem:read_u8(i))) end
	if raw and fr % pics == 0 then raw:write((screen:pixels())) end
	fr = fr + 1
	apply(fr)
	if fr == frames then log:close(); ram:close(); if raw then raw:close() end; manager.machine:exit() end
end)
