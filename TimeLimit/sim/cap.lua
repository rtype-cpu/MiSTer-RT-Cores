-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (joy sys dsw), as for tb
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
  if b ~= 0 then log:write(string.format("%.6f latch%d %02X\n", now(), b, d)) end
end)
taps[2] = sp:install_write_tap(0xb800, 0xb800, "snd", function(o, d) log:write(string.format("%.6f snd %02X\n", now(), d)) end)
taps[3] = sp:install_write_tap(0xc800, 0xc804, "scroll", function(o, d) reg[o & 7] = d end)
taps[4] = snd.spaces["io"]:install_write_tap(0, 0xff, "ay", function(o, d)
  local a = o & 0xff
  if a >= 0x8c and a <= 0x8f then
    local c = (a >> 1) & 1
    if (a & 1) == 1 then log:write(string.format("%.6f ay%d_%X %02X\n", now(), c, ay[c], d)) else ay[c] = d & 15 end
  end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {joy = "INPUTS", sys = "SYSTEM", dsw = "DSW"}
-- by bit, because two switches of Time Limit have the same name
local function set(k, value)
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
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then save(frame, "ram", mem(0x8000, 0x1900) .. string.rep("\0", 0x700) .. string.char(reg[0], reg[1], reg[2], lat)) end
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
