-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (p1 p2 start dsw1 dsw2 coin), as for tb
--      FREE    1 for the program of free_image.py
--      SHIFT   start the sound program later, see below
--      WATCH   1 to count interrupts, starts and messages, as watch=1 of tb does
--      STEP    see the end
--      RAM     1 to save the memory of each picture and of the one before too (C000-FFFF; D600-D61F and D700 hold what was written)
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local snd   = machine.devices[":t5182:t5182_z80"].spaces["io"]
local frame, script = 0, {}
local reg, lat, ym = {}, 0, 0
for i = 0, 31 do reg[i] = 0 end
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps[1] = sp:install_write_tap(0xd700, 0xd700, "out", function(o, d) lat = d; log:write(string.format("%.6f out %02X\n", now(), d)) end)
taps[2] = sp:install_write_tap(0xd600, 0xd61f, "regs", function(o, d)
  local a = o & 31; reg[a] = d
  if a == 0x17 or a == 0x06 then log:write(string.format("%.6f scr%02X %02X\n", now(), a, d)) end
end)
taps[3] = snd:install_write_tap(0, 1, "ym", function(o, d)
  if (o & 1) == 1 then log:write(string.format("%.6f ym_%02X %02X\n", now(), ym, d)) else ym = d end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = ":P1", p2 = ":P2", start = ":START", dsw1 = ":DSW1", dsw2 = ":DSW2", coin = ":t5182:T5182_COIN"}
local function set(k, value)
  for _, f in pairs(machine.ioport.ports[names[k]].fields) do
    if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
    elseif k ~= "start" or (f.mask & 0x30) ~= 0 then f:set_value(((value ~ f.defvalue) & f.mask) ~= 0 and 1 or 0) end      -- 1 is pressed
  end
end
local function save(n, kind, data)
  local h = assert(io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close()
end
local function mem()
  local t = {}
  for i = 0xc000, 0xffff do
    local v = (i >= 0xd400 and i < 0xd800) and 0 or sp:read_u8(i)
    if i >= 0xd600 and i < 0xd620 then v = reg[i & 31] elseif i == 0xd700 then v = lat end
    t[#t + 1] = string.char(v)
  end
  return table.concat(t)
end
local function pal()
  local t = {}
  for i = 0xd000, 0xd3ff do t[#t + 1] = string.char(sp:read_u8(i)) end
  return table.concat(t)
end
local count = {}
if os.getenv("WATCH") then
  local function watch(space, a, name) count[name] = 0; taps[name] = space:install_read_tap(a, a, name, function() count[name] = count[name] + 1 end) end
  local main, sound = machine.devices[":maincpu"].spaces["opcodes"] or sp, machine.devices[":t5182:t5182_z80"].spaces["program"]
  watch(main, 0x10, "RST 10 run"); watch(main, 8, "RST 08 run"); watch(main, 0, "main starts")
  watch(sound, 0x38, "sound interrupts run"); watch(sound, 0, "sound starts")
  local waiting = false; count["messages to sound"] = 0; count["messages lost"] = 0
  taps.msg = sp:install_write_tap(0xd710, 0xd710, "msg", function()
    count["messages to sound"] = count["messages to sound"] + 1; if waiting then count["messages lost"] = count["messages lost"] + 1 end; waiting = true
  end)
  taps.clear = snd:install_write_tap(0x13, 0x13, "clear", function() waiting = false end)
end
if os.getenv("FREE") then       -- see free_image.py
  local ops = machine.memory.shares[":decrypted_opcodes"]
  ops:write_u8(0x6856, 0x21); ops:write_u8(0x6872, 0xaf)
  for _, a in ipairs({0x3fc5, 0x45e3, 0x50c6, 0x50cc, 0x50fa, 0x6140}) do ops:write_u8(a, 0x3c); ops:write_u8(a + 1, 0) end
  local rom = machine.memory.regions[":maincpu"]
  for _, a in ipairs({0x14c1c, 0x15039, 0x150b0, 0x15158}) do assert(rom:read_u16(a) == 0x5fed); rom:write_u8(a, 0x3c); rom:write_u8(a + 1, 0) end
  for _, a in ipairs({0x592, 0x593, 0x594, 0x59a}) do machine.memory.regions[":t5182:cpu"]:write_u8(a, 0) end
end
local shift = tonumber(os.getenv("SHIFT") or "0")
if shift > 0 then              -- the sound program starts 5.9 us later for each step, MAME against itself
  machine.memory.regions[":t5182:cpu"]:write_u8(0x15f, 0x42 + shift)
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due, stop
emu.register_frame_done(function()
  frame = frame + 1
  if due then
    save(due, "pix", (scr:pixels()))                                         -- with the colours of this moment
    if os.getenv("RAM") then save(due, "pal", pal()) end
    due = nil
  end
  if frame >= first and (frame - first) % every == 0 then
    due = frame
  end
  if os.getenv("RAM") and frame >= first - 1 and ((frame - first) % every == 0 or (frame - first + 1) % every == 0) then save(frame, "ram", mem()) end
  run(frame)
  if frame >= last then stop = true end
  if frame > last then
    for k, v in pairs(count) do print(k .. ": " .. v) end
    log:close(); machine:exit()
  end
end)
-- MAME lets each processor run on its own for long stretches, and the two wait for each other
-- here. A timer that is always about to fire makes it switch between them every 5 us.
local step = tonumber(os.getenv("STEP") or "0.000005")
if step > 0 then coroutine.wrap(function() while not stop do emu.wait(step) end end)() end
