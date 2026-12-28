-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (joy sys dsw1 dsw2), as for tb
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
taps[1] = sp:install_write_tap(0xfc00, 0xfc07, "latch", function(o, d)
  local b = o & 7
  lat = (d & 1) ~= 0 and (lat | 1 << b) or (lat & ~(1 << b))
  if b ~= 1 and b ~= 6 then log:write(string.format("%.6f latch%d %02X\n", now(), b, d & 1)) end
end)
taps[2] = sp:install_write_tap(0xe800, 0xe800, "snd", function(o, d) log:write(string.format("%.6f snd %02X\n", now(), d)) end)
taps[3] = sp:install_write_tap(0xe400, 0xe400, "fpal", function(o, d) reg[0] = d & 31 end)
taps[4] = sp:install_write_tap(0xf400, 0xf400, "bpal", function(o, d) reg[1] = d end)
taps[5] = sp:install_write_tap(0xf801, 0xf803, "io", function(o, d) if o ~= 0xf802 then reg[o & 3 == 1 and 2 or 3] = d end end)
taps[6] = snd.spaces["program"]:install_write_tap(0x5000, 0x6001, "ay", function(o, d)
  local c = (o >> 12) - 5
  if (o & 0xfff) == 1 then log:write(string.format("%.6f ay%d_%X %02X\n", now(), c, ay[c], d))
  elseif (o & 0xfff) == 0 then ay[c] = d & 15 end
end)
local seen = {}         -- what the program reads from the custom chip and from places without a chip
local function odd(o, d)
  local k = string.format("%04X from %04X", o, cpu.state["CURPC"].value)
  if not seen[k] then seen[k] = true; log:write(string.format("%.6f read %s = %02X\n", now(), k, d)) end
end
taps[7] = sp:install_read_tap(0x8000, 0xbfff, "o1", odd)
taps[8] = sp:install_read_tap(0xc800, 0xdfff, "o2", odd)
taps[9] = sp:install_read_tap(0xe400, 0xefff, "o3", odd)
taps[10] = sp:install_read_tap(0xf100, 0xf7ff, "o4", odd)
taps[11] = sp:install_read_tap(0xf803, 0xf803, "o5", odd)
taps[12] = sp:install_read_tap(0xf806, 0xffff, "o6", odd)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {joy = {"P1", "P2"}, sys = {"SYSTEM"}, dsw1 = {"DSW1"}, dsw2 = {"DSW2"}}
local function set(k, value)
  for _, n in ipairs(names[k]) do
    local port, done = machine.ioport.ports[":" .. n], {}
    for b = 0, 7 do
      local f = port:field(1 << b)
      if f and not done[f.mask] then
        done[f.mask] = true
        if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
        else f:set_value((value & f.mask) ~= 0 and 1 or 0) end
      end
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
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then save(frame, "ram", mem(0xc000, 0x800) .. mem(0xe000, 0x400) .. mem(0xf000, 0x100) .. string.char(reg[0], reg[1], reg[2], reg[3], lat, 0, 0, 0)) end
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
