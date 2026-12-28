-- MAME autoboot script: saves what the board simulation needs for a comparison.
-- env: OUT     folder for the results
--      FRAMES  comma list of the frames to save (video RAM, sprites, latch, picture)
--      LAST    frame to stop at
--      SCRIPT  text file with lines "frame key value" (in0 in1 dial), as for tb run
local out  = os.getenv("OUT") or "."
local last = tonumber(os.getenv("LAST") or "1800")
local want = {}
for f in (os.getenv("FRAMES") or ""):gmatch("%d+") do want[tonumber(f)] = true end
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local name  = machine.system.name
local fk    = name:find("^freekick") or name:find("^countrun")
local vram, spr, out_latch = 0xd000, 0xd800, 0xe000
if fk then vram, spr, out_latch = 0xe000, 0xe800, 0xf800 end
local latch, frame, script, due = 0, 0, {}, nil
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.txt", "w"))
local function now() return machine.time:as_double() end
taps[1] = sp:install_write_tap(0xfc00, 0xfc03, "sn", function(off, data)
  log:write(string.format("%.6f sn%d %02X\n", now(), (off & 3) + 1, data & 0xff))
end)
taps[2] = sp:install_write_tap(out_latch, out_latch + 7, "latch", function(off, data)
  local bit = 1 << (off & 7)
  local new = (data & 1) ~= 0 and (latch | bit) or (latch & ~bit)
  if new ~= latch then latch = new; log:write(string.format("%.6f latch %02X\n", now(), latch)) end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local function set(tag, value)
  local p = machine.ioport.ports[":" .. tag]
  if p then for _, f in pairs(p.fields) do
    if f.is_analog then f:set_value(value)
    elseif f.type_class ~= "dipswitch" then f:set_value((value & f.mask) == 0 and 1 or 0) end
  end end
end
local function save(kind, data)
  local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, due or frame, kind), "wb")); h:write(data); h:close()
end
local function mem(a, n)
  local t = {}
  for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end
  return table.concat(t)
end
emu.register_frame_done(function()
  frame = frame + 1
  -- MAME hands out the picture one frame late: it belongs to the memory saved the frame before
  if due then
    local px, w, h = scr:pixels(); assert(w == 256 and h == 224, "picture size " .. w .. "x" .. h); save("pix", px); due = nil
  end
  if want[frame] then
    save("vram", mem(vram, 0x800)); save("spr", mem(spr, 0x100)); save("latch", string.char(latch)); due = frame
  end
  if frame == 10 then   -- the switches as MAME uses them, to compare with switches.txt
    local h = assert(io.open(out .. "/mame_switches.txt", "w"))
    for _, n in ipairs({"DSW1", "DSW2", "DSW3"}) do
      local p = machine.ioport.ports[":" .. n]; h:write(string.format("%s=0x%x ", n:lower(), p and p:read() or 0))
    end
    h:close()
  end
  for _, s in ipairs(script) do if s.f == frame then
    if s.k == "in0" then set("IN0", s.v) elseif s.k == "in1" then set("IN1", s.v) elseif s.k == "dial" then set("IN2", s.v); set("IN3", s.v) end
  end end
  if frame >= last then log:close(); machine:exit() end
end)
