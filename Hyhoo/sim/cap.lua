-- MAME autoboot script: saves the picture of every frame and the port writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSWA=n DSWB=n] mame hyhoo -autoboot_delay 0 -autoboot_script sim/cap.lua
-- OUT.raw: each picture that differs from the one before (512 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in us, out, port, value"
-- script lines: "frame port value", port is in0, in1, in2, sys, dswa or dswb, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", in0 = ":IN0", in1 = ":IN1", in2 = ":IN2", dswa = ":DSWA", dswb = ":DSWB"}
local function set(name, value)
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif f.type_class ~= "internal" then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
for _, n in ipairs({"dswa", "dswb"}) do local v = os.getenv(n:upper()); if v then set(n, tonumber(v)) end end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr and tags[n] then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main = manager.machine.devices[":maincpu"].spaces
local function now() return manager.machine.time:as_double() * 1e6 end
TAP = main.io:install_write_tap(0x00, 0xff, "out", function(o, d, m) log:write(string.format("%.3f out %02x %02x\n", now(), o & 0xff, d)) end)
-- the programs read switches that MAME does not have (hyhoo A-8, hyhoo2 bank B): give them the whole value
if os.getenv("DSWA") and os.getenv("DSWB") then
	local v, reg = {[14] = tonumber(os.getenv("DSWA")), [15] = tonumber(os.getenv("DSWB"))}, 0
	TAPA = main.io:install_write_tap(0x83, 0x83, "ay", function(o, d, m) reg = d end)
	TAPB = main.io:install_read_tap(0x81, 0x81, "sw", function(o, d, m) return v[reg] end)
end
local raw, idx = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%.3f frame %04x 00\n", now(), fr))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); log:close(); manager.machine:exit() end
end)
