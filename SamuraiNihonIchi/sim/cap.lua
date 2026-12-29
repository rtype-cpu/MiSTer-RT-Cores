-- MAME autoboot script: saves what the simulation needs for a comparison.
-- env: OUT     folder for the results
--      FRAMES  comma list of the frames to save (memory, registers, picture)
--      LAST    frame to stop at
--      SCRIPT  text file with lines "frame port value" (p1 p2 sys dsw1 dsw2), as for tb
local out  = os.getenv("OUT") or "."
local last = tonumber(os.getenv("LAST") or "1800")
local want = {}
for f in (os.getenv("FRAMES") or ""):gmatch("%d+") do want[tonumber(f)] = true end
local machine = manager.machine
local scr   = machine.screens[":screen"]
local dev   = machine.devices
local sp    = dev[":maincpu"].spaces["program"]
local name  = machine.system.name
local gong  = name:match("^vsgong") or name:match("^ringfgt")
local m660  = dev[":audio3"] ~= nil
local frame, script = 0, {}
local reg, latch, colour = {[1] = 0, [2] = 0, [3] = 0}, 0, 0
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.txt", "w"))
local function put(what, v) log:write(string.format("%.6f %s %02X\n", machine.time:as_double(), what, v)) end
local function tap(space, a, b, f) taps[#taps + 1] = space:install_write_tap(a, b, "t" .. #taps, f) end
tap(sp, 0xfc00, 0xfc07, function(o, d)
  local bit = 1 << (o & 7)
  latch = (d & 1) ~= 0 and (latch | bit) or (latch & ~bit)
end)
local cpu = gong and ":audiocpu" or m660 and ":audio3" or ":maincpu"
local at = 0
tap(dev[cpu].spaces["io"], 0, 1, function(o, d) if (o & 1) == 0 then at = d & 15 else put(string.format("ay%X", at), d) end end)
local old = {}
local function dac(n, d) if old[n] ~= d and not (old[n] == nil and d == 0) then put("dac" .. n, d) end old[n] = d end
if gong then
  tap(sp, 0xe800, 0xe800, function(o, d) put("cmdg", d) end)
  tap(sp, 0xf000, 0xf000, function(o, d) colour = d end)
  tap(dev[":audiocpu"].spaces["program"], 0xa000, 0xa000, function(o, d) dac(1, d) end)
else
  tap(sp, 0xf801, 0xf803, function(o, d) reg[o & 3] = d end)
  tap(sp, 0xf401, m660 and 0xf403 or 0xf402, function(o, d) put(({"cmda", "cmdb", "cmdc"})[o & 3], d) end)
  local a = m660 and 0xc002 or 0x6002
  tap(dev[":audiocpu"].spaces["program"], a, a, function(o, d) dac(1, d) end)
  tap(dev[":audio2"].spaces["program"], a, a, function(o, d) dac(2, d) end)
end
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = "P1", p2 = "P2", sys = "SYSTEM", dsw1 = "DSW1", dsw2 = "DSW2"}
-- by bit, not through port.fields: that table is keyed by name and loses switches of the same name ("Unknown")
local check = {}
local function set(k, value)
  local a = k:match("^mem(%x+)$")                             -- memF20 writes to C000 + F20
  if a then sp:write_u8(0xc000 + tonumber(a, 16), value) return end
  local port, seen = machine.ioport.ports[":" .. names[k]], 0
  for i = 0, 7 do
    local f = port:field(1 << i)
    if f then
      seen = seen | f.mask
      if k:match("dsw") then f.user_value = value & f.mask
      else f:set_value((value & f.mask) ~= 0 and 1 or 0) end
    end
  end
  if k:match("dsw") then
    assert(seen == 0xff, names[k] .. " has bits without a switch")
    check[k] = {due = 3, port = port, value = value}
  end
end
local function readback()
  for k, c in pairs(check) do
    c.due = c.due - 1
    if c.due == 0 then
      local r = c.port:read(); print(string.format("SWITCHES %s set %02x read %02x", names[k], c.value, r))
      if r ~= c.value then print("SWITCHES WRONG"); os.exit(1) end
      check[k] = nil
    end
  end
end
local function save(kind, data)
  local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, frame, kind), "wb")); h:write(data); h:close()
end
local function mem(a, n)
  local t = {}
  for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end
  return table.concat(t)
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1; readback()
  if due then
    local px, w, h = scr:pixels(); assert(w == 256 and h == 224, "picture size " .. w .. "x" .. h)
    local real = frame; frame = due; save("pix", px); frame = real; due = nil
  end
  if want[frame] then
    local m
    if gong then m = mem(0xc000, 0x800) .. string.rep("\0", 0x800) .. mem(0xe000, 0x480) .. string.rep("\0", 0xf80)
    else m = mem(0xc000, 0x1000) .. mem(0xe000, 0x1400) end
    save("ram", m .. string.char(reg[3], reg[2], reg[1], latch, colour & 31)); due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
