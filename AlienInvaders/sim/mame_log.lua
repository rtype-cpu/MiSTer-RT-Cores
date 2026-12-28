-- Runs in MAME 0.276 (-autoboot_script). Environment: OUTDIR, FRAMES, DSW hex, SCRIPT file, BOT=1, COUNT=n
-- log.gz: 9 bytes for each write of the processor (cycle 6, address 2, value 1); address FFFF: a picture ends
-- a script line "picture poke_<address> value" writes to the memory
-- pix.gz: 128 x 128 dots of every picture, one byte each;  ram.gz: 0000-0DFF at that moment
-- inputs.txt: "picture field value", in the format of a script, whoever pressed
-- COUNT=3: bits 4-0 of 8000 count the cycles since the interrupt
local dir = os.getenv("OUTDIR")
local log = io.popen("gzip -1 > " .. dir .. "/log.gz", "w")
local pix = io.popen("gzip -1 > " .. dir .. "/pix.gz", "w")
local ram = io.popen("gzip -1 > " .. dir .. "/ram.gz", "w")
local inp = io.open(dir .. "/inputs.txt", "w")
local maxf = tonumber(os.getenv("FRAMES"))
local count, bot = tonumber(os.getenv("COUNT") or ""), os.getenv("BOT")
local m = manager.machine
local cpu = m.devices[":maincpu"]
local mem = cpu.spaces["program"]
local scr = m.screens[":screen"]
local rate = 2000000
local fr, buf, n = 0, {}, 0
local function put(s) n = n + 1; buf[n] = s; if n >= 4096 then log:write(table.concat(buf, "", 1, n)); n = 0 end end
local quick = os.getenv("QUICK")   -- only play and tell the score
local function cyc() return m.time:as_ticks(rate) end
local muted = false
local function w(o, d) if muted then return end put(string.pack("<I6I2I1", cyc(), o, d)) end
if not quick then taps = {mem:install_write_tap(0x0000, 0x0dff, "ram", w), mem:install_write_tap(0x2000, 0x2000, "snd", w), mem:install_write_tap(0xa000, 0xa000, "vs", w), mem:install_write_tap(0xe400, 0xe400, "en", w), mem:install_write_tap(0xe800, 0xe800, "ack", w)} end
if count then taps[6] = mem:install_read_tap(0x8000, 0x8000, "count", function(o, d)
local c = (cyc() + count) % 100000   -- three pictures are 100000 cycles
  c = c >= 66667 and c - 66667 or c >= 33334 and c - 33334 or c; return (d & 0xe0) | (c % 32) end) end
local fields = {}
local list = io.open(dir .. "/fields.txt", "w")
for t, p in pairs(m.ioport.ports) do for nn, f in pairs(p.fields) do
  local k = nn:gsub(" ", "_"); fields[k] = f
  list:write(string.format("%s %s mask %02x default %02x\n", t, k, f.mask, f.defvalue))
end end
list:close()
for nn, f in pairs(m.ioport.ports[":DSW"].fields) do f.user_value = tonumber(os.getenv("DSW") or "5", 16) & f.mask end
local low, wide = tonumber(os.getenv("LOW") or "90"), tonumber(os.getenv("WIDE") or "4")   -- how the player dodges
local lead, near = tonumber(os.getenv("LEAD") or "8"), tonumber(os.getenv("NEAR") or "2")   -- and aims
local todo, state = {}, {}
local function press(k, v) if k:sub(1, 5) == "poke_" then muted = true; mem:write_u8(tonumber(k:sub(6), 16), v); muted = false; inp:write(fr, " ", k, " ", v, "\n") elseif (state[k] or 0) ~= v then state[k] = v; fields[k]:set_value(v); inp:write(fr, " ", k, " ", v, "\n") end end
local sf = os.getenv("SCRIPT")
if sf then for l in io.lines(sf) do
  local f, k, v = l:match("^(%d+)%s+(%S+)%s+(%d+)")
  if f then f = tonumber(f); assert(fields[k] or k:sub(1, 5) == "poke_", k); todo[f] = todo[f] or {}; table.insert(todo[f], {k, tonumber(v)}) end
end end
local rb = function(a) return mem:readv_u8(a) end
local function play()
  if rb(0x7b) == 0 or rb(0xad) ~= 0 then press("P1_Left", 0); press("P1_Right", 0); press("P1_Button_1", 0); return end
  local ship = ((rb(0x88) << 8 | rb(0x87)) - 0x400) // 16 + 3
  local want, best = ship, -1
  local vx = (rb(0x66) & 0x80) ~= 0 and -1 or 1
  for i = 0, 54 do
    local r = rb(0x0cb8 + i); if r & 0x80 ~= 0 then break end
    local x = (rb(0xc7) + rb(0x0cf0 + rb(0x0c80 + i))) & 0xff
    local y = (rb(0xc8) - rb(0x0cfb + r)) & 0xff
    local d = math.abs(x + 4 - ship)
    local s = y * 2 - d * near; if s > best then best = s; want = x + 4 + vx * ((110 - y) // lead) end
  end
  -- the nearest place without a bomb above it, starting from where the aim is
  local bx = {}
  for i = 0, 3 do if rb(0x0d06 + i) == 2 then
    local y = rb(0x0d0e + i); if y > low and y < 122 then bx[#bx + 1] = rb(0x0d0a + i) + 2 end
  end end
  local function safe(x) for _, q in ipairs(bx) do if math.abs(x - q) < wide then return false end end return x >= 4 and x <= 118 end
  local go = want > ship + 1 and 1 or want < ship - 1 and -1 or 0
  if #bx > 0 and not (safe(ship) and safe(ship + go * 2)) then
    if safe(ship) then go = 0 else for d = 1, 60 do
      if safe(ship + d) then go = 1; break elseif safe(ship - d) then go = -1; break end
    end end
  end
  press("P1_Right", go > 0 and 1 or 0); press("P1_Left", go < 0 and 1 or 0)
  press("P1_Button_1", fr % 8 < 4 and 1 or 0)
end
sub = emu.add_machine_frame_notifier(function()
  if not quick then put(string.pack("<I6I2I1", cyc(), 0xffff, 0))
  local p = scr:pixels(); local o = {}
  for y = 0, 127 do o[y + 1] = p:sub(y * 512 + 1, y * 512 + 512):gsub("(.)...", "%1") end
  pix:write(table.concat(o)); ram:write(mem:read_range(0, 0xdff, 8)) end
  if todo[fr] then for _, t in ipairs(todo[fr]) do press(t[1], t[2]) end end
  if bot then play() end
  if quick and rb(0xcf) ~= ships then ships = rb(0xcf); print('trace picture', fr, 'ships', ships, 'wave', rb(0xd1), 'score', string.format('%02x%02x', rb(0x99), rb(0x9a)), 'lowest', rb(0xc8), 'left', (function() for i = 0, 54 do if rb(0x0cb8 + i) & 0x80 ~= 0 then return i end end return 55 end)()) end
  fr = fr + 1
  if fr >= maxf then print(string.format('score %02x%02x%02x high %02x%02x%02x', rb(0x99), rb(0x9a), rb(0x9b), rb(0x9f), rb(0xa0), rb(0xa1))); log:write(table.concat(buf, "", 1, n)); n = 0; log:close(); pix:close(); ram:close(); inp:close(); m:exit(); maxf = 1e9 end
end)
