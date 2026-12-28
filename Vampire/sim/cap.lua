-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT folder, FIRST EVERY LAST frames to save, SCRIPT "frame name value"
--      names: p20F6 = change that byte of work RAM, joy1 joy2 (bits as in controls.sv) dsw1 dsw2, PIX=1 pictures, RAM=1 memory
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local snd   = machine.devices[":audiocpu"].spaces["program"]
local items = {}
for k, v in pairs(machine.devices[":"].items) do items[k:match("[^/]*$")] = v end
local function item(n) local i = items[n]; if not i then for k in pairs(items) do print("ITEM", k) end end; return emu.item(i) end
local slots, l1, l2, flags = item("m_blitter.slots"), item("m_blitter.layer_1"), item("m_blitter.layer_2"), item("m_blitter.flags")
local log = assert(_G.io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps = {}   -- global, or the garbage collector removes them
taps[1] = sp:install_write_tap(0x07f0, 0x07ff, "io", function(o, d) log:write(string.format("%.6f m%03X %02X\n", now(), o, d)) end)
taps[2] = snd:install_write_tap(0x4000, 0xefff, "snd", function(o, d) log:write(string.format("%.6f s%04X %02X\n", now(), o, d)) end)
local script = {}
if os.getenv("SCRIPT") then
  for l in _G.io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local P = machine.ioport.ports
local val = {joy1 = 0, joy2 = 0, dsw1 = 0xE0, dsw2 = 0x7F}
local function port(p, v) for b = 0, 7 do local f = P[p]:field(1 << b); if f then f:set_value(v >> b & 1) end end end
local function dips(p, v) for b = 0, 7 do local f = P[p]:field(1 << b); if f then f.user_value = v & f.mask end end end
-- pad bits: right left down up button1 button2 start1 start2 coin1 coin2
local function pad(j) return (j >> 1 & 1) << 2 | (j & 1) << 3 | (j >> 2 & 1) << 4 | (j >> 3 & 1) << 5 | (j >> 5 & 1) << 6 | (j >> 4 & 1) << 7 end
local function set(k, v)
  local a = k:match('^p(%x%x%x%x)$')
  if a then sp:write_u8(tonumber(a, 16), v); return end
  val[k] = v
  if k == "dsw1" then dips(":DSW1", v) elseif k == "dsw2" then dips(":DSW2", v) end
  local any, up = val.joy1 | val.joy2, val.dsw2 & 1 ~= 0
  port(":IN1", pad(up and any or val.joy1) | (any >> 9 & 1) | (any >> 8 & 1) << 1)
  port(":IN2", (up and 0 or pad(val.joy2)) | (any >> 7 & 1) | (any >> 6 & 1) << 1)
end
local function save(n, kind, data) local h = assert(_G.io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close() end
local function mem(a, n) local t = {}; for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end; return table.concat(t) end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
set("dsw1", val.dsw1); set("dsw2", val.dsw2); run(0)
local frame, due = 0       -- pixels() gives the picture of the frame before
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  log:write(string.format("%.6f frame %d\n", now(), frame))
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then
      save(frame, "ram", mem(0x2000, 0x2000) .. slots:read_block(0, 0x1000) .. l1:read_block(0, 0x10000) .. l2:read_block(0, 0x10000) .. string.char(flags:read(0)))
    end
    if os.getenv("PIX") then due = frame end
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
