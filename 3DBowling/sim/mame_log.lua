-- MAME autoboot script: what the game does, for the comparison with the core.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] mame bowl3d -autoboot_delay 0 -autoboot_script sim/mame_log.lua
-- OUT.raw  every picture that differs from the one before, 256 x 224 bytes, 1 = lit
-- OUT.idx  one line per picture: its number in OUT.raw
-- OUT.log  time (ticks of 5 MHz), kind, address, value. Kinds: w write, r read, f picture done
-- OUT.vlog every write to 0d00-0d0f and 1c00-1fff: time, address, value, PC (for sim/beam.cpp)
-- OUT.ram  per picture 0e00-0eff and 1c00-1fff
-- script   "picture port value": p1, p2 (bits of 0c00, 0c01, 1 = pressed), coin, dsw (as the program reads it)
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local m = manager.machine
local ports, mem = m.ioport.ports, m.devices[":maincpu"].spaces["program"]
local tags = {p1 = ":INPUTS1", p2 = ":INPUTS2", coin = ":FAKE", dsw = ":DSW"}
local function set(name, value)
	for b = 0, 7 do
		local f = ports[tags[name]]:field(1 << b)
		if f then
			if name == "dsw" then f.user_value = value & f.mask
			elseif name ~= "coin" or b == 0 then f:set_value((value >> b) & 1) end
		end
	end
end
if os.getenv("DSW") then set("dsw", tonumber(os.getenv("DSW"))) end
local script = {}
if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do
	local fr, n, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
	if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
end end
local log = io.open(out .. ".log", "w")
local function line(k, o, d) log:write(string.format("%d %s %04x %02x\n", m.time:as_ticks(5000000), k, o, d)) end
local vlog, cpu = io.open(out .. ".vlog", "w"), m.devices[":maincpu"]
local function beam(o, d) vlog:write(string.format("%d %04x %02x %04x\n", m.time:as_ticks(5000000), o, d, cpu.state["PC"].value)) end
TAPS = {mem:install_write_tap(0x1c00, 0x1fff, "w3", function(o, d) beam(o, d) end),
	mem:install_write_tap(0x0d00, 0x0d0f, "w4", function(o, d) beam(o, d) end),
	mem:install_write_tap(0x0c00, 0x0c03, "w1", function(o, d) line("w", o, d) end),
	mem:install_write_tap(0x0d00, 0x0d0f, "w2", function(o, d) line("w", o, d) end),
	mem:install_read_tap(0x0c00, 0x0c03, "r1", function(o, d) line("r", o, d) end)}
local scr = m.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
local done = false
local function step()
	if done then return end
	local p = scr:pixels()
	if p ~= last then
		local t = {}
		for i = 1, #p, 4096 do t[#t + 1] = p:sub(i, i + 4095):gsub("(.)...", function(c) return c == "\0" and "\0" or "\1" end) end
		raw:write(table.concat(t)); last = p; pics = pics + 1
	end
	idx:write(pics - 1, "\n"); line("f", fr, 0)
	ram:write(mem:read_range(0x0e00, 0x0eff, 8), mem:read_range(0x1c00, 0x1fff, 8))
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	fr = fr + 1
	if fr >= frames then done = true; for _, f in ipairs({raw, idx, ram, log, vlog}) do f:close() end; m:exit() end
end
SUB = emu.add_machine_frame_notifier(function()
	local ok, e = pcall(step)
	if not ok then print("SCRIPT ERROR " .. tostring(e)); done = true; m:exit() end
end)
