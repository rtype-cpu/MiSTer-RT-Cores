-- MAME autoboot script: saves the picture of every frame and the port writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSWA=n DSWB=n BUSY=1] mame ohpaipee -autoboot_delay 0 -autoboot_script sim/cap.lua
-- OUT.raw: each picture that differs from the one before (512 x 240, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in us, out, port, value"
-- script lines: "frame port value", port is p1, p2, sys, dswa or dswb, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", p1 = ":P1", p2 = ":P2", dswa = ":DSWA", dswb = ":DSWB"}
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
-- BUSY=1: the program sees the blitter work, 2.5 us for each byte. The driver of MAME counts this time but does not connect it.
local r, till = {[0x24] = 0, [0x26] = 0}, 0
if os.getenv("BUSY") then
	RTAP = main.io:install_read_tap(0x90, 0x90, "busy", function(o, d, m) if now() < till - 0.05 then return d & 0xfe end end)
end
TAP = main.io:install_write_tap(0x00, 0xff, "out", function(o, d, m)
	local p = o & 0xff
	if p == 0x24 or p == 0x26 then r[p] = d end
	if p == 0x25 then
		local w = (r[0x26] & 1 ~= 0) and r[0x24] ~ 255 or r[0x24]
		local h = (r[0x26] & 2 ~= 0) and d ~ 255 or d
		till = now() + 2.5 * (w + 1) * (h + 1)
	end
	log:write(string.format("%.3f out %02x %02x\n", now(), o & 0xff, d)) end)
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
