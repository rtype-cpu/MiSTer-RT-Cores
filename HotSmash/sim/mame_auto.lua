-- MAME autoboot script: saves the picture and memory of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n]
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in processor clocks, kind, address, value" of the watched writes
-- OUT.ram: per frame e000-ffff, the colours and 128 bytes of the microcontroller (00-7f, 00-0f as 0)
-- script lines: "frame port value", port is sys, btn, dsw, dsw2, dial1, dial2, or a hex address of the memory
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local cpu = manager.machine.devices[":maincpu"]
local mem = cpu.spaces.program
local mcu = manager.machine.devices[":mcu"].spaces.program
local tags = {sys = ":SYSTEM", btn = ":BUTTONS", dsw = ":DSW1", dsw2 = ":DSW2", dial1 = ":DIAL1", dial2 = ":DIAL2"}
local function set(name, value)
	if not tags[name] then mem:write_u8(tonumber(name, 16), value) return end
	for _, f in pairs(ports[tags[name]].fields) do
		if name:match("^dial") then f:set_value(value)
		elseif f.type_class == "dipswitch" then f.user_value = value & f.mask
		elseif f.mask & 0xc0 == 0 then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW2") then set("dsw2", tonumber(os.getenv("DSW2"))) end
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
local function now() return manager.machine.time:as_ticks(6000000) end
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d & 0xff)) end)
end
local io_ = cpu.spaces.io
TAPS = {tap(io_, 0x000, 0x3ff, "pal"), tap(io_, 0x402, 0x403, "ay"), tap(io_, 0x408, 0x408, "mcu"), tap(io_, 0x410, 0x410, "ctl"), tap(io_, 0x418, 0x41f, "smp")}
local fr = 0
-- AUTO=1 or -1: plays by itself from frame AUTO0 on, the paddle follows the ball. The inputs go into OUT.play as a script
-- PL=2: also for player 2
local auto, auto0, play, dial = tonumber(os.getenv("AUTO") or "0"), tonumber(os.getenv("AUTO0") or "0"), nil, 0
if auto ~= 0 then play = io.open(out .. ".play", "w") end
local function put(name, value) set(name, value); play:write(string.format("%d %s 0x%02x\n", fr, name, value)) end
local idle, dial2, two = 280, 0, os.getenv("PL") == "2"
local function step(e) if e > 1 then return 1 elseif e < -1 then return -1 end; return 0 end
function autoplay()
	local by = mem:read_u8(0xe022)
	local w = (tonumber(os.getenv("WW") or "0")) + ((fr // 90) % 3 - 1) * 0
	if mem:read_u8(0xe025) == 0xd8 and mem:read_u8(0xe035) == 8 then            -- the bat is there
		idle = 0
		local e = step(by + w - 8 - mem:read_u8(0xe026))
		if e ~= 0 then dial = (dial + tonumber(os.getenv("WD")) * e) & 255; put("dial1", dial) end
		if two then e = step(by - w - 8 - mem:read_u8(0xe036)); if e ~= 0 then dial2 = (dial2 + (tonumber(os.getenv("SG") or "1")) * e) & 255; put("dial2", dial2) end end
	else                                        -- coins, start, choice of field
		idle = idle + 1
		local t = idle % 600
		if t == 300 or t == 330 then put("sys", 0x1f) elseif t == 306 or t == 336 then put("sys", 0x3f)
		elseif t == 390 then put("sys", two and 0x3b or 0x37) elseif t == 396 then put("sys", 0x3f) end
	end
	if fr % 40 == 0 then put("btn", two and 0x35 or 0x3d) elseif fr % 40 == 5 then put("btn", 0x3f) end
end
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local pics, last = 0, nil
local zero = string.rep("\0", 16)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(mem:read_range(0xe000, 0xffff, 8), cpu.spaces.io:read_range(0, 0x1ff, 8), zero, mcu:read_range(0x10, 0x7f, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if play and fr >= auto0 then autoplay() end
	if fr >= frames then if play then play:close() end raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
