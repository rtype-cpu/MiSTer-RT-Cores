-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT folder, FIRST EVERY LAST frames to save, SCRIPT "frame name value" (joy1 joy2 dsw) as for tb, RAM=1 memory too
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local io    = machine.devices[":maincpu"].spaces["io"]
local snd   = machine.devices[":subcpu"].spaces["program"]
local frame, script, reg = 0, {}, {[4]=0,[5]=0,[8]=0,[9]=0,[10]=0,[3]=0}
local items = {}
for k, v in pairs(machine.devices[":"].items) do items[k:match("[^/]*$")] = v end
local vram = emu.item(items["m_vram"])
local log = assert(_G.io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps = {}   -- global, or the garbage collector removes them
taps[1] = io:install_write_tap(0x03, 0x0f, "io", function(o, d)
  o = o & 255
  if reg[o] then reg[o] = d end
  if o == 3 or o == 14 or o == 15 then log:write(string.format("%.6f m%02X %02X\n", now(), o, d)) end
end)
taps[2] = snd:install_write_tap(0x3000, 0x3003, "snd", function(o, d)
  if o ~= 0x3001 then log:write(string.format("%.6f s%d %02X\n", now(), o & 7, d)) end
end)
if os.getenv("SCRIPT") then
  for l in _G.io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local P = machine.ioport.ports
local dsw = 0xE5
local function press(port, mask, on) local f = P[port]:field(mask); if f then f:set_value(on and 1 or 0) end end
local joy = {joy1 = 0, joy2 = 0}
local function set(k, v)
  if k == "dsw" then
    dsw = v
    for b = 0, 7 do local f = P[":DSW0"]:field(1 << b); if f then f.user_value = v & f.mask end end
  else joy[k] = v end
  local any, up = joy.joy1 | joy.joy2, dsw & 4 ~= 0
  local p1 = up and any or joy.joy1
  press(":IN0", 0x80, p1 & 2 ~= 0); press(":IN0", 0x40, p1 & 1 ~= 0); press(":IN0", 0x20, p1 & 16 ~= 0)
  press(":IN0", 0x10, any & 128 ~= 0); press(":IN0", 0x08, any & 32 ~= 0); press(":IN0", 0x04, any & 64 ~= 0); press(":IN0", 0x02, any & 256 ~= 0)
  if not up then press(":IN1", 0x80, joy.joy2 & 2 ~= 0); press(":IN1", 0x40, joy.joy2 & 1 ~= 0); press(":IN1", 0x20, joy.joy2 & 16 ~= 0) end
end
local function save(n, kind, data) local h = assert(_G.io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close() end
local function mem(a, n) local t = {}; for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end; return table.concat(t) end
local function run(f) for _, s in ipairs(script) do if s.f == f then if s.k:sub(1, 4) == "poke" then sp:write_u8(tonumber(s.k:sub(5), 16), s.v) else set(s.k, s.v) end end end end
run(0)
local due       -- pixels() gives the picture of the frame before
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then
      local v = {}
      for p = 0, 2 do v[#v + 1] = vram:read_block(p * 0x3800, 0x1C00) end
      save(frame, "ram", mem(0x4000, 0x400) .. table.concat(v) .. string.char(reg[4], reg[5], reg[8], reg[9], reg[10], scr:frame_number() & 63, reg[3], 0))
    end
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
