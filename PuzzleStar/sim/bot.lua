-- plays by reading the tiles from the memory and writes its presses as a script for mame_log.lua and tb (BOT=file, BOT2=1 two players,
-- BOTFROM=picture it starts at). Loaded by mame_log.lua: returns a function called once for each picture
local cpu = manager.machine.devices[":maincpu"].spaces["program"]
local two, from = os.getenv("BOT2") == "1", tonumber(os.getenv("BOTFROM") or "1200")
local DIM, ARR = 0x5487, 0x548b
if manager.machine.system.name == "pzlestar" then DIM, ARR = 0xc135, 0xc139 end
local f = assert(io.open(os.getenv("BOT"), "w"))
local ports = manager.machine.ioport.ports
local n0 = 0
local function set(p, k, v) f:write(string.format("%d %s %x %d\n", n0, p, k, v)); f:flush(); ports[":" .. p]:field(k):set_value(v) end
local R, C, N
local function read()
	R, C = cpu:read_u8(DIM), cpu:read_u8(DIM + 1); N = R * C
	if R < 2 or C < 2 or R > 8 or C > 8 then return nil end
	local t, seen = {}, {}
	for i = 1, N do local v = cpu:read_u8(ARR + i - 1); if v >= N or seen[v] then return nil end; seen[v] = true; t[i] = v end
	return t
end
local function key(t) return table.concat(t, ",") end
local function done(t) for i = 1, N do if t[i] ~= i - 1 then return false end end return true end
local D = {{-1, 0}, {1, 0}, {0, -1}, {0, 1}}      -- how the gap moves
-- search with the best 600 of each step
local function solve(t)
	local function far(t) local s = 0
		for i = 1, N do local v = t[i]; if v ~= N - 1 then s = s + math.abs((i - 1) // C - v // C) + math.abs((i - 1) % C - v % C) end end
		for r = 0, R - 1 do for a = 1, C - 1 do local v = t[r * C + a]; if v ~= N - 1 and v // C == r then for b = a + 1, C do local w = t[r * C + b]; if w ~= N - 1 and w // C == r and w < v then s = s + 2 end end end end end
		return s end
	local g; for i = 1, N do if t[i] == N - 1 then g = i end end
	local seen, list = {[key(t)] = true}, {{t = t, g = g, h = far(t)}}
	for step = 1, 400 do
		local nxt = {}
		for _, s in ipairs(list) do for d = 1, 4 do
			local r, c = (s.g - 1) // C + D[d][1], (s.g - 1) % C + D[d][2]
			if r >= 0 and r < R and c >= 0 and c < C then
				local q, j = {table.unpack(s.t)}, r * C + c + 1; q[s.g], q[j] = q[j], q[s.g]; local k = key(q)
				if not seen[k] then seen[k] = true; local e = {t = q, g = j, h = far(q), d = d, up = s}
					if done(q) then local p = {}; while e.up do table.insert(p, 1, e.d); e = e.up end; return p end
					nxt[#nxt + 1] = e end
			end
		end end
		table.sort(nxt, function(a, b) return a.h < b.h end); list = {}
		for i = 1, math.min(#nxt, 600) do list[i] = nxt[i] end
		if #list == 0 then return nil end
	end
end
local stick = {}                 -- which direction of the stick moves the gap by D[i]
local free = {0x10, 0x20, 0x40, 0x80}
local held, since, plan, at, was, tries, who, quiet, stage = nil, 0, nil, 0, nil, 0, 1, 0, nil
local solved, moves, wait = 0, 0, 0
return function(n)
	n0 = n; if n < from then return end
	local t = read()
	if held then
		if n - since >= held.len then set(held.p, held.k, 0); held.off = n; since = n; last = held; held = nil end
		if not t or held then return end
	end
	if n - since < 5 then return end
	local k = t and key(t)
	if k ~= was then
		if not (last and last.move) then wait = n + 25 end     -- the game mixes the tiles
		if last and last.move and was and t and last.from and #last.from == N then     -- what the stick did
			local a, b; for i = 1, N do if last.from[i] == N - 1 then a = i end; if t[i] == N - 1 then b = i end end
			local dr, dc = (b - 1) // C - (a - 1) // C, (b - 1) % C - (a - 1) % C
			for d = 1, 4 do if D[d][1] == dr and D[d][2] == dc then stick[d] = last.k; moves = moves + 1
				for i, v in ipairs(free) do if v == last.k then table.remove(free, i) end end end end
		end
		if k and N and stage ~= N .. "" then stage = N .. ""; print("BOT", n, "tiles", R, C) end
		if was and t and done(t) then solved = solved + 1; print("BOT", n, "solved", solved, R, C, "moves", moves) end
		was, quiet, tries, last = k, n, 0, nil
	end
	if not t or done(t) or n - quiet > 260 then      -- nothing to move: start
		if n - since > 50 and n - quiet > 90 then local p = two and (n // 60) % 2 == 1 and "P2" or "P1"; held = {p = p, k = 1, len = 6}; since = n; set(p, 1, 1); if n - quiet > 500 then quiet = n end end
		return
	end
	if n < wait then return end
	if tries > 0 and n - since < 14 then return end   -- the tile is still on its way
	if not plan or plan.key ~= k then
		if plan and plan[plan.i] and plan.nextkey == k then plan.i = plan.i + 1 else plan = solve(t); if not plan then print("BOT no way", n); return end; plan.i = 1 end
		plan.key = k
	end
	local d = plan[plan.i]; if not d then plan = nil; return end
	do local g; for i = 1, N do if t[i] == N - 1 then g = i end end; local q, j = {table.unpack(t)}, g + D[d][1] * C + D[d][2]; q[g], q[j] = q[j], q[g]; plan.nextkey = key(q) end
	local b = stick[d] or free[tries // 2 % #free + 1]
	if two then who = moves % 2 + 1; if tries % 2 == 1 then who = 3 - who end end
	local p = who == 2 and "P2" or "P1"
	tries = tries + 1; held = {p = p, k = b, len = 5, move = true, from = t}; since = n; set(p, b, 1)
end
