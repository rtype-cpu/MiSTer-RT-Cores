-- MAME autoboot script that looks for a drive without a crash and writes it as a script for
-- cap.lua and tb: random choices, saved states, and back when it fails. It heads for traffic
-- signs (penalties bring the police) and for the police when they are out.
-- env: OUT script file, GOAL pictures, SEED, DSW1, DSW2, SETS=1 (set.txt), see below
local m = manager.machine
local sp = m.devices[":maincpu"].spaces["program"]
local P1, P2, D1 = m.ioport.ports[":P1"], m.ioport.ports[":P2"], m.ioport.ports[":DSW1"]
local goal, cock = tonumber(os.getenv("GOAL")), os.getenv("COCK")
math.randomseed(tonumber(os.getenv("SEED") or "1"))
local STEP, START = 16, 720
local dsw1, dsw2 = tonumber(os.getenv("DSW1") or "4"), tonumber(os.getenv("DSW2") or "0")
local function dips(port, v)                             -- set the switches through the fields of the port
  for _, f in pairs(m.ioport.ports[port].fields) do f.user_value = v & f.mask end end
dips(":DSW1", dsw1); dips(":DSW2", dsw2)
local n, hidden, writes = 0, false, 0
taps = { sp:install_write_tap(0xf402, 0xf402, "c", function(o, d) if d & 2 ~= 0 then hidden = true end; writes = writes + 1 end) }
local ev = {}
local function event(name) if not ev[name] then ev[name] = n; print("first " .. name .. " in frame", n) end end
taps[2] = sp:install_write_tap(0x8000, 0xbfff, "t", function(o, d) if n > 700 and o & 0x1000 == 0 and d < 0x80 then event("traffic") end end)
taps[3] = sp:install_write_tap(0xf480, 0xf582, "o", function(o, d) if n > 700 and o & 3 == 2 and d & 4 ~= 0 then event(string.format("object %X", o)) end end)
taps[4] = sp:install_write_tap(0xe800, 0xebff, "a", function(o, d) if n > 700 and d ~= 0 then event("E800 value " .. d) end end)
taps[6] = sp:install_write_tap(0xfbea, 0xfbea, "g", function(o, d) if n > 700 then event("FBEA=" .. d) end end)
taps[5] = sp:install_write_tap(0xc000, 0xc7ff, "r", function(o, d) if n > 700 and d ~= 0 then event("radar dot") end end)
local function put(v) for b = 1, 7 do P1:field(1 << b):set_value((v >> b) & 1) end end
-- SETS=1: picture test, sets the game's own counters: police at once, and every 8th segment one of the other vehicles
local function sets(k)
  if not os.getenv("SETS") then return {} end
  if k == 0 then return {{"s6170", 15}, {"s6171", 15}} end
  if k % 8 == 4 then return {{({"mF843", "mF842", "mF840", "mF841"})[(k // 8) % 4 + 1], 1}} end
  return {}
end
local function doset(k) for _, s in ipairs(sets(k)) do
  (s[1]:sub(1, 1) == "m" and sp or m.devices[":sub"].spaces["program"]):write_u8(tonumber(s[1]:sub(2), 16), s[2]) end end
local dirs = {0x10, 0x20, 0x40, 0x80}
local seg, k, wait, tries, best, last = {}, 0, nil, 0, 0, 0
local function w(a) return sp:read_u8(a) end
local function pos() return w(0xf827) * 65536 + w(0xf828) * 256 + w(0xf82a) * 16 + w(0xf82b) end
local function score() local s = 0; for i = 0, 7 do s = s * 16 + w(0xec00 + 0) end; return s end
local function save()
  local f = io.open(os.getenv("OUT"), "w")
  f:write(string.format("0 dsw1 0x%02X\n0 dsw2 0x%02X\n300 p1 1\n306 p1 0\n420 p1 8\n430 p1 0\n", dsw1, dsw2))
  local old = -1
  for i = 0, k - 1 do for _, s in ipairs(sets(i)) do f:write(START + i * STEP, " ", s[1], " ", s[2], "\n") end; if seg[i].v ~= old then f:write(string.format("%d p1 0x%02X\n", START + i * STEP, seg[i].v)); old = seg[i].v end end
  f:write(string.format("%d p1 0\n", START + k * STEP)); f:close()
end
local function finish(why)
  save()
  print(why, "segments", k, "frames", START + k * STEP, "tries", tries); m:exit()
end
local phase, t0, cur = "boot", 0, 0
-- the goal the second CPU gives (FC20/FC21, FC24/FC25 in map squares); the taxi is in the middle of the window (FC28, FC2A)
local function at() return w(0xfc28) + 14, w(0xfc2a) + 13 end
local sb = m.devices[":sub"].spaces["program"]
local function police() return sb:read_u8(0x6170) == 15 end   -- the second vehicle is out (enough penalties)
local function penal() return sb:read_u8(0x615a) end
local function goalpos()
  if police() then return w(0xfd00) * 4 + 2, w(0xfd01) * 4 + 7 end
  if target then return target[1], target[2] end
  return w(0xfc20) * 4 + 2, w(0xfc21) * 4 + 7 end
local function dist() local a, b = at(); local x, y = goalpos(); return math.abs(a - x) + math.abs(b - y) end
local signs, target = {}, nil                          -- traffic signs seen so far: place, limit, when last passed
local function unit(e) if not e then return end
  if math.abs(e[1]) > math.abs(e[2]) then return e[1] > 0 and 1 or -1, 0 end; return 0, e[2] > 0 and 1 or -1 end
local eff = {}                                          -- learned: what each direction does to the position
local near, neark, ax, ay = 999, 0, 0, 0
local lastgoal = -1
local p0, still = 0, 0
-- signs are tiles below 50h with attribute 0 in the town map; FA05 is the taxi's place in it, a row further is to the right, a column further is up
local function look(k)
  local rx, ry = unit(eff[0x40]); local ux, uy = unit(eff[0x10]); if not rx or not ux then return end
  local c = w(0xfa05) + 256 * w(0xfa06); local cr, cc = (c >> 5) & 31, c & 31; local a, b = at()
  for r = -12, 12 do for q = -11, 11 do
    local o = (((cr + r) & 31) << 5) | ((cc + q) & 31)
    if w(0xe400 + o) < 0x50 and w(0xe800 + o) == 0 then
      local x, y = a + r * rx + q * ux, b + r * ry + q * uy; local key = (x // 3) * 1000 + y // 3
      if not signs[key] then signs[key] = {x, y, w(0xe400 + o) >> 4, -1} end
    end end end
  local bd; target = nil
  for _, s in pairs(signs) do local d = math.abs(s[1] - a) + math.abs(s[2] - b)
    if s[4] > k then s[4] = -1 end
    if d < 6 then s[4] = k end
    if s[4] < 0 or k - s[4] > 25 then if not bd or d < bd then bd = d; target = s end end end
end
local function choose()
  local r = math.random()
  if r < 0.55 and cur & 0xf0 ~= 0 then return cur & 0xf0 end
  if r < 0.85 then
    local a, b = at(); local x, y = goalpos(); local bd, bs
    for _, d in ipairs(dirs) do local e = eff[d]
      if e then local s = (x - a) * e[1] + (y - b) * e[2] + math.random() * 4; if not bs or s > bs then bs = s; bd = d end end end
    if bd then return bd end
  end
  if r < 0.95 then return dirs[math.random(4)] end
  if r < 0.98 then return (cur & 0xf0) | 2 end
  return 0
end
emu.register_frame_done(function()
  n = n + 1
  if phase == "boot" then
    if n == 300 then P1:field(1):set_value(1) elseif n == 306 then P1:field(1):set_value(0)
    elseif n == 420 then P1:field(8):set_value(1) elseif n == 430 then P1:field(8):set_value(0) end
    if n == START - 1 then m:save("s0") end            -- the state is taken before the next frame
    if n == START then phase = "drive"; hidden = false; writes = 0; t0 = 0; p0 = pos(); ax, ay = at(); near = dist(); seg[0] = {v = dirs[math.random(4)], still = 0}; cur = seg[0].v; put(cur); doset(0) end
    return
  end
  if phase == "load" then
    t0 = t0 + 1
    if t0 == 1 then                                    -- back at the start of segment k: the state was taken one frame before
      phase = "drive"; t0 = 0; hidden = false; writes = 0; p0 = pos(); ax, ay = at()
      cur = k > 0 and seg[k - 1].v or 0; seg[k] = {v = choose(), still = k > 0 and seg[k - 1].still or 0}; cur = seg[k].v; put(cur); doset(k)
    end
    return
  end
  t0 = t0 + 1
  if t0 == STEP - 1 then m:save("s" .. (k + 1)) end
  if t0 < STEP then return end
  local p = pos(); local st = p == p0 and seg[k].still + 1 or 0
  if hidden or writes == 0 or st > 8 or w(0xf8b9) ~= 0 or w(0xf8ba) ~= 0 then
    tries = tries + 1; seg[k].fails = 0
    local back = ({0, 1, 1, 2, 3, 4, 6, 9})[math.random(8)]
    if tries % 40 == 0 then back = back + 12 end
    k = math.max(0, k - back); phase = "load"; t0 = 0; put(k > 0 and seg[k - 1].v or 0); m:load("s" .. k)
    if tries > 20000 then finish("gave up") end
    return
  end
  seg[k].still = st
  local nx, ny = at(); local d = seg[k].v & 0xf0
  if d ~= 0 and math.abs(nx - ax) + math.abs(ny - ay) < 9 then
    local e = eff[d] or {0, 0}; eff[d] = {e[1] * 0.9 + (nx - ax) * 0.1, e[2] * 0.9 + (ny - ay) * 0.1} end
  ax, ay = nx, ny; look(k)
  local g, f = penal() + (police() and 100 or 0), START + k * STEP
  if g ~= lastgoal then print("penalties", g, "taxi", nx, ny, "frame", f); lastgoal = g; near = 999; neark = k end
  if police() and dist() < near then near = dist(); neark = k; if near < 16 then print("near police", near, w(0xfd0a), "frame", f) end end
  if k - neark > (police() and 45 or 60) and not (police() and near < 10) then
    tries = tries + 1; k = math.max(0, k - math.random(20, 50)); neark = k; phase = "load"; t0 = 0; put(k > 0 and seg[k - 1].v or 0); m:load("s" .. k); return
  end
  k = k + 1; if k > best then best = k; if k % 10 == 0 then save(); print("frame", START + k * STEP, "tries", tries, "fuel", sb:read_u8(0x616e), "level", sb:read_u8(0x6011), "penalties", penal(), "wants", w(0xf840), w(0xf841), w(0xf842), w(0xf843)); io.stdout:flush() end end
  if START + k * STEP >= goal then finish("done") return end
  p0 = p; t0 = 0; hidden = false; writes = 0
  seg[k] = {v = choose(), still = st}; cur = seg[k].v; put(cur); doset(k)
end)
