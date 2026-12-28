-- Plays by itself and tells when a drawing command is used that the recordings do not have. OUT, FRAMES, AREA
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local scr = m.screens[":screen"]
local sp = m.devices[":maincpu"].spaces["program"]
local f = io.open(out .. "/found.txt", "w")
local n, count, slot = 0, {}, {}
math.randomseed(tonumber(os.getenv("SEED") or "1"))
taps = { sp:install_write_tap(0, 0xfff, "b", function(a, d)
	slot[a] = d
	if a % 32 == 16 then
		local s7, s6, s5 = slot[a + 7] or 0, slot[a + 6] or 0, slot[a + 5] or 0
		local k = string.format("cmd %x%s plane %d mode %02x opt %02x", s7 % 16, (s7 // 16) % 2 == 1 and " bg" or "", s7 // 128, s5 & 0x85, (s7 & 0x10) ~= 0 and s6 & 0x7f or 0)
		if not count[k] then f:write(string.format("%d %s\n", n, k)); f:flush() end
		count[k] = (count[k] or 0) + 1
	end
end) }
local function field(port, name) for k, v in pairs(m.ioport.ports[port].fields) do if k:find(name, 1, true) then return v end end error(name) end
local k = {}
for a, b in pairs({ left = "P1 Left", right = "P1 Right", up = "P1 Up", down = "P1 Down", b1 = "P1 Button 1", b2 = "P1 Button 2" }) do k[a] = field(":IN1", b) end
local coin, start = field(":IN0", "Coin 1"), field(":IN0", "1 Player Start")
field(":DSW3", "Start Area").user_value = 0x1c - tonumber(os.getenv("AREA") or "0") * 4
field(":DSW3", "Invincib").user_value = 0
sub = emu.add_machine_frame_notifier(function()
	n = n + 1
	start:set_value((n < 100 or (n > 400 and n % 1000 < 10)) and 1 or 0)
	coin:set_value((n > 300 and n < 310) and 1 or 0)
	if n % 20 == 0 then
		local r = math.random(0, 8)
		k.left:set_value(r % 3 == 1 and 1 or 0); k.right:set_value(r % 3 == 2 and 1 or 0)
		k.up:set_value(r // 3 == 1 and 1 or 0); k.down:set_value(r // 3 == 2 and 1 or 0)
	end
	k.b1:set_value(n % 6 < 3 and 1 or 0)
	if n % 500 == 0 then local p = io.open(string.format("%s/%05d.bgra", out, n), "wb"); p:write((scr:pixels())); p:close() end
	if n >= frames then for a, b in pairs(count) do f:write(string.format("total %s: %d\n", a, b)) end f:close(); m:exit() end
end)
