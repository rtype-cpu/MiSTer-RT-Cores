-- MAME autoboot script: everything the simulation is compared with
-- env: OUT folder, FRAMES, SCRIPT file with lines "picture name 0|1" (P1_n, P2_n: key number n of that panel, C1, C2: coins), PIX=0 no pictures
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local cpu = m.devices[":maincpu"]
local sp, so = cpu.spaces["program"], cpu.spaces["io"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(3000000) end
tap1 = so:install_write_tap(0x00, 0xff, "io", function(o, d)
  o = o & 0xff
  if o == 0x24 then if cpu.state["PC"].value == 0x3b then log:write(string.format("I %d 0 0\n", cyc())) end; return end
  log:write(string.format("m %d %x %02x\n", cyc(), o, d))
end)
tap2 = sp:install_write_tap(0x8000, 0x8001, "mcu", function(o, d) log:write(string.format("m %d %x %02x\n", cyc(), o, d)) end)
tap3 = sp:install_read_tap(0x8000, 0x8000, "answer", function(o, d) log:write(string.format("m %d r %02x\n", cyc(), d)) end)
local function field(n)
  if n == "C1" or n == "C2" then return m.ioport.ports[":COINS"]:field(tonumber(n:sub(2))) end
  local p, k = n:match("^P(%d)_(%d+)$"); p, k = tonumber(p), tonumber(k)
  local g, b = k <= 4 and 0 or k <= 10 and 1 or 2, k <= 4 and k - 1 or k <= 10 and k - 7 or k - 12
  return m.ioport.ports[":IN" .. (p - 1) * 3 + g]:field(1 << b)
end
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, v = l:match("^(%d+)%s+(%S+)%s+(%d)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {assert(field(p), p), tonumber(v)}) end
end end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix and n > 5 then pix:write((scr:pixels())) end
  ram:write(sp:read_range(0x8800, 0x8fff, 8)); ram:write(sp:read_range(0xa000, 0xa3ff, 8)); ram:write(sp:read_range(0xb000, 0xb3ff, 8))
  -- MAME reads the values given here at the next picture
  if script[n + 1] then for _, s in ipairs(script[n + 1]) do s[1]:set_value(s[2]) end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
