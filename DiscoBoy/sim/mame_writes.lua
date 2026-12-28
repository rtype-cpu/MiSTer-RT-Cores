-- MAME autoboot script: saves every write to the picture memories with its time, for beam.py.
--   the same surroundings as mame_frames.lua. OUT.wr.gz: records of 12 bytes: time in 48 MHz ticks (8), address (2), value (1), 0
-- address: 0000 colours (both halves), 1000 tile colours, 2000 tiles, 3000 sprites, 4001 port 01
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", p1 = ":P1", p2 = ":P2", dsw1 = ":DSWA", dsw2 = ":DSWB"}
local function set(name, value)
	if not tags[name] then return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif name ~= "dsw1" and name ~= "dsw2" then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW1") then set("dsw1", tonumber(os.getenv("DSW1"))) end
if os.getenv("DSW2") then set("dsw2", tonumber(os.getenv("DSW2"))) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local wr = io.popen("gzip -1 > " .. out .. ".wr.gz", "w")
local cpu = manager.machine.devices[":maincpu"].spaces
local sel, pal = 0, 0
local function put(a, d) wr:write(string.pack("<I8I2I2", manager.machine.time:as_ticks(48000000), a, d & 255)) end
TAPS = {
	cpu.io:install_write_tap(0, 7, "io", function(o, d, m) o = o & 255
		if o == 0 then sel = d & 1 elseif o == 7 then pal = (d >> 5 & 1) * 0x800 elseif o == 1 then put(0x4001, d) end end),
	cpu.program:install_write_tap(0xc000, 0xdfff, "vid", function(o, d, m)
		if o < 0xc800 then put(pal | o & 0x7ff, d) elseif o < 0xd000 then put(0x1000 | o & 0x7ff, d) else put((sel == 1 and 0x3000 or 0x2000) | o & 0xfff, d) end end)}
local fr = 0
emu.register_frame_done(function()
	if fr >= frames then return end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then wr:close(); manager.machine:exit() end
end)
