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
local frame, script = 0, {}
local reg, latch = {bg = 0, road = 0, page = 0, flipy = 0}, 0
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.txt", "w"))
local function put(what, v) log:write(string.format("%.6f %s %02X\n", machine.time:as_double(), what, v)) end
local function tap(space, a, b, f) taps[#taps + 1] = space:install_write_tap(a, b, "t" .. #taps, f) end
tap(sp, 0xfc00, 0xfc07, function(o, d)
  local bit = 1 << (o & 7); local new = (d & 1) ~= 0 and (latch | bit) or (latch & ~bit)
  if (new ~ latch) & 0x8d ~= 0 then put("latch", new & 0x8d) end                -- flip, coin counters, the unused one
  latch = new
end)
tap(sp, 0xe800, 0xe800, function(o, d) put("cmd", d) end)
local fx = {}
tap(sp, 0xec00, 0xec0f, function(o, d) o = o & 15; if (fx[o] or 0) ~= d then put(string.format("fx%X", o), d) end fx[o] = d end)
tap(sp, 0xf400, 0xf400, function(o, d) reg.road = d end)
tap(sp, 0xf801, 0xf801, function(o, d) reg.bg = d end)
tap(sp, 0xf802, 0xf802, function(o, d) if d & 0x7f > 15 and d ~= reg.page then put("page", d) end reg.page = d end)
tap(sp, 0xf803, 0xf803, function(o, d) reg.flipy = d end)
local snd, at = dev[":audiocpu"].spaces["program"], {0, 0, 0}
for c = 0, 2 do
  tap(snd, 0x4000 + c * 0x1000, 0x4001 + c * 0x1000, function(o, d)
    if (o & 1) == 0 then at[c + 1] = d & 15 else put(string.format("ay%d%X", c, at[c + 1]), d) end
  end)
end
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = "P1", p2 = "P2", sys = "SYSTEM", dsw1 = "DSW1", dsw2 = "DSW2"}
local function set(k, value)
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k:match("dsw") or (k == "sys" and f.mask & 0xc8 ~= 0) then f.user_value = value & f.mask
    else f:set_value((value & f.mask) ~= 0 and 1 or 0) end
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
  frame = frame + 1
  if due then
    local px, w, h = scr:pixels(); assert(w == 256 and h == 224, "picture size " .. w .. "x" .. h)
    local real = frame; frame = due; save("pix", px); frame = real; due = nil
  end
  if want[frame] then
    save("ram", mem(0xc000, 0x1000) .. mem(0xe000, 0x480) .. mem(0xf000, 0x100) .. string.char(reg.bg, reg.road, reg.page, reg.flipy & 1, latch)); due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
