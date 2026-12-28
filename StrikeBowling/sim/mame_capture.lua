-- MAME autoboot script: writes the pictures and the write log of a run in the form that tb writes them.
--
--   FRAMES=n OUT=prefix [SCRIPT=file] [INPUTS="dsw1=0 ..."] mame sbowling -video none -autoboot_delay 0 -autoboot_script sim/mame_capture.lua
--
-- OUT.raw holds each picture that differs from the one before (240 x 224, RGB), OUT.idx one line per frame with
-- the number of its picture, OUT.log the writes as "cpu clock, address, value".
-- NOFLIP=1 keeps MAME's picture upright in player 2's turn, for compare.py turn=1.
-- A change of the script takes effect when the program chooses the ball's second direction (port 4 bit 1), which
-- it does once per picture in the interrupt. So the program sees it at the same place in MAME and in tb.
-- The inputs are those of tb. They are put in place of what the program reads from the ports.
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local inp = {in0 = 0, in1 = 0, dsw0 = 0, dsw1 = 1, x = 0, y = 0}
for k, v in (os.getenv("INPUTS") or ""):gmatch("(%w+)=(%w+)") do inp[k] = tonumber(v) end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then script[tonumber(fr)] = script[tonumber(fr)] or {}; table.insert(script[tonumber(fr)], {n, tonumber(v)}) end
	end
end
local cpu = manager.machine.devices[":maincpu"]
local prog, ports = cpu.spaces["program"], cpu.spaces["io"]
local log, vram, sys, pending = io.open(out .. ".log", "w"), {}, 0, {}
local function put(a, d) log:write(string.format("%d %04x %02x\n", manager.machine.time:as_ticks(1996800), a, d)) end
TAPS = {
	ports:install_write_tap(1, 7, "pw", function(o, d)
		if o == 4 then
			sys = d
			if d & 2 ~= 0 then for k, v in pairs(pending) do inp[k] = v; pending[k] = nil end end
		end
		put(o, d)
		if o == 4 and os.getenv("NOFLIP") then return d & 0xf7 end
	end),
	prog:install_write_tap(0xf800, 0xf801, "ay", function(o, d) put(o, d) end),
	prog:install_write_tap(0x8000, 0xbfff, "vr", function(o, d) if (vram[o] or 0) ~= d then vram[o] = d; put(o, d) end end),
	ports:install_read_tap(0, 5, "pr", function(o, d)
		if o == 0 then return inp.in0 elseif o == 1 then return (sys & 2) ~= 0 and inp.y or inp.x
		elseif o == 3 then return inp.in1 elseif o == 4 then return inp.dsw0 elseif o == 5 then return inp.dsw1 end
	end)
}
local raw, idx = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write((p:gsub("(.)(.)(.).", "%3%2%1"))); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do pending[s[1]] = s[2] end
	if fr >= frames then raw:close(); idx:close(); log:close(); manager.machine:exit() end
end)
