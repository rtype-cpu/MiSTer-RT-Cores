-- plays by random inputs, keeps the submarines at 5 and writes the inputs to OUT.play (form of the play scripts)
--   SEED=n FRAMES=n OUT=prefix UP=weight ... mame sub -autoboot_script sim/explore.lua
-- OUT.way: frame, b028 (place), submarines, score, whenever the first two change
local N, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT"); math.randomseed(tonumber(os.getenv("SEED") or 1))
local ports, m = manager.machine.ioport.ports, manager.machine.devices[":maincpu"].spaces.program
local W = {}; for w in (os.getenv("W") or "3 2 2 3"):gmatch("%d+") do W[#W + 1] = tonumber(w) end   -- ahead, ahead and up, ahead and down, stay
local play, way = io.open(out .. ".play", "w"), io.open(out .. ".way", "w")
local sys, last = 0xc0, 0xc0; local fr, dir, until_, k, old = 0, 0, 0, 0, ""
local function put(v)
	if v == last then return end
	last = v; play:write(string.format("%d sys 0x%02x\n", fr, v))
	for _, f in pairs(ports[":SYSTEM"].fields) do f:set_value((v & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end
end
local function start(on)
	play:write(string.format("%d in0 0x%02x\n", fr, on and 0x80 or 0))
	for _, f in pairs(ports[":IN0"].fields) do if f.mask == 0x80 then f:set_value(on and 1 or 0) end end
end
emu.register_frame_done(function()
	fr = fr + 1
	if fr == 90 then put(0x80) elseif fr == 96 then put(0xc0) elseif fr == 110 then start(true) elseif fr == 116 then start(false)
	elseif fr > 140 then
		if fr >= until_ then
			local r = math.random(W[1] + W[2] + W[3] + W[4]); dir = r <= W[1] and 2 or r <= W[1] + W[2] and 10 or r <= W[1] + W[2] + W[3] and 6 or 0
			until_ = fr + math.random(8, 50)
		end
		put(0xc0 | dir | (fr % 16 < 8 and 0x30 or 0))
		if fr % 60 == 0 then m:write_u8(0xb029, 5); play:write(fr, " lives 5\n") end
	end
	local s = ""; for i = 0, 5 do s = s .. (m:read_u8(0xb720 + i) & 15) end
	local w = string.format("%02x %02x %02x", m:read_u8(0xb028), m:read_u8(0xb02d), m:read_u8(0xb029))
	if w ~= old then old = w; way:write(fr, " ", w, " ", s, "\n") end
	if fr >= N then play:close(); way:close(); manager.machine:exit() end
end)
