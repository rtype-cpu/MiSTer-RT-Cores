-- MAME autoboot script: everything the simulation is compared with. The inputs are given here at the two ports the
-- program reads, because MAME's own input code knows one player's keys only and is wrong for set koikoi.
-- env: OUT folder, FRAMES, SYS port 9000 at rest, SCRIPT file with lines "frame name mask 0|1", PIX=0 no pictures
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local sp, so = m.devices[":maincpu"].spaces["program"], m.devices[":maincpu"].spaces["io"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(3867000) end
local idle, sys, reg, row, key = tonumber(os.getenv("SYS") or "bf", 16), 0, 0, 0, {0x1f, 0x1f, 0x1f, 0x1f, 0x1f, 0x1f, 0x1f, 0x1f}
tap1 = so:install_write_tap(0x00, 0xff, "io", function(o, d)
  o = o & 7; if o == 2 then return end
  if o == 7 then reg = d & 15 elseif o == 6 and reg == 14 then row = d end
  log:write(string.format("m %d %x %02x\n", cyc(), o, d))
end)
tap2 = sp:install_write_tap(0x9000, 0x9007, "out", function(o, d) log:write(string.format("m %d %x %02x\n", cyc(), 0x90 | (o & 7), d)) end)
tap3 = so:install_read_tap(0x00, 0xff, "keys", function(o, d)
  if (o & 7) == 3 and reg == 15 then local k = 0x1f; for i = 0, 7 do if row >> i & 1 == 0 then k = k & key[i + 1] end end; return 0xe0 | k end
end)
tap4 = sp:install_read_tap(0x9000, 0x9000, "sys", function(o, d) return idle ~ sys end)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%S+)%s+(%w+)%s+(%d)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {p, tonumber(k, 16), v == "1"}) end
end end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  ram:write(sp:read_range(0x6000, 0x67ff, 8)); ram:write(sp:read_range(0x7000, 0x77ff, 8))
  if script[n] then for _, s in ipairs(script[n]) do
    if s[1] == "SYS" then sys = s[3] and sys | s[2] or sys & ~s[2]
    else local i = (tonumber(s[1]:sub(2, 2)) - 1) * 4 + tonumber(s[1]:sub(4, 4)); key[i] = s[3] and key[i] & ~s[2] or key[i] | s[2] end
  end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
