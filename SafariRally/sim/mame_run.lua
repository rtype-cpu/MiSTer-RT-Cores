-- MAME autoboot script: every picture and every bus write, in the format of tb.
--
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW=n] mame <set> -video none -autoboot_delay 0 -autoboot_script sim/mame_run.lua
--
-- OUT.pic has the pictures before rotation, 4 bits per pixel, through the
-- program PACK (pack.c). OUT.wr has the bus writes. The input script is the
-- one that tb reads, "frame name value" with the names
-- joy, dsw and p2390 (a byte of the work memory).
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local cpu = manager.machine.devices[":maincpu"]
local screen = manager.machine.screens:at(1)

-- joy bit to port bit: right, left, accelerate, start 1, start 2, coin
local bits = {[1] = 0x20, [2] = 0x40, [16] = 0x10, [32] = 0x02, [64] = 0x04, [128] = 0x01}
local poking = false
local function set(name, value)
	local a = name:match("^p(%x%x%x%x)$")
	if a then
		poking = true; cpu.spaces["program"]:write_u8(tonumber(a, 16), value); poking = false
	elseif name == "joy" then
		for j, p in pairs(bits) do
			for _, f in pairs(ports[":INPUTS"].fields) do
				if f.mask == p then f:set_value((value & j) ~= 0 and 1 or 0) end
			end
		end
	else
		for _, f in pairs(ports[":DSW"].fields) do
			if f.type_class == "dipswitch" then f.user_value = value & f.mask end
		end
	end
end

local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then
			script[tonumber(fr)] = script[tonumber(fr)] or {}
			table.insert(script[tonumber(fr)], {n, tonumber(v)})
		end
	end
end
set("dsw", tonumber(os.getenv("DSW") or "0"))
for _, s in ipairs(script[0] or {}) do set(s[1], s[2]) end

local wr = io.open(out .. ".wr", "wb")
local pack = string.pack
TAP = cpu.spaces["program"]:install_write_tap(0x0000, 0xffff, "log", function(o, d, m)
	if not poking then wr:write(pack("<I4I2BB", manager.machine.time:as_ticks(1500000), o, d, 0)) end
end)

local pic = io.popen((os.getenv("PACK") or "./pack") .. " > " .. out .. ".pic", "w")
local fr = 0
emu.register_frame_done(function()
	if fr >= frames then return end
	pic:write((screen:pixels()))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then pic:close(); wr:close(); manager.machine:exit() end
end)
