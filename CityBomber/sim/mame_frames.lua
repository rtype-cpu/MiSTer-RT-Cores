-- MAME autoboot script: saves the picture of every frame, the memories and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [SET="dsw0=255 dsw1=90"] [EVERY=n] mame citybomb -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw.gz: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 55.296 MHz ticks, kind, address, value"
-- OUT.ram.gz: per frame character memory, tiles, scroll, sprites, colours, work memory, big endian
-- script lines: "frame port value", port is in0, in1, in2, dsw0, dsw1, accel or wheel, value as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local every = tonumber(os.getenv("EVERY") or "1")
local ports = manager.machine.ioport.ports
local tags = {in0 = ":IN0", in1 = ":IN1", in2 = ":IN2", dsw0 = ":DSW0", dsw1 = ":DSW1", accel = ":ACCEL", wheel = ":WHEEL"}
local function set(name, value)
	if not tags[name] then return end
	for _, f in pairs(ports[tags[name]].fields) do
		if f.is_analog then f:set_value(value)
		elseif f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif not (name == "in2" and f.mask == 0x80) then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
for n, v in (os.getenv("SET") or ""):gmatch("(%w+)=(%w+)") do set(n, tonumber(v)) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main, snd = manager.machine.devices[":maincpu"].spaces["program"], manager.machine.devices[":audiocpu"].spaces["program"]
local function now() return manager.machine.time:as_ticks(55296000) end
local function tap(space, a, b, name) return space:install_write_tap(a, b, name, function(o, d, m) log:write(string.format("%d %s %05x %x\n", now(), name, o, d & m)) end) end
TAPS = { tap(main, 0xf0010, 0xf0011, "latch"), tap(main, 0xf0020, 0xf0021, "adc"), tap(main, 0xf8000, 0xf8001, "ctrl"),
	tap(snd, 0x9800, 0x98ff, "scc"), tap(snd, 0xa000, 0xa001, "ym"), tap(snd, 0xb000, 0xb00d, "pcm"), tap(snd, 0xc000, 0xc000, "bank") }
local raw, idx, ram = io.popen("gzip -1 > " .. out .. ".raw.gz", "w"), io.open(out .. ".idx", "w"), io.popen("gzip -1 > " .. out .. ".ram.gz", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 0\n", now(), fr))
	if fr % every == 0 then
		for _, r in ipairs{{0x200000, 0x213fff}, {0x300000, 0x300fff}, {0x310000, 0x310fff}, {0xe0000, 0xe1fff}, {0x80000, 0x87fff}} do ram:write(main:read_range(r[1], r[2], 8)) end
	end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
