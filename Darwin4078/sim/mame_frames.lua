-- MAME autoboot script: saves the picture and memory of every frame and the writes of the programs.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW1=n] [DSW2=n] [FLIP=1] mame darwin -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (32 bit, before rotation), OUT.siz: its width and height
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in processor clocks, kind, address, value" of the watched writes
-- OUT.ram: per frame 0000-00ff and 1000-1fff
-- script lines: "frame port value", port is p1, p2, coin (bits 5-7 of 0803), value as the program reads it,
-- or a hex address of the work memory (to set up a test)
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local mem, snd = manager.machine.devices[":maincpu"].spaces.program, manager.machine.devices[":audiocpu"].spaces.program
local tags = {p1 = ":P1", p2 = ":P2", coin = ":DSW2_COIN", dsw1 = ":DSW1", dsw2 = ":DSW2_COIN", flip = ":FLIP"}
local function set(name, value)
	if not tags[name] then mem:write_u8(tonumber(name, 16), value) return end
	if not ports[tags[name]] then return end
	local dip = name:match("^dsw") or name == "flip"
	for _, f in pairs(ports[tags[name]].fields) do
		if f.type_class == "dipswitch" then if dip then f.user_value = value & f.mask end
		elseif not dip then f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
	end
end
if os.getenv("DSW1") then set("dsw1", tonumber(os.getenv("DSW1"))) end
if os.getenv("DSW2") then set("dsw2", tonumber(os.getenv("DSW2"))) end
if os.getenv("FLIP") then for _, f in pairs(ports[":FLIP"].fields) do f.user_value = f.defvalue ~ f.mask end end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local function now() return manager.machine.time:as_ticks(1500000) end
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m) log:write(string.format("%d %s %04x %02x\n", now(), kind, o & 0xffff, d & 0xff)) end)
end
TAPS = {tap(mem, 0x0800, 0x0803, "reg"), tap(snd, 0x2000, 0x2001, "opl"), tap(snd, 0x6000, 0x6001, "ym")}
local screen = manager.machine.screens:at(1)
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
emu.register_frame_done(function()
	if fr >= frames then return end
	local p, w, h = screen:pixels()
	if fr == 0 then local s = io.open(out .. ".siz", "w"); s:write(w, " ", h, "\n"); s:close() end
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", now(), fr))
	ram:write(mem:read_range(0x0000, 0x00ff, 8), mem:read_range(0x1000, 0x1fff, 8))
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); manager.machine:exit() end
end)
