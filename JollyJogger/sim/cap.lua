-- MAME autoboot script: saves what the board simulation needs for a comparison.
-- env: OUT     folder for the results
--      FRAMES  comma list of the frames to save (memory, register, picture)
--      LAST    frame to stop at
--      SCRIPT  text file with lines "frame port value" (play sys dsw1 dsw2), as for tb
local out  = os.getenv("OUT") or "."
local last = tonumber(os.getenv("LAST") or "1800")
local want = {}
for f in (os.getenv("FRAMES") or ""):gmatch("%d+") do want[tonumber(f)] = true end
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local frame, script, misc, ayreg, pmisc = 0, {}, 0, 0, -1
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.txt", "w"))
taps[1] = sp:install_write_tap(0x8ff8, 0x8fff, "regs", function(o, d)
  local t, a = machine.time:as_double(), o & 7
  if a == 0 then ayreg = d & 15
  elseif a == 2 then log:write(string.format("%.6f ay%X %02X\n", t, ayreg, d))
  elseif a == 4 then misc = d; if d ~= pmisc then log:write(string.format("%.6f misc %02X\n", t, d)) end pmisc = d
  elseif a == 5 then log:write(string.format("%.6f coin %02X\n", t, d))
  else log:write(string.format("%.6f other%X %02X\n", t, a, d)) end
end)
local odd = {}
local function note(kind) return function(o, d) local k = string.format("%s %04X", kind, o); odd[k] = (odd[k] or 0) + 1 end end
for i, r in ipairs({{0x0000, 0x7fff}, {0x8800, 0x8ff7}, {0x9400, 0x97ff}, {0x9880, 0x9bff}, {0x9c00, 0x9fff}}) do
  taps[#taps + 1] = sp:install_write_tap(r[1], r[2], "w" .. i, note("write"))
  if i == 2 or i == 3 or i == 5 then taps[#taps + 1] = sp:install_read_tap(r[1], r[2], "r" .. i, note("read")) end
end
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {play = "INPUTS", sys = "SYSTEM", dsw1 = "DSW1", dsw2 = "DSW2"}
local function set(k, value)
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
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
    save("ram", mem(0x9000, 0x400) .. mem(0x9800, 0x100) .. mem(0xa000, 0x6000) .. string.char(misc) .. mem(0x8000, 0x800))
    due = frame
  end
  run(frame)
  if frame > last then
    for k, v in pairs(odd) do log:write("odd " .. k .. " " .. v .. "\n") end
    log:close(); machine:exit()
  end
end)
