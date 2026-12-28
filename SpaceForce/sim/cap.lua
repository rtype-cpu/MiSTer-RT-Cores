-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (dsw p1 p2, the ports as read), as for tb
--      RAM     1 to save the memory too
--      FUZZ    number of random pictures to make instead, with the processor held; FLIPBIT is the
--              output of the latch that turns the picture. Writes fuzz.state (for tb state=) and .pix
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr   = machine.screens[":screen"]
local sp    = machine.devices[":maincpu"].spaces["program"]
local frame, script, lat = 0, {}, 0
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
local names1 = {[0] = "code", "int", "lamps"}
taps[1] = sp:install_write_tap(0x7000, 0x700f, "io", function(o, d)
  local a = o & 15
  if a >= 8 then
    local b = a & 7
    lat = (d & 1) ~= 0 and (lat | 1 << b) or (lat & ~(1 << b))
    log:write(string.format("%.6f latch%d %02X\n", now(), b, d))
  elseif a < 3 then log:write(string.format("%.6f %s %02X\n", now(), names1[a], d)) end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = "P1", p2 = "P2", dsw = "DSW"}
local function set(k, value)
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k == "dsw" then f.user_value = value & f.mask
    elseif f.type_class == "controller" or f.type_class == "misc" or not f.is_analog then
      f:set_value(((value ~ f.defvalue) & f.mask) ~= 0 and 1 or 0)      -- 1 is pressed
    end
  end
end
local function save(n, kind, data)
  local h = assert(io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close()
end
local function mem(a, n)
  local t = {}
  for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end
  return table.concat(t)
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
local fuzz = tonumber(os.getenv("FUZZ") or "0")
if fuzz > 0 then
  local rom, cpu = machine.memory.regions[":maincpu"], machine.devices[":maincpu"]
  for i, v in ipairs({0xF3, 0xC3, 0x01, 0x00}) do rom:write_u8(i - 1, v) end    -- DI, then a jump to itself
  cpu.state["PC"].value = 0
  math.randomseed(1980)
  local h, n, bit = assert(io.open(out .. "/fuzz.state", "wb")), 0, tonumber(os.getenv("FLIPBIT") or "3")
  emu.register_frame_done(function()
    frame = frame + 1
    if frame % 4 ~= 0 then return end
    if n > 0 then save(n, "pix", (scr:pixels())) end
    if n == fuzz then h:close(); log:close(); machine:exit(); return end
    n = n + 1
    local t = {string.rep("\0", 0x400)}
    for p = 0, 2 do
      for i = 0, 0x3ff do
        local v = math.random(0, 255)
        if n % 2 == 0 and p == 0 and math.random(4) > 1 then v = 0 end          -- every other one has gaps
        t[#t + 1] = string.char(v); sp:write_u8(0x8000 + p * 0x1000 + i, v)
      end
    end
    local f = (n >> 1) & 1
    sp:write_u8(0x7008 + bit, f)
    h:write(table.concat(t), string.char(f << bit))
  end)
  return
end
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then save(frame, "ram", mem(0x4000, 0x400) .. mem(0x8000, 0x400) .. mem(0x9000, 0x400) .. mem(0xa000, 0x400) .. string.char(lat)) end
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
