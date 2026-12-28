-- MAME autoboot script: saves the picture of every frame, the memories and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] mame jongbou -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw.gz: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 48 MHz ticks, kind, address, value"
-- OUT.ram.gz: per frame sprite and work memory, big endian
-- script lines: "frame name value", names dsw, btn (start1 start2 shot1 shot2), dial1, dial2, coin; w20410 writes a byte of the work memory
-- BOT=file: plays by itself and writes what it did as a script
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local every = tonumber(os.getenv("EVERY") or "1")
local ports = manager.machine.ioport.ports
local function field(p, m) for _, f in pairs(ports[p].fields) do if f.mask & m ~= 0 then return f end end end
local function set(name, v)
	if name == "dsw" then for _, f in pairs(ports[":IN1"].fields) do f.user_value = v & f.mask end
	elseif name == "btn" then for i = 0, 3 do field(":IN0", 0x1000 << i):set_value(v >> i & 1) end
	elseif name == "coin" then for i = 0, 1 do field(":IN2", 1 << i):set_value(v >> i & 1) end
	elseif name:match("^w%x+$") then manager.machine.devices[":maincpu"].spaces["program"]:write_u8(tonumber(name:sub(2), 16), v)
	elseif name == "dial1" then field(":IN3", 15):set_value(v & 15)
	elseif name == "dial2" then field(":IN4", 15):set_value(v & 15) end
end
if os.getenv("DSW") then set("dsw", tonumber(os.getenv("DSW"))) end
set("dial1", 0); set("dial2", 0)
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main, snd = manager.machine.devices[":maincpu"].spaces["program"], manager.machine.devices[":audiocpu"].spaces["io"]
local function now() return manager.machine.time:as_ticks(48000000) end
local aya = 0
TAPS = {
	main:install_write_tap(0x60000, 0xfffff, "io", function(o, d, m) log:write(string.format("%d main %05x %04x\n", now(), o, d)) end),
	snd:install_write_tap(0x00, 0x01, "ay", function(o, d, m) if o & 1 == 0 then aya = d & 15 else log:write(string.format("%d ay %x %02x\n", now(), aya, d)) end end)}
local trace, tfr = tonumber(os.getenv("TRACE") or "0"), 0
if trace > 0 then
	local mem = manager.machine.devices[":audiocpu"].spaces["program"]
	local function add(t, k) return function(o, d, m) if tfr >= trace then log:write(string.format("%d %s %x %02x\n", now(), k, o, d)) end end end
	table.insert(TAPS, mem:install_write_tap(0x8000, 0x83ff, "zw", add(0, "zw")))
	table.insert(TAPS, snd:install_write_tap(0x02, 0x02, "lc", add(0, "lc")))
	table.insert(TAPS, snd:install_read_tap(0x01, 0x01, "lr", add(0, "lr")))
end
local raw, idx, ram = io.popen("gzip -1 > " .. out .. ".raw.gz", "w"), io.open(out .. ".idx", "w"), io.popen("gzip -1 > " .. out .. ".ram.gz", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
BOT = os.getenv("BOT") and dofile(os.getenv("BOTLUA"))(main, set, io.open(os.getenv("BOT"), "w")) or nil
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 0\n", now(), fr))
	if fr % every == 0 then for _, r in ipairs{{0x40000, 0x41fff}, {0x20000, 0x20fff}} do ram:write(main:read_range(r[1], r[2], 8)) end end
	fr = fr + 1; tfr = fr
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if BOT then BOT(fr) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
