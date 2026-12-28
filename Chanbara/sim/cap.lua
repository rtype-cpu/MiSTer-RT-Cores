-- MAME autoboot script: saves what a comparison with the core needs.
-- env: OUT folder, FIRST EVERY LAST frames for pictures and memory
--      SCRIPT text file with lines "frame port value" (dsw sys p1 p2), as for tb
--      POKE list of frame:address:value written into memory each frame from then on
local out, every, first, last = os.getenv("OUT"), tonumber(os.getenv("EVERY") or "60"), tonumber(os.getenv("FIRST") or "0"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr = machine.screens[":screen"]
local sp  = machine.devices[":maincpu"].spaces["program"]
local frame, script, reg, port = 0, {}, 0, {0, 0}
local log = assert(io.open(out .. "/writes.txt", "w"))
taps = {}   -- global, or the garbage collector removes them
taps[1] = sp:install_write_tap(0x3800, 0x3801, "ym", function(o, d)
  if o & 1 == 0 then reg = d; if d >= 0x2d and d <= 0x2f then log:write(string.format("%.6f sel %02x\n", machine.time:as_double(), d)) end
  else
    if reg == 14 then port[1] = d elseif reg == 15 then port[2] = d end
    log:write(string.format("%.6f ym0 %02x %02x\n", machine.time:as_double(), reg, d))
  end
end)
if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
end end
local names = {dsw = "DSW1", sys = "SYSTEM", p1 = "P1", p2 = "P2"}
local function set(k, value)
  if not names[k] then return end
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k == "dsw" then f.user_value = value & f.mask
    elseif not (k == "sys" and f.mask == 0x80) then f:set_value((value & f.mask) == 0 and 1 or 0) end
  end
end
-- ROMPATCH offset:hexbytes changes the program ROM in memory, for runs that must not depend on chance (README, "Play runs")
local po, pb = (os.getenv("ROMPATCH") or ""):match("(%x+):(%x+)")
if po then
  local i = tonumber(po, 16)
  for h in pb:gmatch("%x%x") do machine.memory.regions[":maincpu"]:write_u8(i, tonumber(h, 16)); i = i + 1 end
end
local poke = {}
for f, a, v in (os.getenv("POKE") or ""):gmatch("(%d+):(%w+):(%w+)") do poke[#poke + 1] = {tonumber(f), tonumber(a), tonumber(v)} end
local function run(f) for _, s in ipairs(script) do if s.f == f then
  if s.k:match("^m%x+$") then sp:write_u8(tonumber(s.k:sub(2), 16), s.v) else set(s.k, s.v) end   -- m18: byte 0018
end end end
local function mem(a, n) local t = {}; for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end return table.concat(t) end
local function save(f, kind, data) local h = assert(io.open(string.format("%s/f%05d.%s", out, f, kind), "wb")); h:write(data); h:close() end
run(0)
local due
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end      -- the picture of the frame before
  if frame >= first and (frame - first) % every == 0 then
    save(frame, "ram", mem(0, 0x1100) .. mem(0x1800, 0x400) .. string.char(port[1], port[2])); due = frame
  end
  for _, p in ipairs(poke) do if frame >= p[1] then sp:write_u8(p[2], p[3]) end end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
