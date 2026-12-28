-- MAME autoboot script: saves what the simulation is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  pictures to save, LAST is where it stops
--      SCRIPT  text file with lines "picture name value" (p1 p2 coins dsw1 dsw2), as for tb
--      RAM     1 to save the memory C000-FFFF too
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "60"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr = machine.screens[":screen"]
local sp  = machine.devices[":maincpu"].spaces["program"]
local ss  = machine.devices[":audiocpu"].spaces["program"]
local frame, script, reg = 0, {}, 0
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
taps[1] = sp:install_write_tap(0xe00c, 0xe00c, "snd", function(o, d) log:write(string.format("%.6f snd %02X\n", now(), d)) end)
taps[2] = ss:install_write_tap(0x0800, 0x0801, "ym", function(o, d)
  if (o & 1) == 1 then log:write(string.format("%.6f ym%02X %02X\n", now(), reg, d)) else reg = d end
end)
if (os.getenv("SCRIPT") or "") ~= "" then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {p1 = "e008", p2 = "e009", coins = "COINS", dsw1 = "e00a", dsw2 = "e00b"}
local function set(k, value)
  if k == "coins" then value = value << 1 | 1 end
  for _, f in pairs(machine.ioport.ports[":" .. names[k]].fields) do
    if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
    else f:set_value((value & f.mask) == 0 and 1 or 0) end      -- 1 is pressed
  end
end
local function save(n, kind, data)
  local h = assert(io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close()
end
-- not E000-E3FF: reading there takes the coin and the interrupt away from the program
local function mem(a, n) local t = {} for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end return table.concat(t) end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
local function wanted(f) return f >= first and (f - first) % every == 0 end
emu.register_frame_done(function()
  frame = frame + 1
  if wanted(frame) then
    save(frame, "pix", (scr:pixels()))
    if os.getenv("RAM") then save(frame, "ram", mem(0xc000, 0x2000) .. string.rep("\0", 0x400) .. mem(0xe400, 0x1c00)) end
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
