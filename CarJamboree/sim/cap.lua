-- MAME autoboot script: saves what the board simulation needs for a comparison.
-- env: OUT     folder for the results
--      FRAMES  comma list of the frames to save (memory, registers, picture)
--      LAST    frame to stop at
--      SCRIPT  text file with lines "frame port value" (in1 in2 dsw), as for tb
local out  = os.getenv("OUT") or "."
local last = tonumber(os.getenv("LAST") or "1800")
local want = {}
for f in (os.getenv("FRAMES") or ""):gmatch("%d+") do want[tonumber(f)] = true end
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local sio   = machine.devices[":audiocpu"].spaces["io"]
local frame, script, reg, ay = 0, {}, {[3] = 0, [5] = 255, [6] = 0, [7] = 0}, {0, 0}
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.txt", "w"))
taps[1] = sp:install_write_tap(0x8800, 0x8fff, "regs", function(o, d)
  local a = o - 0x8800
  if a ~= 3 and d ~= reg[a] then log:write(string.format("%.6f reg%X %02X\n", machine.time:as_double(), a, d)) end
  reg[a] = d
end)
taps[2] = sp:install_write_tap(0xb800, 0xb800, "snd", function(o, d)
  if d ~= 0 then log:write(string.format("%.6f snd %02X\n", machine.time:as_double(), d)) end
end)
taps[3] = sio:install_write_tap(0x00, 0xff, "ay", function(o, d)
  local p = o & 0xff
  if p == 0x20 then ay[1] = d & 15 elseif p == 0x30 then ay[2] = d & 15
  elseif p == 0x21 or p == 0x31 then
    local n = p == 0x21 and 1 or 2
    log:write(string.format("%.6f ay%d%X %02X\n", machine.time:as_double(), n, ay[n], d))
  end
end)
do  -- the colours as MAME shows them, see lib.py
  local p, h = machine.palettes[":palette"], assert(io.open(out .. "/palette.txt", "w"))
  for i = 0, 63 do h:write(string.format("%06X\n", p:pen_color(i) & 0xffffff)) end
  h:close()
end
local odd = {}
local function note(kind) return function(o, d) local k = string.format("%s %04X", kind, o); odd[k] = (odd[k] or 0) + 1 end end
for i, r in ipairs({{0x0000, 0x7fff}, {0x9900, 0x9fff}, {0xa000, 0xb7ff}, {0xb801, 0xffff}}) do
  taps[#taps + 1] = sp:install_write_tap(r[1], r[2], "w" .. i, note("write"))
end
for i, r in ipairs({{0x8800, 0x8fff}, {0x9900, 0x9fff}, {0xa001, 0xa7ff}, {0xa801, 0xb7ff}, {0xb801, 0xffff}}) do
  taps[#taps + 1] = sp:install_read_tap(r[1], r[2], "r" .. i, note("read"))
end
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {in1 = "IN1", in2 = "IN2", dsw = "DSW"}
local function set(k, value)
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k == "dsw" then f.user_value = value & f.mask
    else f:set_value((value & f.mask) ~= 0 and 1 or 0) end
  end
end
local function save(kind, data, n)
  local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, n or frame, kind), "wb")); h:write(data); h:close()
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
  if due then
    local px, w, h = scr:pixels(); assert(w == 256 and h == 224, "picture size " .. w .. "x" .. h)
    save("pix", px, due); due = nil
  end
  if want[frame] then
    save("ram", mem(0x9000, 0x800) .. mem(0x9800, 0x100) .. string.char(reg[5], reg[6], reg[7]) .. mem(0x8000, 0x800))
    due = frame
  end
  run(frame)
  if frame > last then
    for k, v in pairs(odd) do log:write("odd " .. k .. " " .. v .. "\n") end
    log:close(); machine:exit()
  end
end)
