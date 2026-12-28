-- per-frame record of the running game.
-- FRAMES OUT [SCRIPT] [DSW1 DSW2] [SNAP=n: only every n-th picture] [RAM=1]
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local snap = tonumber(os.getenv("SNAP") or "1")
local ports = manager.machine.ioport.ports
local tags = {p1 = ":P1", p2 = ":P2", dsw1 = ":DSW1", dsw2 = ":DSW2"}
local function set(name, value)
	local done = 0
	for b = 0, 7 do -- by mask: several switches have the name "Unknown"
		local f = ports[tags[name]]:field(1 << b)
		if f == nil or done & f.mask ~= 0 then
		elseif f.type_class == "dipswitch" then f.user_value = value & f.mask
		else f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
		if f then done = done | f.mask end
	end
end
for _, n in ipairs{"dsw1", "dsw2"} do local v = os.getenv(n:upper()); if v then set(n, tonumber(v)) end end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main, snd = manager.machine.devices[":maincpu"], manager.machine.devices[":audiocpu"]
local mp, sp, si = main.spaces.program, snd.spaces.program, snd.spaces.io
local function t() return manager.machine.time:as_ticks(16000000) end
TAPS = {
	mp:install_write_tap(0x53000, 0x53003, "reg", function(o, d) log:write(string.format("%d reg %x %02x\n", t(), o, d)) end),
	si:install_write_tap(0x100, 0x101, "ym", function(o, d) log:write(string.format("%d ym %x %02x\n", t(), o, d)) end),
}
if os.getenv("SVAR") then TAPS[#TAPS + 1] = sp:install_write_tap(0x44, 0x4f, "sv", function(o, d) log:write(string.format("%d sv %x %02x\n", t(), o, d)) end) TAPS[#TAPS + 1] = sp:install_read_tap(0x44, 0x4f, "sr", function(o, d) log:write(string.format("%d sr %x %02x\n", t(), o, d)) end) end
-- COUNT=1: accesses to RAM and registers by the main processor up to each NMI, counted at the vector (flags are pushed by then)
local n, busy = 0, false
if os.getenv("COUNT") then
	local trace = tonumber(os.getenv("TRACE") or "0")
	local tf = trace > 0 and io.open(out .. ".acc", "w")
	local function r(o, d) if not busy then if n < trace then tf:write(string.format("r %05x %02x\n", o, d)) end if o == 8 then log:write(string.format("%d nmi %d %x:%x\n", t(), n - 2, main.state["CS"].value, main.state["IP"].value)) end n = n + 1 end end
	local function w(o, d) if not busy then if n < trace then tf:write(string.format("w %05x %02x\n", o, d)) end n = n + 1 end end
	for _, a in ipairs{{0, 0x7fff}, {0x52000, 0x57fff}, {0x60000, 0x6ffff}} do
		TAPS[#TAPS + 1] = mp:install_read_tap(a[1], a[2], "cr", r); TAPS[#TAPS + 1] = mp:install_write_tap(a[1], a[2], "cw", w)
	end
end
if os.getenv("RAM") then rf = io.open(out .. ".ram", "wb") end
local raw = io.open(out .. ".raw", "wb")
local fr = 0
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	if snap > 0 and fr % snap == 0 then raw:write((screen:pixels())) end
	log:write(string.format("%d frame %d %x:%x\n", t(), fr, main.state["CS"] and main.state["CS"].value or 0, main.state["IP"] and main.state["IP"].value or 0))
	busy = true
	if rf then rf:write(mp:read_range(0, 0x7fff, 8), mp:read_range(0x52000, 0x521ff, 8), mp:read_range(0x54000, 0x567ff, 8), mp:read_range(0x60000, 0x6ffff, 8)) end
	busy = false
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); log:close(); if rf then rf:close() end; manager.machine:exit() end
end)
