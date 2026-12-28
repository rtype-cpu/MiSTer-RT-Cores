-- capture.lua without the trace. At the pictures NA to NA+NC-1 the waiting loop starts afresh (a shift of less than 13
-- processor cycles), to see how much MAME differs from itself. Same environment as capture.lua.
local out    = os.getenv("OUT")
local frames = tonumber(os.getenv("FRAMES") or "3600")
local every  = tonumber(os.getenv("EVERY") or "20")
local play   = os.getenv("PLAY") == "1"
local area   = tonumber(os.getenv("AREA") or "0")
math.randomseed(tonumber(os.getenv("SEED") or "1"))
local m   = manager.machine
local cpu = m.devices[":maincpu"]
local sp  = cpu.spaces["program"]
local scr = m.screens[":screen"]
local f   = io.open(out .. "/trace.txt", "w")
local inp = io.open(out .. "/inputs.txt", "w")
local was = {}
local n   = 0
local function field(port, name) for k, v in pairs(m.ioport.ports[port].fields) do if k:find(name, 1, true) then return v end end error(name) end
local function log(a, d) if true then return end f:write(string.format("W %04x %02x %04x\n", a, d, cpu.state["PC"].value)) end
taps = {
	sp:install_write_tap(0x0000, 0x0fff, "blit", log),
	sp:install_write_tap(0xff80, 0xffbf, "io",   log),
	sp:install_write_tap(0xffc0, 0xffdf, "pal",  log),
	sp:install_read_tap (0xff66, 0xff66, "coll", function(a, d) f:write(string.format("R %02x %04x\n", d, cpu.state["PC"].value)) end),
}
local keys = {}
if play then
	for k, v in pairs({ left = "P1 Left", right = "P1 Right", up = "P1 Up", down = "P1 Down", b1 = "P1 Button 1", b2 = "P1 Button 2" }) do keys[k] = field(":IN1", v) end
	keys.coin = field(":IN0", "Coin 1"); keys.start = field(":IN0", "1 Player Start"); keys.start2 = field(":IN0", "2 Players Start")
	field(":DSW3", "Start Area").user_value = 0x1c - area * 4
	if os.getenv("COCKTAIL") == "1" then field(":DSW1", "Cabinet").user_value = 1 end
	if os.getenv("GOD") == "1" then field(":DSW3", "Invincib").user_value = 0 end
end
sub = emu.add_machine_frame_notifier(function()
	n = n + 1
	if n >= tonumber(os.getenv("NA") or "99999999") and n < tonumber(os.getenv("NA") or "0") + tonumber(os.getenv("NC") or "1") then local pc=cpu.state["PC"].value; if pc>=0x86a8 and pc<=0x86ac then cpu.state["PC"].value=0x86a8; print("NUDGE",n,string.format("%04x",pc)) else print("NO",n,string.format("%04x",pc)) end end
	if n % every == 0 and n >= tonumber(os.getenv("FROM") or "0") then
		local p = io.open(string.format("%s/%05d.bgra", out, n), "wb"); p:write((scr:pixels())); p:close()
	end
	if play then
		keys.start:set_value((n < 100 or (n > 400 and n % 200 < 10)) and 1 or 0)
		keys.coin:set_value((n > 300 and n % 200 >= 100 and n % 200 < 110) and 1 or 0)
		if n % 20 == 0 then
			local r = math.random(0, 8)
			keys.left:set_value((r % 3 == 1) and 1 or 0); keys.right:set_value((r % 3 == 2) and 1 or 0)
			keys.up:set_value((r // 3 == 1) and 1 or 0);  keys.down:set_value((r // 3 == 2) and 1 or 0)
		end
		if os.getenv("TWO") == "1" then      -- two players who never touch the stick, two coins, start 2 from picture 450 on
			keys.start:set_value(n < 100 and 1 or 0); keys.start2:set_value(n > 450 and n < 470 and 1 or 0)
			keys.coin:set_value((n > 300 and n < 430 and n % 60 < 10) and 1 or 0)
			for _, k in ipairs({ "left", "right", "up", "down" }) do keys[k]:set_value(0) end
		end
		keys.b1:set_value(n % 6 < 3 and 1 or 0); keys.b2:set_value(n % 300 == 0 and 1 or 0)
	end
	-- for tb: "frame name value"
	for _, k in ipairs({ "IN0", "IN1", "IN2", "DSW1", "DSW3" }) do
		local v = m.ioport.ports[":" .. k]:read()
		if v ~= was[k] then inp:write(string.format("%d %s 0x%02x\n", n, k:lower(), v)); was[k] = v end
	end
	if n >= frames then f:close(); inp:close(); m:exit() end
end)
