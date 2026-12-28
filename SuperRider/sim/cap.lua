-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      PERIOD              time of a picture in attoseconds, 60 Hz without it
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (joy sys dsw poke<address>), as for tb
--      AUTO    a number: plays by itself, the same rules as auto= in tb.cpp; the inputs go to auto.txt
--      EV      1: events.log with restarts, interrupts, sound codes and the state of the game, as ev= in tb.cpp
--      RAM     1 to save the memory too
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local cpu   = machine.devices[":maincpu"]
local snd   = machine.devices[":audiocpu"]
local sp    = cpu.spaces["program"]
local frame, script = 0, {}
local reg = {[0] = 0, 0, 0, 0, 0, 0, 0, 0}
local lat, ay = 0, {[0] = 0, 0}
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps[1] = sp:install_write_tap(0xb000, 0xb007, "latch", function(o, d)
  local b = o & 7
  lat = (d & 1) ~= 0 and (lat | 1 << b) or (lat & ~(1 << b))
  if b ~= 0 then log:write(string.format("%.6f latch%d %02X %d\n", now(), b, d, frame)) end
end)
taps[2] = sp:install_write_tap(0xb800, 0xb800, "snd", function(o, d) log:write(string.format("%.6f snd %02X %d\n", now(), d, frame)) end)
taps[3] = sp:install_write_tap(0xc000, 0xffff, "scroll", function(o, d)
  if o >= 0xc800 and o < 0xc808 then reg[o & 7] = d
  else log:write(string.format("%.6f rom_%04X %02X %d\n", now(), o, d, frame)) end
end)
taps[4] = snd.spaces["io"]:install_write_tap(0, 0xff, "ay", function(o, d)
  local a = o & 0xff
  if a >= 0x8c and a <= 0x8f then
    local c = (a >> 1) & 1
    if (a & 1) == 1 then log:write(string.format("%.6f ay%d_%X %02X %d\n", now(), c, ay[c], d, frame)) else ay[c] = d & 15 end
  end
end)
-- events and counters
local ev = os.getenv("EV") and assert(io.open(out .. "/events.log", "w"))
local c = {games = 0, play = 0, nmi_raised = 0, nmi_taken = 0, nmi_lost = 0, nmi_off = 0, irq_raised = 0, irq_taken = 0, irq_lost = 0,
  start_main = 0, start_sound = 0, sent = 0, codes = 0, read = 0, overwritten = 0, cleared = 0, resets = 0}
local nmi_wait, irq_wait, unread, code, seen = false, false, false, 0, {}
local function event(what, v) ev:write(string.format("%.6f %s %02X %d\n", now(), what, v, frame)) end
if ev then
  local function at(space, a, f) table.insert(taps, space:install_read_tap(a, a, "at" .. a, function(o, d) f() end)) end
  local snd_sp, snd_io = snd.spaces["program"], snd.spaces["io"]
  at(sp, 0, function() c.start_main = c.start_main + 1; event("start_main", 0) end)
  at(sp, 0x66, function() c.nmi_taken = c.nmi_taken + 1; nmi_wait = false end)
  at(snd_sp, 0, function() c.start_sound = c.start_sound + 1; event("start_sound", 0) end)
  at(snd_sp, 0x38, function() c.irq_taken = c.irq_taken + 1; irq_wait = false end)
  table.insert(taps, snd_io:install_read_tap(0, 0xff, "code_read", function(o, d)
    if o & 0xff == 0x8f and ay[1] == 14 and d & 0xff ~= 0 then
      c.read = c.read + 1; event("code_read", d & 0xff); if d & 0xff == code then unread = false end
    end
  end))
  table.insert(taps, snd_io:install_write_tap(0, 0xff, "code_clear", function(o, d)
    if o & 0xff == 0 and unread then c.cleared = c.cleared + 1; unread = false; event("code_cleared", code) end
  end))
  table.insert(taps, sp:install_write_tap(0xb800, 0xb800, "code_sent", function(o, d)
    c.sent = c.sent + 1; if d ~= 0 then c.codes = c.codes + 1 end
    if unread then c.overwritten = c.overwritten + 1; event("code_overwritten", code) end
    code = d; unread = d ~= 0
  end))
  emu.register_prestart(function() c.resets = c.resets + 1; event("reset", 0) end)
end
local watch = {0x8083, 0x8090, 0x8091, 0x8092, 0x8093, 0x8094, 0x8095, 0x80A0, 0x80A1, 0x8505}
local function count_picture()
  if lat & 1 ~= 0 then
    c.nmi_raised = c.nmi_raised + 1; if nmi_wait then c.nmi_lost = c.nmi_lost + 1; event("nmi_lost", 0) end; nmi_wait = true
  else c.nmi_off = c.nmi_off + 1; event("nmi_off", 0) end
  c.irq_raised = c.irq_raised + 1; if irq_wait then c.irq_lost = c.irq_lost + 1; event("irq_lost", 0) end; irq_wait = true
  for _, a in ipairs(watch) do
    local v = sp:read_u8(a)
    if v ~= seen[a] then
      if a == 0x8090 and v ~= 0 and seen[a] == 0 and frame > 300 then c.games = c.games + 1 end
      seen[a] = v; event(string.format("ram_%04X", a), v)
    end
  end
  if seen[0x8090] ~= 0 and frame > 300 then c.play = c.play + 1 end
end
local function totals()
  local h = assert(io.open(out .. "/totals.txt", "w"))
  h:write(string.format("pictures %d, %.3f s, games %d, pictures in a game %d\n", frame, now(), c.games, c.play))
  h:write(string.format("  restarts: resets %d, main program from 0000 %d, sound program from 0000 %d\n", c.resets, c.start_main, c.start_sound))
  h:write(string.format("  NMI: raised %d, taken %d, lost %d, blankings while switched off %d\n", c.nmi_raised, c.nmi_taken, c.nmi_lost, c.nmi_off))
  h:write(string.format("  sound INT: raised %d, taken %d, lost %d\n", c.irq_raised, c.irq_taken, c.irq_lost))
  h:write(string.format("  sound codes: writes %d, not zero %d, read %d, overwritten unread %d, cleared unread %d\n", c.sent, c.codes, c.read, c.overwritten, c.cleared))
  h:close()
end
-- MAME has no name for bits 2 and 3 (up and down), so the whole port is replaced
local joy
table.insert(taps, sp:install_read_tap(0xa000, 0xa000, "joy", function(o, d) return joy end))
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {sys = "SYSTEM", dsw = "DSW"}
-- by bit, not by name
local function set(k, value)
  if k == "joy" then joy = value return end
  local a = k:match("^poke(%x+)$")
  if a then sp:write_u8(tonumber(a, 16), value) return end
  local port, seen = machine.ioport.ports[":" .. names[k]], {}
  for b = 0, 7 do
    local f = port:field(1 << b)
    if f and not seen[f.mask] then
      seen[f.mask] = true
      if k == "dsw" then f.user_value = value & f.mask
      else f:set_value(((value ~ f.defvalue) & f.mask) ~= 0 and 1 or 0) end      -- 1 is pressed
    end
  end
end
local function save(n, kind, data)
  local h = assert(io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close()
end
local function mem(a, n)
  local t = {}
  for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end
  return table.concat(t)
end
-- the player of AUTO, twin of the one in tb.cpp
local seed = tonumber(os.getenv("AUTO") or "0")
local rec = seed ~= 0 and assert(io.open(out .. "/auto.txt", "w"))
local function rnd(m) seed = (seed * 1103515245 + 12345) & 0x7fffffff; return (seed >> 16) % m end
local p = {sys = 3, joy = 0, hold = 0, gap = 0, jt = 0, dir = 0, fast = 0, jw = 0, jh = 0}
local function player(f)
  if not rec or f < 400 then return end
  local g, credits, sys, joy = sp:read_u8(0x8090), sp:read_u8(0x8083), p.sys, 0
  if p.hold > 0 then p.hold = p.hold - 1; if p.hold == 0 then sys = 3; p.gap = 30 end
  elseif p.gap > 0 then p.gap = p.gap - 1
  elseif g == 0 then
    local need = c.games % 4 == 3 and 2 or 1
    if credits < need then sys = 2; p.hold = 12 else sys = need == 2 and 0x0b or 7; p.hold = 16 end
  elseif credits < 3 and rnd(1800) == 0 then sys = 2; p.hold = 12 end
  if g ~= 0 then
    if p.jt <= 0 then
      local d = rnd(22); p.dir = d < 11 and 1 or d < 15 and 8 or d < 19 and 4 or d < 21 and 2 or 0
      p.fast = rnd(10) < 7 and 16 or 0; p.jt = 20 + rnd(80); p.jw = 12 + rnd(28); p.jh = 0
    end
    p.jt = p.jt - 1; joy = p.dir | p.fast
    if p.jh > 0 then p.jh = p.jh - 1; joy = joy | 32
    else p.jw = p.jw - 1; if p.jw <= 0 then p.jh = 6; p.jw = 14 + rnd(40); joy = joy | 32 end end
  end
  if sys ~= p.sys then rec:write(string.format("%d sys 0x%02X\n", f, sys)); set("sys", sys) end
  if joy ~= p.joy then rec:write(string.format("%d joy 0x%02X\n", f, joy)) end
  p.sys, p.joy = sys, joy; set("joy", joy)
end
-- PERIOD: time of a picture in attoseconds (the core's 60.606 Hz: 16500000000000000), in place of the 60 Hz of the driver
if os.getenv("PERIOD") then
  local new, old = math.tointeger(tonumber(os.getenv("PERIOD"))), scr.refresh_attoseconds
  for _, n in ipairs({"frame_period", "scantime", "pixeltime", "vblank_period"}) do
    local i = emu.item(scr.items["0/m_" .. n]); i:write(0, math.floor(i:read(0) * (new / old) + 0.5))
  end
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1
  if ev then count_picture() end
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then save(frame, "ram", mem(0x8000, 0xC00) .. mem(0x9000, 0xC00) .. string.char(reg[1] & 1, reg[2], reg[4], lat)) end
    due = frame
  end
  run(frame); player(frame)
  if frame == last and ev then totals() end
  if frame > last then log:close(); if ev then ev:close() end; if rec then rec:close() end; machine:exit() end
end)
