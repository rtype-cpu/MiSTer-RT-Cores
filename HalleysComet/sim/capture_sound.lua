-- Records the sound commands with their time, and what the sound program writes to the YM2149s. OUT, FRAMES, PLAY=1
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES") or "1500")
local m = manager.machine
local f, g = io.open(out .. "/commands.txt", "w"), io.open(out .. "/ay.txt", "w")
local n = 0
local function clocks() return math.floor(m.time:as_double() * 39936000) end
taps = {
	m.devices[":maincpu"].spaces["program"]:install_write_tap(0xff8a, 0xff8a, "cmd", function(a, d) f:write(string.format("%d ff8a %02x\n", clocks(), d)) end),
	m.devices[":audiocpu"].spaces["program"]:install_write_tap(0x4800, 0x4805, "ay", function(a, d) g:write(string.format("%d %04x %02x\n", clocks(), a, d)) end),
}
local function field(port, name) for k, v in pairs(m.ioport.ports[port].fields) do if k:find(name, 1, true) then return v end end error(name) end
local coin, start, fire, up = field(":IN0", "Coin 1"), field(":IN0", "1 Player Start"), field(":IN1", "P1 Button 1"), field(":IN1", "P1 Up")
sub = emu.add_machine_frame_notifier(function()
	n = n + 1
	if os.getenv("PLAY") == "1" then
		coin:set_value((n % 200 >= 100 and n % 200 < 108) and 1 or 0)
		start:set_value((n > 300 and n % 200 >= 150 and n % 200 < 158) and 1 or 0)
		fire:set_value(n % 6 < 3 and 1 or 0)
	end
	if n >= frames then f:close(); g:close(); m:exit() end
end)
