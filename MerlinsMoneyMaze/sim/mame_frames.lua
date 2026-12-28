-- MAME autoboot script: saves the picture and memory of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [IN0..IN4=n] mame merlinmm -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw each picture that differs from the one before (256 x 224, 32 bit, before rotation), OUT.idx its number for every frame,
-- OUT.log "time in processor clocks, kind, address, value", OUT.ram per frame 5000-57ff, 8000-87ff, 9000-97ff
-- RECORD=file: "frame solve 1" in the script lets a path finder play from then on, and every input is written to this file
-- script lines: "frame in0..in4 value" (as the program reads it) or "frame address value" (memory)
-- NVIN=file: the 2 KB of a saved battery RAM are put into the memory and the machine is reset before the first frame counts
if os.getenv("NVIN") and not NV_DONE then
	NV_DONE = true
	local n = 0
	emu.register_frame_done(function()
		n = n + 1
		if n ~= 3 then return end
		local d, mem = io.open(os.getenv("NVIN"), "rb"):read(2048), manager.machine.devices[":maincpu"].spaces.program
		for i = 1, 2048 do mem:write_u8(0x4fff + i, d:byte(i)) end
		manager.machine:soft_reset()
	end)
	return
end
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local mem = manager.machine.devices[":maincpu"].spaces.program
local function set(name, value)
	if not name:match("^in%d$") then mem:write_u8(tonumber(name, 16), value) return end
	for b = 0, 7 do                                       -- by mask: several fields have the same name
		local f = ports[":" .. name:upper()]:field(1 << b)
		if f.type_class == "dipswitch" then f.user_value = value & f.mask
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
for i = 0, 4 do local v = os.getenv("IN" .. i); if v then set("in" .. i, tonumber(v)) end end
local script = {}
if os.getenv("SCRIPT") then for line in io.lines(os.getenv("SCRIPT")) do
	local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
	if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
end end
local rec = os.getenv("RECORD") and io.open(os.getenv("RECORD"), "w")
local solve, last_dir = 0, 0xff
local moves = {{0, -1, 1, 0xdf}, {0, 1, 4, 0xf7}, {1, 0, 2, 0xbf}, {-1, 0, 8, 0x7f}}   -- column, row, wall bit, IN1
local function path_step()                                -- the next move on the shortest way to the exit
	local c0, r0 = mem:read_u8(0x96df), mem:read_u8(0x96e0)
	if mem:read_u8(0x96c2) == 0 or (c0 == 0x15 and r0 == 0x1a) then return 0xff end
	local seen, q, i = {[0x15 + 0x1a * 32] = 0xff}, {{0x15, 0x1a}}, 1
	while q[i] do                                         -- backwards from the exit
		local c, r = q[i][1], q[i][2]
		if c == c0 and r == r0 then return seen[c + r * 32] end
		for _, m in ipairs(moves) do
			local a, b = c - m[1], r - m[2]
			if a >= 0 and a < 22 and b >= 0 and b < 27 and not seen[a + b * 32] and mem:read_u8(0x93a3 + b - a * 32) & m[3] == 0 then seen[a + b * 32] = m[4]; q[#q + 1] = {a, b} end
		end
		i = i + 1
	end
	return 0xff
end
local log = io.open(out .. ".log", "w")
local function now() return manager.machine.time:as_ticks(3072000) end
TAPS = {mem:install_write_tap(0xa400, 0xa400, "psg", function(o, d, m) log:write(string.format("%d psg %04x %02x\n", now(), o, d & 0xff)) end)}
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n"); log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(mem:read_range(0x5000, 0x57ff, 8), mem:read_range(0x8000, 0x87ff, 8), mem:read_range(0x9000, 0x97ff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do
		if s[1] == "solve" then solve = s[2] else set(s[1], s[2]); if rec then rec:write(string.format("%d %s 0x%02x\n", fr, s[1], s[2])) end end
	end
	if solve == 1 or last_dir ~= 0xff then
		local d = solve == 1 and path_step() or 0xff
		if d ~= last_dir then set("in1", d); rec:write(string.format("%d in1 0x%02x\n", fr, d)); last_dir = d end
	end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); if rec then rec:close() end; manager.machine:exit() end
end)
