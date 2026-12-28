-- MAME autoboot script: saves what the board simulation needs for a comparison.
-- env: OUT     folder for the results
--      FRAMES  comma list of the frames to save (memory, registers, picture)
--      LAST    frame to stop at
--      POKE    list of frame:address:value to write into memory
--      SCRIPT  text file with lines "frame port value" (p1 p2 sys dsw1 dsw2) or
--              "frame ram address value", as for tb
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
local vreg, latch = {0, 0, 0, 0}, 0
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.txt", "w"))
local function w(name, d) log:write(string.format("%.6f %s %s\n", machine.time:as_double(), name, d)) end
taps[1] = sp:install_write_tap(0xbe00, 0xbf07, "io", function(o, d)
  if o == 0xbe00 then w("sound", string.format("%02X", d))
  elseif o & 0xff8f == 0xbe01 then
    local n = o >> 4 & 7; w("latch" .. n, d & 1); latch = latch & ~(1 << n) | (d & 1) << n
  elseif o >= 0xbf04 then vreg[o - 0xbf03] = d; w("reg" .. o - 0xbf04, string.format("%02X", d)) end
end)
local reg = {0, 0}
taps[2] = snd:install_write_tap(0x4000, 0x7fff, "ay", function(o, d)
  local a = o >> 12
  if a == 5 then reg[1] = d & 15 elseif a == 7 then reg[2] = d & 15
  else w(string.format("ay%d%X", a == 4 and 1 or 2, reg[a == 4 and 1 or 2]), string.format("%02X", d)) end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    local pf, pa, pv = l:match("^(%d+)%s+ram%s+(%w+)%s+(%w+)")
    if pf then script[#script + 1] = {f = tonumber(pf), a = tonumber(pa), v = tonumber(pv)}
    elseif f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = "P1", p2 = "P2", sys = "SYSTEM", dsw1 = "DSW1", dsw2 = "DSW2"}
local function set(k, value)
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
    else f:set_value((value & f.mask) == 0 and 1 or 0) end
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
local function run(f) for _, s in ipairs(script) do if s.f == f then if s.a then sp:write_u8(s.a, s.v) else set(s.k, s.v) end end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1
  for _, p in ipairs(poke) do if p[1] == frame then sp:write_u8(p[2], p[3]) end end
  if due then
    local px, wd, ht = scr:pixels(); assert(wd == 320 and ht == 240, "picture size " .. wd .. "x" .. ht)
    local real = frame; frame = due; save("pix", px); frame = real; due = nil
  end
  if want[frame] then save("ram", mem(0xa000, 0x1c00) .. mem(0xbc00, 0x100) .. string.char(vreg[1], vreg[2], vreg[3], vreg[4], latch)); due = frame; save("main", mem(0x8000, 0x400)) end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
