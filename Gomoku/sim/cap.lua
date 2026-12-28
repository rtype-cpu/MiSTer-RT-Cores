-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT folder, FIRST EVERY LAST frames to save, SCRIPT "frame name value" (joy1 joy2 dsw) as for tb, RAM=1 memory too
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local frame, script, latch = 0, {}, {[1]=0,[2]=0}
local log = assert(_G.io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps = {}   -- global, or the garbage collector removes them
taps[1] = sp:install_write_tap(0x6000, 0x601f, "add",   function(o, d) log:write(string.format("%.6f a%02X %X\n", now(), o & 31, d & 15)) end)
taps[2] = sp:install_write_tap(0x6800, 0x681f, "phase", function(o, d) log:write(string.format("%.6f p%02X %X\n", now(), o & 31, d & 15)) end)
taps[3] = sp:install_write_tap(0x7000, 0x7007, "latch", function(o, d)
  o = o & 7; d = (d >> 1) & 1
  if latch[o] then latch[o] = d end
  if o > 0 then log:write(string.format("%.6f l%02X %X\n", now(), (0x7000 + o) & 31, d)) end
end)
if os.getenv("SCRIPT") then
  for l in _G.io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local P = machine.ioport.ports
local dsw = 0x1000
local function press(port, mask, on) local f = P[port]:field(mask); if f then f:set_value(on and 1 or 0) end end
local joy = {joy1 = 0, joy2 = 0}
local dir = {8, 4, 2, 1}     -- up down left right in IN0, as bits of joy
local function set(k, v)
  if k == "dsw" then
    dsw = v
    for b = 0, 7 do local f = P[":DSW"]:field(1 << b); if f then f.user_value = v & f.mask end end
    P[":IN1"]:field(0x10).user_value = (v >> 8) & 0x10
  else joy[k] = v end
  local any, up = joy.joy1 | joy.joy2, dsw & 0x1000 ~= 0
  local p1, p2 = up and any or joy.joy1, up and any or joy.joy2
  for i = 1, 4 do press(":IN0", 1 << (i - 1), p1 & dir[i] ~= 0); press(":IN0", 8 << i, p2 & dir[i] ~= 0) end
  press(":IN1", 0x01, p1 & 16 ~= 0); press(":IN1", 0x02, p2 & 16 ~= 0)
  press(":IN1", 0x04, any & 32 ~= 0); press(":IN1", 0x08, any & 64 ~= 0)
  press(":IN1", 0x40, any & 128 ~= 0); press(":IN1", 0x80, any & 256 ~= 0); press(":IN1", 0x20, any & 512 ~= 0)
end
local function save(n, kind, data) local h = assert(_G.io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close() end
local function mem(a, n) local t = {}; for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end; return table.concat(t) end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
local due       -- pixels() gives the picture of the frame before
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then save(frame, "ram", mem(0x4800, 0x1100) .. string.char(latch[1] << 1 | latch[2] << 2) .. string.rep("\0", 7)) end
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
