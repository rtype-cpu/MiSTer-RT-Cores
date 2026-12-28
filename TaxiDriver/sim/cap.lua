-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (dsw0 dsw1 dsw2 p1 p2 svc), as for tb;
--              mXXXX and sXXXX set a byte in the memory of the main or second processor
--      RAM     1 to save the memory too: 8000-F3FF, F800-FFFF, scroll registers,
--              places of the objects, port C of the first 8255
--      OWN     1 with MAME's own drawing: it clears scroll registers and switches the objects off
--              by itself while the picture is hidden, and the saved registers have to show that
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local cpu   = machine.devices[":maincpu"]
local sub   = machine.devices[":sub"]
local snd   = machine.devices[":audiocpu"]
local sp, sb = cpu.spaces["program"], sub.spaces["program"]
local frame, script = 0, {}
local reg, ay = {}, {[0] = 0, 0}
for i = 0, 17 do reg[i] = 0 end
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
local function put(name, d) log:write(string.format("%.6f %s %02X\n", now(), name, d)) end
taps[1] = sp:install_write_tap(0xf400, 0xf403, "ppi0", function(o, d)
  local a = o & 3
  if a == 1 then put("main_b", d) end
  if a == 2 then reg[17] = d; put("main_c", d) end
  if a == 3 then reg[17] = 0 end
end)
taps[2] = sp:install_write_tap(0xf480, 0xf583, "places", function(o, d)
  if (o & 0x7c) ~= 0 then return end
  local n, a = ((o >> 7) & 3) - 1, o & 3
  if a < 3 then reg[8 + 3 * n + a] = d else for i = 0, 2 do reg[8 + 3 * n + i] = 0 end end
end)
taps[3] = sp:install_write_tap(0xf780, 0xf787, "scroll", function(o, d) reg[o & 7] = d; put("scroll_" .. (o & 7), d) end)
taps[4] = sb:install_write_tap(0xa000, 0xa003, "ppi1", function(o, d)
  local a = o & 3
  if a == 0 then put("second_a", d) elseif a == 2 then put("second_c", d & 15) elseif a == 3 then put("second_m", d) end
end)
taps[5] = snd.spaces["io"]:install_write_tap(0, 0xff, "ay", function(o, d)
  local a = o & 0xff
  if a <= 3 then
    local c = (a >> 1) & 1
    if (a & 1) == 1 then put(string.format("ay%d_%X", c, ay[c]), d) else ay[c] = d & 15 end
  end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = "P1", p2 = "P2", dsw0 = "DSW0", dsw1 = "DSW1", dsw2 = "DSW2", svc = "SERVCOIN"}
local function set(k, value)
  if #k == 5 then (k:sub(1, 1) == "m" and sp or sb):write_u8(tonumber(k:sub(2), 16), value) return end
  local port, seen = machine.ioport.ports[":" .. names[k]], {}
  for b = 0, 7 do
    local f = port:field(1 << b)
    if f and not seen[f.mask] then
      seen[f.mask] = true
      if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
      else f:set_value(((value ~ f.defvalue) & f.mask) ~= 0 and 1 or 0) end      -- 1 is pressed
    end
  end
end
local function save(n, kind, data)
  local h = assert(io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close()
end
local function share(name)
  local s, t = machine.memory.shares[name], {}
  for i = 0, s.size - 1 do t[#t + 1] = string.char(s:read_u8(i)) end
  return table.concat(t)
end
local function memory()
  local t = {}
  for i = 0, 17 do t[#t + 1] = string.char(reg[i]) end
  -- C800 and D000 can't be read by the program
  return sp:read_range(0x8000, 0xc7ff, 8) .. share(":vram5") .. share(":vram6") .. sp:read_range(0xd800, 0xf3ff, 8) ..
         sp:read_range(0xf800, 0xffff, 8) .. table.concat(t)
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if os.getenv("OWN") and reg[17] & 2 ~= 0 then
    for i = 2, 5 do reg[i] = 0 end
    for i = 10, 16, 3 do reg[i] = reg[i] & ~4 end
  end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then save(frame, "ram", memory()) end
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
