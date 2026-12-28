-- MAME autoboot script: saves what a comparison with the core needs.
-- env: OUT folder, EVERY pictures and memory each so many frames, LAST frame to stop at
--      SCRIPT text file with lines "frame port value" (joy dsw0 dsw1 dsw2 coin), as for tb
--      POKE list of frame:address:value written into memory each frame from then on
local out, every, last = os.getenv("OUT"), tonumber(os.getenv("EVERY") or "60"), tonumber(os.getenv("LAST") or "1800")
local near = tonumber(os.getenv("NEAR") or "1")   -- so many frames around each
local machine = manager.machine
local scr = machine.screens[":screen"]
local sp  = machine.devices[":maincpu"].spaces["program"]
local ap  = machine.devices[":audiocpu"].spaces["program"]
-- env: TRACE=1: the first 96 bytes of the program's memory for every picture
local trace = os.getenv("TRACE") and assert(io.open(out .. "/trace.txt", "w"))
local frame, script, poke, ctrl = 0, {}, {}, 0
for f, a, v in (os.getenv("POKE") or ""):gmatch("(%d+):(%w+):(%w+)") do poke[#poke + 1] = {tonumber(f), tonumber(a), tonumber(v)} end
local log = assert(io.open(out .. "/writes.txt", "w"))
taps = {}   -- global, or the garbage collector removes them
taps[1] = sp:install_write_tap(0xe000, 0xe00f, "io", function(o, d)
  if o == 0xe008 then ctrl = d end
  log:write(string.format("%.6f %d 0 %04x %02x\n", machine.time:as_double(), frame, o, d))
end)
local reg = {[0] = 0, 0}
local function ym(c) return function(o, d)
  if o & 1 == 0 then reg[c] = d else log:write(string.format("%.6f ym%d %02x %02x\n", machine.time:as_double(), c, reg[c], d)) end
end end
taps[2] = ap:install_write_tap(0xa000, 0xa001, "ym1", ym(0))
taps[3] = ap:install_write_tap(0xc000, 0xc001, "ym2", ym(1))
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
end end
local names = {joy = "INPUTS", dsw0 = "DSW0", dsw1 = "DSW1", dsw2 = "DSW2", coin = "COINS"}
local function set(k, value)
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k == "coin" then if f.mask == 1 then f:set_value(value) end
    elseif k == "joy" then f:set_value((value & f.mask) == 0 and 1 or 0)
    elseif f.is_analog == false and f.type_class == "dipswitch" then f.user_value = value & f.mask end
  end
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
local function mem(a, n) local t = {}; for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end return table.concat(t) end
local function save(f, kind, data) local h = assert(io.open(string.format("%s/f%05d.%s", out, f, kind), "wb")); h:write(data); h:close() end
run(0)
local due
emu.register_frame_done(function()
  frame = frame + 1
  if trace then trace:write(frame, " "); for i = 0xc000, 0xc05f do trace:write(string.format("%02x", sp:read_u8(i))) end; trace:write("\n") end
  if due then save(due, "pix", (scr:pixels())); due = nil end     -- the picture of the frame before
  if (frame + near // 2) % every < near then save(frame, "ram", mem(0xc000, 0x2000) .. string.char(ctrl)); due = frame end
  for _, p in ipairs(poke) do if frame >= p[1] then sp:write_u8(p[2], p[3]) end end
  run(frame)
  if frame > last then log:close(); if trace then trace:close() end; machine:exit() end
end)
