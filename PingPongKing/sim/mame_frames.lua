-- MAME autoboot script: saves the picture and memory of every frame and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] [DSW3=n] [HLE=1] mame ppking -autoboot_delay 0 -autoboot_script ...
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation); OUT.idx: its number per frame
-- OUT.log: "time in 6 MHz clocks, kind, address, value"; OUT.ram: per frame c000-cbff and d000-f7ff
-- script lines: "frame port value", port is p1, p2, sys, dsw1-3, or a hex address
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local cpu, sub, snd = manager.machine.devices[":maincpu"], manager.machine.devices[":sub"], manager.machine.devices[":audiocpu"]
local mem, io_ = cpu.spaces.program, cpu.spaces.io
local sio, smem = sub.spaces.io, sub.spaces.program
local tags = {sys = ":SYSTEM", p1 = ":P1", p2 = ":P2", dsw1 = ":DSW1", dsw2 = ":DSW2", dsw3 = ":DSW3"}
if ports[":COINS"] then tags.coins = ":COINS" end    -- only in the corrected MAME
local function set(name, value)
	if not tags[name] then mem:write_u8(tonumber(name, 16), value) return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
for _, n in ipairs({"dsw1", "dsw2", "dsw3"}) do if os.getenv(n:upper()) then set(n, tonumber(os.getenv(n:upper()))) end end
-- NORAND: after the program has checked its ROMs (frame 200), "ld a,0eh" in place of "ld a,r", so no random numbers from the refresh counter
local function norand()
	local r = manager.machine.memory.regions[":maincpu"]
	for i = 0, 0xbffe do if r:read_u8(i) == 0xed and r:read_u8(i + 1) == 0x5f then r:write_u8(i, 0x3e); r:write_u8(i + 1, 0x0e) end end
end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local function now() return manager.machine.time:as_ticks(6000000) end
local function w(space, lo, hi, kind) return space:install_write_tap(lo, hi, kind, function(o, d, m) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d & 0xff)) end) end
local function r(space, lo, hi, kind) return space:install_read_tap(lo, hi, kind, function(o, d, m) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d & 0xff)) end) end
TAPS = {w(mem, 0xcc00, 0xcfff, "reg"), w(io_, 0xc000, 0xc007, "lat"), w(io_, 0xc09e, 0xc09f, "mw"), w(io_, 0xc0c0, 0xc0c1, "uw"), w(sio, 0x00, 0x01, "ym"), w(sio, 0xa0, 0xa7, "fc"), w(sio, 0xe0, 0xe0, "cmd"), w(snd.spaces.program, 0x1000, 0x1fff, "adp")}
if os.getenv("LINK") then table.insert(TAPS, r(io_, 0xc09e, 0xc09f, "mr")); table.insert(TAPS, w(sio, 0x20, 0x21, "sw")); table.insert(TAPS, r(sio, 0x20, 0x21, "sr")); table.insert(TAPS, w(sio, 0x80, 0x81, "xw")); table.insert(TAPS, w(sio, 0x40, 0x40, "ack")) end
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(mem:read_range(0xc000, 0xcbff, 8), mem:read_range(0xd000, 0xf7ff, 8))
	fr = fr + 1
	if fr == 200 and os.getenv("NORAND") then norand() end
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
