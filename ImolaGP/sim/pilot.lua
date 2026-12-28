-- the driver: keeps the car where the road ahead is free. Used through drive.lua
local seed = tonumber(os.getenv("SEED") or "1"); math.randomseed(seed)
local HOW = tonumber(os.getenv("CRASH") or "0")   -- 1 of so many decisions is a wrong one
local bias = 0
function DRIVE(w, set, frame, vram, vreg, sp)
  if sp:read_u8(0x20c3) < 26 then set("b3", 1) else set("b3", 0) end
  if w[0] < 0xc000 then set("steer", 128) return end
  local row, col, sc = (w[0] - 0xc000) >> 6, w[0] & 63, vreg:read(14)
  if frame % 4 == 0 or not target then
    local cnt, best, road = {}, 0, 0
    for r = 60, 200, 7 do for c = 0, 63, 5 do local b = vram:read(r * 64 + c); cnt[b] = (cnt[b] or 0) + 1; if cnt[b] > best then best, road = cnt[b], b end end end
    local score = -1e9
    for r = 16, 236, 4 do
      local d = 0
      while d < 44 do
        local c, ok = (col - 1 - d) & 63, true
        for y = r, r + 15, 5 do local b = vram:read((y & 255) * 64 + c); if b ~= road and (b & 15) ~= 0 then ok = false end end
        for i = 1, 8 do if w[i] >= 0xc000 then local rr, cc = (w[i] - 0xc000) >> 6, w[i] & 63
          if math.abs(rr - r) < 24 and ((c - cc) & 63) < 5 then ok = false end end end
        if not ok then break end
        d = d + 1
      end
      local s = d * 6 - math.abs(r - row) * .5 - math.abs(r - 120) * .1
      if s > score then score, target = s, r end
    end
    if HOW > 0 and frame % 64 == 0 then bias = math.random(HOW) == 1 and math.random(-60, 60) or 0 end
  end
  local e = target + bias - row; local a = math.abs(e)
  local v = a < 3 and 0 or a < 10 and 12 or a < 24 and 25 or 60
  set("steer", e > 0 and 128 - v or 128 + v)
end
