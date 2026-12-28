-- SNAPS: every n frames the pictures of all four stations as raw files; SCRIPT: "<frame> <btn hex32> <stick hex32>" as in tb.cpp
local out, every, from = os.getenv("OUT"), tonumber(os.getenv("SNAPS") or "0"), tonumber(os.getenv("FROM") or "0")
local names = {"hawk", "falcon", "eagle", "condor"}
local ev, ei, fr = {}, 1, 0
if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do
	local f, b, s, d = l:match("^(%d+)%s+(%x+)%s+(%x+)%s*(%x*)")
	if f then ev[#ev+1] = {tonumber(f), tonumber(b, 16), tonumber(s, 16), tonumber(d ~= '' and d or 'zz', 16)} end end end
local dsw = os.getenv("DSW") and tonumber(os.getenv("DSW"), 16)
local ports = manager.machine.ioport.ports
local function setbits(tag, val) for _, f in pairs(ports[tag].fields) do f:set_value((val & f.mask) ~= 0 and 1 or 0) end end
local code = {[0]=0, [1]=1, [2]=2, [7]=3, [0xd]=4, [9]=5, [8]=6}
if dsw then for _, f in pairs(ports[":DSW"].fields) do if f.type_class == "dipswitch" then f.user_value = dsw & f.mask end end end
local lastb = 0
local evf = io.open(out .. '/events.txt', 'w')
sub = emu.add_machine_frame_notifier(function()
	fr = fr + 1
	while ev[ei] and ev[ei][1] <= fr do
		local e = ev[ei]; ei = ei + 1
		-- set here, a stick counts at once, a button or switch when MAME reads its ports, one frame (260 lines of 15.625 kHz) later
		local now, tail = manager.machine.time.seconds + manager.machine.time.attoseconds / 1e18, e[4] and string.format(' %x', e[4]) or ''
		evf:write(string.format('%.6f %x %x\n%.6f %x %x%s\n', now, lastb, e[3], now + 0.01664, e[2], e[3], tail)); lastb = e[2]; evf:flush()
		if e[4] then for _, f in pairs(ports[":DSW"].fields) do
			if f.type_class == "dipswitch" then f.user_value = e[4] & f.mask else f:set_value((e[4] & f.mask) ~= 0 and 1 or 0) end end end
		for p = 0, 3 do
			setbits(":general" .. p, (e[2] >> (8*p)) & 0xff)
			for _, f in pairs(ports[":stickx" .. p].fields) do f:set_value((code[(e[3] >> (8*p)) & 15] or 3) * 16 + 8) end
			for _, f in pairs(ports[":sticky" .. p].fields) do f:set_value((code[(e[3] >> (8*p+4)) & 15] or 3) * 16 + 8) end
		end
	end
	if every > 0 and fr >= from and fr % every == 0 then
		for i, n in ipairs(names) do if not os.getenv('ONLY') or os.getenv('ONLY') == n then
			local s = manager.machine.screens[":" .. n]
			local px, w, h = s:pixels()
			local f = io.open(string.format("%s/%s%05d_%dx%d.raw", out, n, fr, w, h), "wb"); f:write(px); f:close()
		end end
	end
end)

if os.getenv("RNG") then
	local rf = io.open(out .. '/rng.txt', 'w'); taps = {}
	for _, a in ipairs({0xff8652, 0xfffff2, 0xfffff4, 0xff8626, 0xff801a, 0xff801c, 0xff801e, 0xff8020, 0xff8022, 0xff8024, 0xff8026, 0xff8028}) do
		taps[#taps+1] = manager.machine.devices[":maincpu"].spaces["program"]:install_write_tap(a, a+1, "rng" .. a, function(o, d, m)
			rf:write(string.format('%.6f R %04x %04x\n', manager.machine.time.seconds + manager.machine.time.attoseconds / 1e18, a & 0xffff, d)) end)
	end
	local old, n9 = {}, os.getenv("RALL")
	if n9 then taps[#taps+1] = manager.machine.devices[":maincpu"].spaces["program"]:install_read_tap(0x800008, 0x800009, "all", function(o, d, m)
		rf:write(string.format('%.6f A\n', manager.machine.time.seconds + manager.machine.time.attoseconds / 1e18)) end) end
	taps[#taps+1] = manager.machine.devices[":maincpu"].spaces["program"]:install_read_tap(0x800008, 0x800017, "inp", function(o, d, m)
		if (m & 0xff) ~= 0 and old[o] ~= d & 0xff then old[o] = d & 0xff; rf:write(string.format('%.6f I %02x %02x\n', manager.machine.time.seconds + manager.machine.time.attoseconds / 1e18, o & 0xff, d & 0xff)) end end)
end
