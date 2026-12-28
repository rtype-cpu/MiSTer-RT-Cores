-- MAME autoboot script: counts for a long run. FRAMES=n OUT=prefix [SCRIPT=file]; OUT.counts gets a line every 600 frames
-- starts: fetches at 0; taken: fetches at 38; lost: pictures without one; cmds: writes to port 3; reads of f800; nmi: fetches at 66
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", p1 = ":P1", p2 = ":P2"}
local script = {}
for line in io.lines(os.getenv("SCRIPT")) do
	local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
	if fr and tags[n] then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
end
local c = {m0 = 0, s0 = 0, irq = 0, cmd = 0, rd = 0, nmi = 0, lost = 0}
local fr, new, unread, last = 0, 0, false, 0
local f = io.open(out .. ".counts", "w")
local main, snd = manager.machine.devices[":maincpu"].spaces, manager.machine.devices[":audiocpu"].spaces
local function r(space, a, fn) return space:install_read_tap(a, a, "r" .. a, fn) end
TAPS = {
	r(main.program, 0, function() c.m0 = c.m0 + 1; f:write(string.format("event frame %d main-start\n", fr)) end),
	r(main.program, 0x38, function() c.irq = c.irq + 1; new = new + 1 end),
	r(snd.program, 0, function() c.s0 = c.s0 + 1; f:write(string.format("event frame %d sound-start\n", fr)) end),
	r(snd.program, 0x66, function() c.nmi = c.nmi + 1 end),
	r(snd.program, 0xf800, function() c.rd = c.rd + 1; unread = false end),
	main.io:install_write_tap(3, 3, "w3", function(o, d) if os.getenv("CMDS") then f:write(string.format("cmd %d %02x\n", fr, d)) end; c.cmd = c.cmd + 1; if unread then c.lost = c.lost + 1; f:write(string.format("event frame %d lost-cmd\n", fr)) end; unread = true end)}
emu.register_frame_done(function()
	if new == 0 then f:write(string.format("event frame %d no-irq\n", fr)) end; new = 0
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do for _, p in pairs(ports[tags[s[1]]].fields) do p:set_value((s[2] & p.mask) ~= (p.defvalue & p.mask) and 1 or 0) end end
	if fr % 600 == 0 or fr == frames then f:write(string.format("frame %d starts %d %d irq taken %d cmds %d lost %d reads %d nmi %d\n", fr, c.m0, c.s0, c.irq, c.cmd, c.lost, c.rd, c.nmi)) end
	if fr >= frames then f:close(); manager.machine:exit() end
end)
