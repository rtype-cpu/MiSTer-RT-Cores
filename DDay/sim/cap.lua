-- MAME autoboot script: saves what the board simulation needs for a comparison.
-- env: OUT     folder for the results
--      FRAMES  comma list of the frames to save (memory, registers, picture)
--      LAST    frame to stop at
--      POKE    list of frame:address:value to write into memory
--      SCRIPT  text file with lines "frame port value" (p1 p2 sys dsw1 dsw2), as for tb.
--              A RAM address (8000 to 8fff) in place of the port writes into the memory
--      WORK    1: save the program's own memory (8000 to 8fff) too
local out  = os.getenv("OUT") or "."
local last = tonumber(os.getenv("LAST") or "1800")
local want = {}
for f in (os.getenv("FRAMES") or ""):gmatch("%d+") do want[tonumber(f)] = true end
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local snd   = machine.devices[":audiocpu"].spaces["program"]
local frame, script, poke = 0, {}, {}
for f, a, v in (os.getenv("POKE") or ""):gmatch("(%d+):(%d+):(%d+)") do poke[#poke + 1] = {tonumber(f), tonumber(a), tonumber(v)} end
local scroll, bank, flip = 0, 0, 0
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.txt", "w"))
local function w(name, d) log:write(string.format("%.6f %s %02X\n", machine.time:as_double(), name, d)) end
taps[1] = sp:install_write_tap(0xf000, 0xf1ff, "io", function(o, d)
  w(string.format("io%03X", o & 0xfff), d)
  if o == 0xf080 then bank = d & 1 elseif o == 0xf081 then flip = d & 1 end
end)
taps[2] = sp:install_write_tap(0x9800, 0x9800, "scroll", function(o, d) scroll = d end)
taps[3] = sp:install_write_tap(0xe000, 0xe00f, "dma", function(o, d) w(string.format("dma%X", o & 15), d) end)
local reg = {0, 0}
taps[4] = snd:install_write_tap(0x3000, 0x6fff, "ay", function(o, d)
  local a = o >> 12
  if a == 4 then reg[1] = d & 15 elseif a == 6 then reg[2] = d & 15
  elseif a == 3 then w(string.format("ay1%X", reg[1]), d) elseif a == 5 then w(string.format("ay2%X", reg[2]), d) end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = "P1", p2 = "P2", sys = "SYSTEM", dsw1 = "DSW1", dsw2 = "DSW2"}
local function set(k, value)
  if k:match("^8%x%x%x$") then sp:write_u8(tonumber(k, 16), value) return end
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
    elseif f.mask ~= 0x60 then f:set_value((value & f.mask) ~= 0 and 1 or 0) end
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
  for _, p in ipairs(poke) do if p[1] == frame then sp:write_u8(p[2], p[3]) end end
  if due then
    local px, wd, ht = scr:pixels(); assert(wd == 256 and ht == 224, "picture size " .. wd .. "x" .. ht)
    local real = frame; frame = due; save("pix", px); frame = real; due = nil
  end
  if want[frame] then save("ram", mem(0x9000, 0x1000) .. string.char(scroll, bank, flip)); if os.getenv("WORK") then save("work", mem(0x8000, 0x1000)) end due = frame end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
