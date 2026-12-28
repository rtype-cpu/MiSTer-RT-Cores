-- MAME autoboot script: pictures (to PIPE, 32 bit), and the writes of the program, in the same form as tb.cpp
--   FRAMES=n OUT=prefix [PIPE=file] [SCRIPT=file] [DSW=n] [EMPTY=1] [RAMFILL=1]
local m = manager.machine
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local cpu, screen = m.devices[":maincpu"], m.screens[":screen"]
local sp = cpu.spaces["program"]
local names = {coin = {":IN0", 4}, service = {":IN0", 1}, test = {":IN0", 2}, b1 = {":IN1", 0x10}, b2 = {":IN1", 0x20}, b3 = {":IN1", 8}}
local function set(name, v)
	if name == "dsw" then for _, f in pairs(m.ioport.ports[":IN0"].fields) do if f.type_class == "dipswitch" then f.user_value = v & f.mask end end return end
	local n = names[name]; if not n then return end
	for _, f in pairs(m.ioport.ports[n[1]].fields) do if f.mask == n[2] then f:set_value(v) end end
end
if os.getenv("DSW") then set("dsw", tonumber(os.getenv("DSW"))) end
local script = {}
if os.getenv("SCRIPT") then for line in io.lines(os.getenv("SCRIPT")) do local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)"); if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end end end
local log = io.open(out .. ".log", "w"); local pipe = os.getenv("PIPE") and io.open(os.getenv("PIPE"), "wb")
local function w(...) log:write(string.format("%.4f ", m.time:as_double() * 1000), string.format(...), "\n") end
local g, ctl = {}, 0; for i = 0, 7 do g[i] = 0 end
T1 = sp:install_write_tap(0x04700000, 0x0470007f, "b", function(o, d) local i = o >> 4 & 7; g[i] = d; if i == 7 then w("blit %x %x %x %x %x %x", g[1], g[2], g[3], g[5], g[6], g[7]) end end)
T2 = sp:install_write_tap(0x04000000, 0x0400001f, "o", function(o, d) w("oki%d %02x", (o & 0x10) ~= 0 and 2 or 1, d & 255) end)
T3 = sp:install_write_tap(0x04100000, 0x0410001f, "p", function(o, d) if o & 0x10 == 0 then w("oki3 %02x", d & 255) else if d & 255 ~= ctl then w("ctl %02x", d & 255) end; ctl = d & 255 end end)
if os.getenv("RAMFILL") then local k = tonumber(os.getenv("RAMFILL")); for i = 0, 0x3ffff do sp:write_u16(i << 4, k == 1 and 0xffff or (i * 40503 >> 3) & 0xffff) end; w("ramfill %x at pc %x", sp:read_u16(0x100), cpu.state["PC"].value) end
local fr = 0
emu.register_frame_done(function()
	if fr >= frames then return end
	if pipe then pipe:write((screen:pixels())) end
	w("frame %d", fr); fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then log:close(); if pipe then pipe:close() end; m:exit() end
end)
