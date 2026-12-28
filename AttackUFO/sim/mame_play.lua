-- A simple automatic player for MAME: dodges and shoots, and records its inputs as a script for
-- mame_log.lua and the test bench. Environment: OUTDIR, SCRIPT (coins and starts), FRAMES, FROM, PLAYERS, DSW
local dir = os.getenv("OUTDIR"); local out = io.open(dir .. "/recorded.txt", "w")
local maxf, from, players = tonumber(os.getenv("FRAMES")), tonumber(os.getenv("FROM")), tonumber(os.getenv("PLAYERS") or "1")
local m = manager.machine; local scr = m.screens[":screen"]; local fields = {}
for _, p in pairs(m.ioport.ports) do for n, f in pairs(p.fields) do fields[(n:gsub(" ", "_"))] = f end end
local dsw = tonumber(os.getenv("DSW") or "0c", 16)
for n, f in pairs(fields) do if n == "Lives" or n == "Bonus_Life" or n == "Unused" then f.user_value = dsw & f.mask end end
local todo = {}
for l in io.lines(os.getenv("SCRIPT")) do local f, n, v = l:match("^(%d+)%s+(%S+)%s+(%d+)"); if f then f = tonumber(f); todo[f] = todo[f] or {}; table.insert(todo[f], {n, tonumber(v)}) end end
local fr, state = 0, {}
local function set(n, v) if (state[n] or 0) ~= v then state[n] = v; fields[n]:set_value(v); out:write(fr, " ", n, " ", v, "\n") end end
local seed = tonumber(os.getenv("SEED") or "1")
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return (seed // 65536) % n end
local goal = 88
local from2, aim2 = tonumber(os.getenv("FROM2") or "1e9"), tonumber(os.getenv("AIM2") or "0"); local seed2, shift = tonumber(os.getenv("SEED2") or "1"), 0     -- other AIM and some chance from this picture on
-- AIM=<speed of the shot in dots per picture>: aims at the lowest invaders, else wanders about
local aim = tonumber(os.getenv("AIM") or "0"); local inv = {[0xc0a000] = true, [0x0000f0] = true, [0xf00000] = true}
local mem = m.devices[":maincpu"].spaces["program"]; local info = io.open(dir .. "/score.txt", "w"); local edge0, vel, last = nil, 0, ""
local function target(c)
  local best, bs, first
  for y = 0, 175 do
    for x = 50, 166, 2 do if inv[scr:pixel(x, y) & 0xffffff] then
      first = first or y
      local q = y + vel * (x - 28) / aim; local s = math.abs(q - c) + (x - 50) * 0.7
      if q > 9 and q < 166 and (not bs or s < bs) then best, bs = q, s end
      break end end
  end
  if fr % 16 == 0 then if edge0 and first and math.abs(first - edge0) < 14 then vel = (first - edge0) / 16 end; edge0 = first end
  return best and math.floor(best + 4)
end
sub = emu.add_machine_frame_notifier(function()
  if todo[fr] then for _, t in ipairs(todo[fr]) do set(t[1], t[2]) end end
  if fr == from2 then aim = aim2; seed = seed2 end
  if fr > from2 and fr % 32 == 0 then shift = rnd(25) - 12 end
  if fr >= from then
    -- turned view: across = y of the bitmap, up = x of the bitmap
    local lo, hi
    for y = 0, 175 do if scr:pixel(25, y) & 0xffffff == 0x00f0f0 then lo = lo or y; hi = y end end
    local dirw = 0
    if lo then
      local c = (lo + hi) // 2; local risk = {}
      for y = 0, 175 do
        for x = 32, 78, 2 do
          if (x < 40 or x > 47) and (scr:pixel(x, y) & 0xffffff) ~= 0 then for k = -8, 8 do local q = y + k; risk[q] = (risk[q] or 0) + (x < 56 and 3 or 1) end; break end
        end
      end
      if (risk[c] or 0) > 0 then
        local best, bd
        for q = 10, 165 do if not risk[q] then local d = math.abs(q - c); if not bd or d < bd then best, bd = q, d end end end
        if best then dirw = best > c and 1 or -1 end
      else
        local g = aim > 0 and target(c); if g then goal = g + shift elseif math.abs(goal - c) < 4 or rnd(200) == 0 then goal = 14 + rnd(148) end
        local st = goal > c and 1 or -1
        if math.abs(goal - c) > 1 and not risk[c + st * 3] and not risk[c + st] then dirw = st end
      end
    end
    for p = 1, players do
      set("P" .. p .. "_Left", dirw < 0 and 1 or 0); set("P" .. p .. "_Right", dirw > 0 and 1 or 0)
      set("P" .. p .. "_Button_1", (fr % 12 < 5) and 1 or 0)
    end
  end
  -- score of player 1 and ships as character numbers on the screen, at every change
  local t = ""; for y = 1, 4 do t = t .. string.format("%02x ", mem:read_u8(0x200 + y * 23 + 20)) end; t = t .. "ships " .. string.format("%02x", mem:read_u8(0x218))
  if t ~= last then info:write(fr, " ", t, "\n"); last = t end
  fr = fr + 1
  if fr >= maxf then out:close(); info:close(); m:exit(); maxf = 1e9 end
end)
