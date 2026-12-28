-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (joy sys dsw), as for tb
--      RAM     1 to save the memory too
--      TABLE   1 for a table cabinet: bit 6 of E800 and player 2 at E804, which MAME leaves out
--      CYCLE   number of frames in which the interrupt program takes one clock more ("or a" in
--              place of "cp 0"), so that everything after them is that many clocks late: shows
--              which differences come only from the exact moment at which the program is interrupted
--      DELAY   "frame clocks": from that frame on the interrupt program starts so many clocks later
--              (36, 49, 62 ...), for the same purpose
--      SDELAY  n: the sound program's interrupt part takes 22 + 16n clocks more (7 to 20 microseconds),
--              for the same purpose
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local cpu   = machine.devices[":maincpu"]
local snd   = machine.devices[":sub"]
local sp    = cpu.spaces["program"]
local frame, script = 0, {}
local reg = {[0] = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}      -- E800, E801, E802, E000-E007
local ay = {[0] = 0, 0}
local joy2 = 0xff
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps[1] = sp:install_write_tap(0xe000, 0xe007, "latch", function(o, d)
  local b = o & 7
  if b >= 2 and b <= 6 and reg[3 + b] ~= d then log:write(string.format("%.6f latch%d %02X\n", now(), b, d)) end
  reg[3 + b] = d
end)
taps[2] = sp:install_write_tap(0xe800, 0xe803, "scroll", function(o, d)
  local b = o & 3
  if b == 3 then log:write(string.format("%.6f snd %02X\n", now(), d)) else reg[b] = d end
end)
taps[3] = snd.spaces["io"]:install_write_tap(0, 0xff, "ay", function(o, d)
  local a = o & 0xff
  if a == 0xc0 then ay[0] = d & 15 elseif a == 0x30 then ay[1] = d & 15
  elseif a == 0x40 then log:write(string.format("%.6f ay0_%X %02X\n", now(), ay[0], d))
  elseif a == 0x10 then log:write(string.format("%.6f ay1_%X %02X\n", now(), ay[1], d)) end
end)
local late, rom = tonumber(os.getenv("CYCLE") or "0"), machine.memory.regions[":maincpu"]
local dfrom, dlen = (os.getenv("DELAY") or "0 0"):match("(%d+) (%d+)"); dfrom, dlen = tonumber(dfrom), tonumber(dlen)
local sdelay = tonumber(os.getenv("SDELAY") or "0")
if sdelay > 0 then           -- jp 26 / di / exx / ex af / ld a,n / dec a / jr nz / jp 3B
  local r = machine.memory.regions[":sub"]
  for i, b in ipairs({0xf3, 0xd9, 0x08, 0x3e, sdelay, 0x3d, 0x20, 0xfd, 0xc3, 0x3b, 0x00}) do r:write_u8(0x25 + i, b) end
  for i, b in ipairs({0xc3, 0x26, 0x00}) do r:write_u8(0x37 + i, b) end
end
if late > 0 then rom:write_u8(0x8a, 0xb7) end
if os.getenv("TABLE") then
  taps[4] = sp:install_read_tap(0xe804, 0xe804, "joy2", function() return joy2 end)
  taps[5] = sp:install_read_tap(0xe800, 0xe800, "table", function(o, d) return d & 0xbf end)
end
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {joy = "INPUTS", sys = "SYSTEM", dsw = "DSW"}
local function set(k, value)
  if k == "joy2" then joy2 = value; return end
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k == "dsw" then f.user_value = value & f.mask
    else f:set_value(((value ~ f.defvalue) & f.mask) ~= 0 and 1 or 0) end      -- 1 is pressed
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
  if frame == dfrom then      -- push bc / ld b,n / djnz / pop bc / jp 4C in unused bytes
    for i, b in ipairs({0xc5, 0x06, (dlen - 23) // 13, 0x10, 0xfe, 0xc1, 0xc3, 0x4c, 0x00}) do rom:write_u8(0x392b + i, b) end
    rom:write_u8(0x39, 0x2c); rom:write_u8(0x3a, 0x39)
  end
  if frame == late then rom:write_u8(0x8a, 0xfe) end
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then
      local t = {}
      for i = 0, 10 do t[#t + 1] = string.char(reg[i]) end
      save(frame, "ram", mem(0xc000, 0x1900) .. mem(0xf000, 0x800) .. table.concat(t))
    end
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
