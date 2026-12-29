-- MAME autoboot script: records a reference run of Birdie King 1, 2 or 3.
--
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSWA=n] [DSWB=n] [DSWC=n] [SOLO=n] mame <set> -video none -autoboot_delay 0 \
--      -autoboot_script sim/mame_capture.lua
--
-- OUT.state.gz  per frame: video RAM (2048 bytes), then the last byte written to ports 00-0F
-- OUT.pix.gz    per frame: picture, 256 x 224, 32 bit, as MAME drew it from that state
-- OUT.log       every port write and collision read "clock kind address value", main CPU clocks
-- OUT.snd       every write to the sound chips, DAC port included, sound CPU clocks
--
-- SOLO=0-5: only channel A, B, C of sound chip 1 or 2 is heard, and no DAC.
--
-- Script lines are "frame name value"; names: in0 in1 (bits pressed), x0 y0 x1 y1 (trackball counts).
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local m = manager.machine
local ports = m.ioport.ports
local game = m.system.name

local function setport(tag, value, xor)
	for _, f in pairs(ports[tag].fields) do
		if f.is_analog then f:set_value(value)
		else f:set_value((value & f.mask) ~= 0 and 1 or 0) end
	end
end
local names = {in0 = ":IN0", in1 = ":IN1", x0 = ":TRACK0_X", y0 = ":TRACK0_Y", x1 = ":TRACK1_X", y1 = ":TRACK1_Y"}

for _, n in ipairs({"DSWA", "DSWB", "DSWC"}) do
	local v = tonumber(os.getenv(n) or "")
	if v then for _, f in pairs(ports[":" .. n].fields) do f.user_value = v & f.mask end end
end

local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then
			fr = tonumber(fr)
			script[fr] = script[fr] or {}
			table.insert(script[fr], {n, tonumber(v)})
		end
	end
end

local log, snd = io.open(out .. ".log", "w"), io.open(out .. ".snd", "w")
local state = io.popen("gzip -1 > " .. out .. ".state.gz", "w")
local pix = io.popen("gzip -1 > " .. out .. ".pix.gz", "w")
local main, sub = m.devices[":main_cpu"], m.devices[":audiocpu"]
local mem = main.spaces["program"]
local reg = {}
for i = 0, 15 do reg[i] = 0 end
local solo, ad = tonumber(os.getenv("SOLO") or ""), {[0] = 0, 0}
local function t() return m.time:as_ticks(3000000) end

TAPS = {
	main.spaces["io"]:install_write_tap(0x00, 0xff, "w", function(o, d, k)
		o = o & 0xff
		if o < 16 then reg[o] = d end
		if o ~= 7 then log:write(string.format("%d W %02x %02x\n", t(), o, d)) end
	end),
	main.spaces["io"]:install_read_tap(0x07, 0x1f, "r", function(o, d, k)
		log:write(string.format("%d R %02x %02x\n", t(), o & 0xff, d))
	end),
	sub.spaces["program"]:install_write_tap(0x4400, 0x4403, "s", function(o, d, k)
		snd:write(string.format("%d %04x %02x\n", t(), o, d))
		local c = (o >> 1) & 1
		if o & 1 == 0 then ad[c] = d
		elseif solo and ((ad[c] >= 8 and ad[c] <= 10 and c * 3 + ad[c] - 8 ~= solo) or (c == 1 and ad[c] == 14)) then return 0 end
	end),
}
if game == "bking3" then
	TAPS[4] = main.spaces["io"]:install_read_tap(0x2f, 0x2f, "m", function(o, d, k)
		log:write(string.format("%d R 2f %02x\n", t(), d))
	end)
end

local fr = 0
local screen = m.screens:at(1)
SUB = emu.add_machine_frame_notifier(function()
	if fr >= frames then return end
	pix:write((screen:pixels()))
	state:write(mem:read_range(0x9000, 0x97ff, 8))
	local r = {}
	for i = 0, 15 do r[i + 1] = string.char(reg[i]) end
	state:write(table.concat(r))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do setport(names[s[1]], s[2]) end
	if fr >= frames then pix:close(); state:close(); log:close(); snd:close(); m:exit() end
end)
