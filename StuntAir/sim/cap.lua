-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (in2 in3 dswa dswb), as for tb
--      RAM     1 to save the memory too: C000-DFFF, F800-FBFF, sound memory, scroll, latch
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local ss    = machine.devices[":audiocpu"].spaces["program"]
local frame, script = 0, {}
local sio   = machine.devices[":audiocpu"].spaces["io"]
local lat, scroll, coin, ay = 0, 0, 0, {[0] = 0, 0}
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps[1] = sp:install_write_tap(0xf000, 0xf007, "latch", function(o, d)
  local b = o & 7
  local n = (d & 1) ~= 0 and (lat | 1 << b) or (lat & ~(1 << b))
  if n ~= lat then log:write(string.format("%.7f latch%d %02X\n", now(), b, d & 1)) end
  lat = n
end)
taps[2] = sp:install_write_tap(0xe800, 0xe800, "scroll", function(o, d) if d ~= scroll then log:write(string.format("%.7f scroll %02X\n", now(), d)) end; scroll = d end)
taps[3] = sp:install_write_tap(0xe000, 0xe000, "coin", function(o, d) if d ~= coin then log:write(string.format("%.7f coin %02X\n", now(), d)) end; coin = d end)
taps[4] = sp:install_write_tap(0xfc03, 0xfc03, "cmd", function(o, d) log:write(string.format("%.7f cmd %02X\n", now(), d)) end)
local dogs, lastdog, maxdog, odd, quiet = 0, 0, 0, {}, false
taps[5] = sp:install_read_tap(0xf003, 0xf003, "dog", function(o, d) dogs = dogs + 1; local t = now(); if t - lastdog > maxdog then maxdog = t - lastdog end; lastdog = t end)
-- addresses that MAME has nothing at, and memory that may be smaller on the board
local function note(k) return function(o, d) if quiet then return end; local s = string.format("%s %04X from %04X", k, o, (k:sub(1, 5) == "sound" and machine.devices[":audiocpu"] or machine.devices[":maincpu"]).state["PC"].value); odd[s] = (odd[s] or 0) + 1 end end
for i, r in ipairs({{0xa000,0xbfff},{0xcc00,0xcfff},{0xd400,0xd7ff},{0xdc00,0xdfff},{0xe001,0xe7ff},{0xe801,0xefff},{0xf008,0xf7ff},{0xfc00,0xfc02},{0xfc04,0xffff}}) do
  taps[#taps + 1] = sp:install_read_tap(r[1], r[2], "or" .. i, note("main read"))
  taps[#taps + 1] = sp:install_write_tap(r[1], r[2], "ow" .. i, note("main write"))
end
taps[#taps + 1] = sp:install_read_tap(0xc800, 0xcbff, "at", note("colour read"))
taps[#taps + 1] = sp:install_write_tap(0xc800, 0xcbff, "atw", function(o, d) if d > 15 then local s = string.format("colour write with high bits %02X", d); odd[s] = (odd[s] or 0) + 1 end end)
taps[#taps + 1] = sp:install_read_tap(0xf001, 0xf001, "f1", note("main read"))
taps[#taps + 1] = ss:install_read_tap(0x2000, 0x3fff, "s1", note("sound read"))
taps[#taps + 1] = ss:install_read_tap(0x4400, 0xffff, "s2", note("sound read"))
taps[#taps + 1] = ss:install_write_tap(0x4400, 0xffff, "s3", note("sound write"))
taps[#taps + 1] = sio:install_write_tap(0x00, 0xff, "ay", function(o, d)
  o = o & 255
  if o == 0x0c then ay[0] = d & 15 elseif o == 0x03 then ay[1] = d & 15
  elseif o == 0x0d then log:write(string.format("%.7f ay0_%X %02X\n", now(), ay[0], d))
  elseif o == 0x07 then log:write(string.format("%.7f ay1_%X %02X\n", now(), ay[1], d))
  else local s = string.format("sound out %02X", o); odd[s] = (odd[s] or 0) + 1 end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
-- R at the four LD A,R of the program, one less than what it reads
for _, a in ipairs({0x0ca7, 0x18e4, 0x299e, 0x320b}) do
  taps[#taps + 1] = sp:install_read_tap(a, a, "r" .. a, function() log:write(string.format("%.7f random_%04X %02X\n", now(), a - 1, machine.devices[":maincpu"].state["R"].value & 127)) end)
end
-- The controls are given to the program where it reads them: MAME takes stick directions only
-- from a real stick, a value set from here does not arrive.
local port = {in2 = 0xff, in3 = 0xff}
taps.in2 = sp:install_read_tap(0xf000, 0xf000, "in2", function() return port.in2 end)
taps.in3 = sp:install_read_tap(0xf002, 0xf002, "in3", function() return port.in3 end)
local function set(k, value)
  if port[k] then port[k] = value; return end
  if k == "reset" then if value == 1 then machine:soft_reset() end; return end
  local dips, seen = machine.ioport.ports[":" .. k:upper()], {}
  for b = 0, 7 do
    local f = dips:field(1 << b)
    if f and not seen[f.mask] then
      seen[f.mask] = true
      f.user_value = value & f.mask
    end
  end
end
local function save(n, kind, data)
  local h = assert(io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close()
end
local function mem(sp, a, n)
  local t = {}
  quiet = true
  for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end
  quiet = false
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
    if os.getenv("RAM") then save(frame, "ram", mem(sp, 0xc000, 0x2000) .. mem(sp, 0xf800, 0x400) .. mem(ss, 0x4000, 0x400) .. string.char(scroll, lat)) end
    due = frame
  end
  run(frame)
  if frame == 1 then
    local h = io.open(out .. "/palette.txt", "w"); local p = machine.palettes[":palette"]
    for i = 0, p.entries - 1 do h:write(string.format("%02d %06X\n", i, p:pen_color(i) & 0xffffff)) end; h:close()
  end
  if frame > last then
    local h = io.open(out .. "/odd.txt", "w"); h:write(string.format("watchdog reads %d, longest gap %.3f s\n", dogs, maxdog))
    for k, v in pairs(odd) do h:write(k, " ", v, "\n") end; h:close()
    log:close(); machine:exit() end
end)
