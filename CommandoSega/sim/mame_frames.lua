-- MAME autoboot script: saves the picture of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [D1=n] [D2=n] mame commsega -autoboot_delay 0 -autoboot_script mame_frames.lua
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 18.432 MHz ticks, kind, address, value" of the watched writes
-- OUT.ram: per frame 8000-8fff, 9800-9fff, the 16 bytes of the bullet register, 16 bytes of latches
-- script lines: "frame port value", port is p1, p2, d1 or d2, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {p1 = ":P1", p2 = ":P2", d1 = ":DSW1", d2 = ":DSW2"}
local function set(name, value)
	if not tags[name] then return end -- joy and joy1 are for tb only
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("D1") then set("d1", tonumber(os.getenv("D1"))) end
if os.getenv("D2") then set("d2", tonumber(os.getenv("D2"))) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main = manager.machine.devices[":maincpu"].spaces.program
local snd = manager.machine.devices[":timeplt_audio:tpsound"].spaces.program
local attr, latch = {}, {}
for i = 0, 15 do attr[i] = 0; latch[i] = 0 end
local function tap(space, lo, hi, kind, fn)
	return space:install_write_tap(lo, hi, kind, function(o, d, m)
		if fn then fn(o, d) end
		log:write(string.format("%d %s %04x %02x\n", manager.machine.time:as_ticks(18432000), kind, o & 0xffff, d)) end)
end
local hash, count = 0, 0
local function every(o, d) hash = (hash + ((((o & 0xffff) << 8 | d) * 2654435761) >> 8 & 0xffffff)) & 0xffffff; count = count + 1 end
TAPS = {main:install_write_tap(0x8000, 0x8fff, "h1", every), main:install_write_tap(0x9800, 0x9f7f, "h2", every), main:install_write_tap(0xa000, 0xa0ff, "h3", every),
	main:install_write_tap(0xa181, 0xa181, "h4", function(o, d) if d & 1 == 0 then log:write(string.format("%d hash %06x %d\n", manager.machine.time:as_ticks(18432000), hash, count)) end end),
	tap(main, 0xa000, 0xa0ff, "attr", function(o, d) if o < 0xa080 then attr[o & 15] = d end end),
	tap(main, 0xa100, 0xa1ff, "reg", function(o, d) if o >= 0xa180 then latch[o & 7] = d & 1 end end),
	tap(snd, 0x3000, 0x7fff, "snd")}
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", manager.machine.time:as_ticks(18432000), fr))
	local t = {}
	for i = 0, 15 do t[#t + 1] = string.char(attr[i]) end
	for i = 0, 15 do t[#t + 1] = string.char(latch[i]) end
	ram:write(main:read_range(0x8000, 0x8fff, 8), main:read_range(0x9800, 0x9fff, 8), table.concat(t))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[1] == "d1" and ((s[2] & 0xc0) | (tonumber(os.getenv("D1") or "255") & 0x3f)) or s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
