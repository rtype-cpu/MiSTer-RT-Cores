-- looks for button presses that clear a stage: tries random moves from a saved state, goes on from the best
local out, seed, F0 = os.getenv("OUT"), tonumber(os.getenv("SEED")), tonumber(os.getenv("F0"))
local L, N, LAST = tonumber(os.getenv("L") or 150), tonumber(os.getenv("N") or 60), tonumber(os.getenv("LAST") or 9000)
math.randomseed(seed)
local m = manager.machine
local tags = {sys = ":SYSTEM", p1 = ":P1", p2 = ":P2"}
local function set(name, value) for _, f in pairs(m.ioport.ports[tags[name]].fields) do f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0) end end
local script = {}
for line in io.lines(os.getenv("SCRIPT")) do local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)"); fr = tonumber(fr)
	if fr <= F0 or n == "sys" then script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end end
local mem = m.devices[":maincpu"].spaces.program
local function r8(a) return mem:read_u8(a) end
local function boss() for b = 0xf400, 0xf7c0, 0x40 do if r8(b) & 1 == 1 and r8(b + 9) & 8 == 8 then return r8(b + 0x16) | r8(b + 0x17) << 8 end end end
local A, ev, best, bestev, trial, state, all, seen, gone, cont = F0, {}, nil, nil, 0, "run", {}, false, 0, 0
local dirs = {0x10, 0x20, 0x10, 0x20, 0x40, 0x80, 0x90, 0xA0, 0x90, 0xA0, 0x50, 0x60, 0}
local fire = {8, 0, 8, 4, 0, 12}
local function plan(a)
	local e, f, t = {}, a + 2, a + L
	while f < t - 1 do local d, n = dirs[math.random(#dirs)], math.random(6, 45); local x = math.min(t - 1, f + n)
		while f < x do e[f] = 0xff ~ (d | fire[math.random(#fire)]); f = f + 4 end end
	e[t] = 0xff; return e
end
local function score() local h = boss(); return -100 * r8(0xf05f) - (h or (r8(0xf05f) == 0 and 0 or 60)) + 4 * r8(0xf88d) + math.random() end
local function finish(msg)
	print("BOT", msg); local o = io.open(out .. ".add", "w"); for _, e in ipairs(all) do o:write(e[1], " p1 ", e[2], "\n") end; o:close(); m:exit(); state = "end" end
emu.register_frame_done(function()
	local f = math.floor(m.time:as_double() * 60 + 0.5)
	if state == "end" then return end
	for _, s in ipairs(script[f] or {}) do set(s[1], s[2]) end
	if state == "run" then
		if f == F0 then set("p1", 0xff); m:save("a" .. seed); state = "fresh" end
	elseif state == "go" then
		if f > A + L + 3 or f < A then return end
		if ev[f] then set("p1", ev[f]) end
		if f == A + L then
			trial = trial + 1; local s = score()
			local clear = r8(0xf05f) == 0 and not boss() and seen
			if clear then for k, v in pairs(ev) do all[#all + 1] = {k, v} end; return finish("cleared by " .. f) end
			if not best or s > best then best = s; bestev = ev; m:save("b" .. seed); state = "keep" else state = "next" end
			set("p1", 0xff)
			if state == "next" then
				if trial >= N then state = "take" else ev = plan(A); m:load("a" .. seed); state = "go" end
			end
		end
		if state == "take" then m:load("b" .. seed); state = "taken" end
	elseif state == "keep" then
		if trial >= N then m:load("b" .. seed); state = "taken" else ev = plan(A); m:load("a" .. seed); state = "go" end
	elseif state == "taken" then
		A = A + L; for k, v in pairs(bestev) do all[#all + 1] = {k, v} end
		print("BOT", A, "cells", r8(0xf05f), "boss", boss(), "lives", r8(0xf88d), "score", best); seen = seen or boss() ~= nil
		if A > LAST then return finish("no") end
		best = nil; trial = 0; m:save("a" .. seed); state = "fresh"
	elseif state == "fresh" then ev = plan(A); m:load("a" .. seed); state = "go"
	end
end)
