-- MAME autoboot script: saves what a comparison with the board simulation needs.
-- env: OUT     folder for the results
--      LAST    frame to stop at
--      EVERY   work RAM, bitmap, colours and MAME's own picture are saved every so many frames
--      SCRIPT  text file with lines "frame port value" (9800 9801 9802 9805 9806), as for tb. The name
--              m70B4 puts the value into that byte of the work RAM instead, to reach late stages
--
-- events.bin has 8 bytes for each event: clock of the processor (32 bit), address (16 bit),
-- data, kind. Kinds: 0 write to 9000-DFFF, 1 read of A000-BFFF, 2 end of a picture (address =
-- its number), 3 write anywhere else but the work RAM, 4 read of an address where nothing is.
local out   = os.getenv("OUT") or "."
local last  = tonumber(os.getenv("LAST") or "1800")
local every = tonumber(os.getenv("EVERY") or "30")
local machine = manager.machine
local cpu   = machine.devices[":maincpu"]
local sp    = cpu.spaces["program"]
local scr   = machine.screens[":screen"]
local frame, script = 0, {}
local ev = assert(io.open(out .. "/events.bin", "wb"))
local pack, floor = string.pack, math.floor
local function put(kind, o, d)
  ev:write(pack("<I4I2BB", floor(machine.time:as_double() * 2500000 + 0.5), o & 0xffff, d & 255, kind))
end
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local function w(a, b, k) taps[#taps + 1] = sp:install_write_tap(a, b, "w" .. #taps, function(o, d) put(k, o, d) end) end
local function r(a, b, k) taps[#taps + 1] = sp:install_read_tap(a, b, "r" .. #taps, function(o, d) put(k, o, d) end) end
w(0x9000, 0xdfff, 0); w(0x0000, 0x6fff, 3); w(0x7800, 0x8fff, 3); w(0xe000, 0xffff, 3)
r(0xa000, 0xbfff, 1)
r(0x2000, 0x2fff, 4); r(0x4000, 0x6fff, 4); r(0x7800, 0x97ff, 4); r(0x9803, 0x9804, 4); r(0x9807, 0x9fff, 4); r(0xe000, 0xffff, 4)

-- NMI=1: nmi.txt has for each interrupt the picture, the return address and the clock at which its program starts
if os.getenv("NMI") then
  local h = assert(io.open(out .. "/nmi.txt", "w"))
  taps[#taps + 1] = sp:install_read_tap(0x66, 0x66, "nmi", function()
    local s = cpu.state["SP"].value
    h:write(string.format("%d %04X %d\n", frame, sp:read_u8(s) | sp:read_u8(s + 1) << 8, floor(machine.time:as_double() * 2500000 + 0.5)))
  end)
end
do  -- switches.txt: every value that the program reads from the switches, once
  local h, seen = assert(io.open(out .. "/switches.txt", "w")), {}
  taps[#taps + 1] = sp:install_read_tap(0x9800, 0x9800, "switches", function(o, d)
    if not seen[d] then seen[d] = true; h:write(string.format("%d %02X\n", frame, d)); h:flush() end
  end)
end
do  -- the palette that is built into MAME 0.276
  local h = assert(io.open(out .. "/palette.txt", "w"))
  for tag, p in pairs(machine.palettes) do
    for i = 0, p.entries - 1 do h:write(string.format("%06X\n", p:pen_color(i) & 0xffffff)) end
  end
  h:close()
end
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local function set(k, value)
  if k:sub(1, 1) == "m" then sp:write_u8(tonumber(k:sub(2), 16), value) return end
  if k == "9800" then    -- by bit: two of the switches have the same name in MAME 0.276
    for _, m in ipairs{0x01, 0x02, 0x0c, 0x30, 0xc0} do machine.ioport.ports[":9800"]:field(m).user_value = value & m end
    return
  end
  for _, f in pairs(machine.ioport.ports[":" .. k].fields) do
    f:set_value((value & f.mask) ~= 0 and 1 or 0)
  end
end
local function save(kind, data, n)
  local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, n, kind), "wb")); h:write(data); h:close()
end
local function mem(a, n)
  local t = {}
  for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end
  return table.concat(t)
end
local function share(name)
  local s, t = machine.memory.shares[name], {}
  for i = 0, s.size - 1 do t[#t + 1] = string.char(s:read_u8(i)) end
  return table.concat(t)
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1
  put(2, frame, 0)
  if due then
    local px, wd, ht = scr:pixels(); assert(wd == 256 and ht == 224, "picture size " .. wd .. "x" .. ht)
    save("pix", px, due); due = nil
  end
  if frame % every == 0 then
    save("ram", mem(0x7000, 0x800) .. share(":videoram") .. share(":colorram"), frame)
    due = frame
  end
  run(frame)
  if frame > last then ev:close(); machine:exit() end
end)
