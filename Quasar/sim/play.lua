-- Presses buttons in MAME. PLAY="kind:frames" chooses what; the same list is in tb0.cpp's file format.
-- env PLAYFILE: lines "first last port mask" (port IN0, IN1, DSW0 or DSW1; mask in hex; DSW lines: value instead of last)
local ports, ev, n = nil, {}, 0
for l in io.lines(os.getenv("PLAYFILE")) do
	local a, b, p, m = l:match("^(%d+)%s+(%d+)%s+(%S+)%s+(%x+)")
	if a then ev[#ev + 1] = { tonumber(a), tonumber(b), p, tonumber(m, 16) } end
end
local fields = {}
local function setup()
	ports = manager.machine.ioport.ports
	for _, e in ipairs(ev) do
		if e[3]:sub(1, 3) == "DSW" then
			for _, f in pairs(ports[":" .. e[3]].fields) do if f.mask == e[4] then f.user_value = e[2] end end
		end
	end
end
sub = emu.add_machine_frame_notifier(function()
	if not ports then setup() end
	n = n + 1
	local on = {}
	for _, e in ipairs(ev) do if e[3]:sub(1, 2) == "IN" then
		local k = e[3] .. e[4]; on[k] = on[k] or { e[3], e[4], 0 }
		if n >= e[1] and n < e[2] then on[k][3] = 1 end
	end end
	for _, o in pairs(on) do for _, f in pairs(ports[":" .. o[1]].fields) do if f.mask == o[2] then f:set_value(o[3]) end end end
end)
