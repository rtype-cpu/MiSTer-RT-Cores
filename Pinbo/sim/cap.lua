-- MAME autoboot script. Saves what the core is compared with.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] mame pinbo -autoboot_delay 0 -autoboot_script cap.lua
-- OUT.raw: every picture that differs from the one before (256 x 224, 32 bit, before rotation); OUT.idx: number of the picture of every frame
-- OUT.ram: main processor 0000-17ff at the end of every frame; OUT.log: sound commands and register writes "frame device address value"
-- script lines: "frame port value", port is p1, p2, dsw1, dsw2 or sys (coins, starts), as the program reads it
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {p1 = ":1804", p2 = ":1805", dsw1 = ":1806", dsw2 = ":1807", sys = ":1807"}
local function set(name, value)
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then if name:sub(1, 3) == "dsw" then f.user_value = value & f.mask end
		elseif name:sub(1, 3) ~= "dsw" then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
for _, n in ipairs({"dsw1", "dsw2"}) do local v = os.getenv(n:upper()); if v then set(n, tonumber(v)) end end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr and tags[n] then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local dev = manager.machine.devices

local log = io.open(out .. ".log", "w")
local fr, pics, last = 0, 0, nil
local main = dev[":maincpu"].spaces["program"]
TAP1 = main:install_write_tap(0x1800, 0x1803, "regs", function(o, d, m) log:write(string.format("%d main %02x %02x\n", fr, o & 3, d)) end)
local a = dev[":audiocpu"].spaces
if a["io"] then TAP2 = a["io"]:install_write_tap(0x00, 0xff, "io", function(o, d, m) log:write(string.format("%d snd %02x %02x\n", fr, o & 0xff, d)) end)
else TAP2 = a["program"]:install_write_tap(0xb000, 0xb003, "io", function(o, d, m) log:write(string.format("%d snd %02x %02x\n", fr, o & 3, d)) end) end
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local screen = manager.machine.screens:at(1)
SUB = emu.add_machine_frame_notifier(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	ram:write(main:read_range(0, 0x17ff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
