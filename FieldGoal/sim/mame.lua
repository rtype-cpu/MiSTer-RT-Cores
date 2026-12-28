-- MAME autoboot script: FRAMES=n OUT=prefix [SCRIPT=file] [EVERY=n]
-- OUT.raw.gz each picture that differs from the one before (256 x 240, 32 bit, not turned), OUT.idx its number per frame
-- OUT.ram.gz every EVERY frames 0000-03FF and 4000-5FFF; OUT.log writes to the registers and interrupt times
-- AUTO=offset: the control follows the ball, OUT.play gets its values as a script
-- script: "frame key value": coin start1 start2 tilt (1 = pressed), pad1 pad2 (1-254)
local frames, out, every = tonumber(os.getenv("FRAMES")), os.getenv("OUT"), tonumber(os.getenv("EVERY") or "4")
local m = manager.machine
local ports, sp = m.ioport.ports, m.devices[":maincpu"].spaces.program
local fld = {}
for t, p in pairs(ports) do for n, f in pairs(p.fields) do fld[t .. "/" .. n] = f end end
local function find(port, mask) for _, f in pairs(ports[port].fields) do if f.mask == mask then return f end end end
local key = {coin = find(":IN1", 2), start1 = find(":IN1", 4), start2 = find(":IN1", 8), tilt = find(":IN0", 128), pad1 = find(":PADDLE0", 255), pad2 = find(":PADDLE1", 255)}
local script = {}
if os.getenv("SCRIPT") then for line in io.lines(os.getenv("SCRIPT")) do
	local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%d+)")
	if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
end end
local log = io.open(out .. ".log", "w")
local cpu = m.devices[":maincpu"]
local function now() return m.time:as_ticks(1006500) end
local last = {}
TAPS = {}
local function tap(a, b, only) table.insert(TAPS, sp:install_write_tap(a, b, "w" .. a, function(o, d) if last[o] ~= d or not only then log:write(string.format("%d W %04x %02x\n", now(), o, d)); last[o] = d end end)) end
tap(0xf8, 0xff, true); tap(0x8000, 0x8002, true)
table.insert(TAPS, sp:install_read_tap(0xf8, 0xff, "ack", function(o, d) log:write(string.format("%d A %04x %02x\n", now(), o, 0)) end))
local pad = {128, 128}
table.insert(TAPS, sp:install_read_tap(0xf1, 0xf1, "pad", function(o, d) return pad[(last[0xfc] or 0) % 2 + 1] end))
local auto, play = tonumber(os.getenv("AUTO") or ""), io.open(out .. ".play", "w")
local raw, idx, ram = io.popen("gzip -1 > " .. out .. ".raw.gz", "w"), io.open(out .. ".idx", "w"), io.popen("gzip -1 > " .. out .. ".ram.gz", "w")
local fr, pics, lastp = 0, 0, nil
local screen = m.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= lastp then raw:write((p)); lastp = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d F %d\n", now(), fr))
	if fr % every == 0 then ram:write(sp:read_range(0, 0xef, 8)); ram:write(sp:read_range(0x100, 0x3ff, 8)); ram:write(sp:read_range(0x4000, 0x5fff, 8)) end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do
		if s[1] == "pad1" then pad[1] = s[2] elseif s[1] == "pad2" then pad[2] = s[2] else key[s[1]]:set_value(s[2]) end
	end
	if auto and fr % 2 == 0 then
		-- plays by itself: the control follows the ball, a little off centre so that the shots differ
		local y = last[0x8000] or 0
		local v = math.max(16, math.min(252, y + auto + (fr // 97) % 9 - 4))
		local k = (last[0xfc] or 0) % 2 + 1
		if y > 0 and v ~= pad[k] then pad[k] = v; play:write(string.format("%d pad%d %d\n", fr, k, v)) end
	end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); play:close(); m:exit() end
end)
