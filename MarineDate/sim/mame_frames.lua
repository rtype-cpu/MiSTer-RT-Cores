-- MAME autoboot script: saves the picture of every frame and the port writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n DSW2=n] mame marinedt -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in processor clocks, out, port, value"
-- OUT.ram: per frame 4000-43ff, 4800-4bff
-- script lines: "frame name value", name is sys, dsw1, dsw2, p1x, p1y, p2x or p2y, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", dsw1 = ":DSW1", dsw2 = ":DSW2", p1x = ":P1_TRACKX", p1y = ":P1_TRACKY", p2x = ":P2_TRACKX", p2y = ":P2_TRACKY"}
local ball, first = {}, {}
local function set(name, value)
	if name:sub(1, 1) == "p" then ball[tags[name]] = value; return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
for _, n in ipairs{"dsw1", "dsw2"} do
	local v = os.getenv(n:upper()); if v then set(n, tonumber(v)) end
end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main = manager.machine.devices[":maincpu"].spaces
local F = 9987000
local function now() return manager.machine.time:as_ticks(F) // 4 end
local sel = 0
TAPS = {main.io:install_write_tap(0, 15, "out", function(o, d, m) if o & 15 ~= 14 then log:write(string.format("%d out %x %02x\n", now(), o & 15, d)) end; if o & 15 == 15 then sel = (d >> 2) & 3 end end),
	-- the balls are put in at the port itself, MAME would scale and reverse them
	main.io:install_read_tap(1, 1, "ball", function(o, d, m) return ball[({":P1_TRACKX", ":P2_TRACKX", ":P1_TRACKY", ":P2_TRACKY"})[sel + 1]] or 0 end)}
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %x 00\n", now(), fr))
	local m = main.program
	ram:write(m:read_range(0x4000, 0x43ff, 8), m:read_range(0x4800, 0x4bff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
