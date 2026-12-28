-- MAME autoboot script: everything the simulation is compared with. The controls are given at the 8255 the program reads.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port A, B, C, 1 is pressed), PIX=0 no pictures
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local main, sub = m.devices[":maincpu"], m.devices[":audiocpu"]
local mp, mi, sp, si = main.spaces["program"], main.spaces["io"], sub.spaces["program"], sub.spaces["io"]
local scr = m.screens[":screen"]
local log = assert(io.popen("gzip -1 > " .. out .. "/log.gz", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(18000000) end
local key = {A = 0, B = 0, C = 0}
-- m: main processor, s: second processor
w1 = mi:install_write_tap(0x00, 0xff, "m", function(o, d) log:write(string.format("m %d %x %02x\n", cyc(), o & 0xff, d)) end)
w2 = mp:install_write_tap(0xa980, 0xab00, "v", function(o, d) log:write(string.format("m %d %x %02x\n", cyc(), o, d)) end)
w3 = si:install_write_tap(0x00, 0xff, "s", function(o, d) log:write(string.format("s %d %x %02x\n", cyc(), o & 0xff, d)) end)
w4 = sp:install_write_tap(0x8000, 0xa001, "t", function(o, d) log:write(string.format("s %d %x %02x\n", cyc(), o, d)) end)
r1 = sp:install_read_tap(0x8000, 0x8000, "a", function(o, d) return 0xff ~ key.A end)
r2 = sp:install_read_tap(0x8001, 0x8001, "b", function(o, d) return 0xff ~ key.B end)
r3 = sp:install_read_tap(0x8002, 0x8002, "c", function(o, d) return (d & 0xf0) | (0x0f ~ key.C) end)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%S+)%s+(%w+)%s+(%d)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {p, tonumber(k, 16), v == "1"}) end
end end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  ram:write(mp:read_range(0x9000, 0x9fff, 8)); ram:write(mp:read_range(0xa000, 0xa7ff, 8)); ram:write(mp:read_range(0xb000, 0xb7ff, 8)); ram:write(sp:read_range(0x4000, 0x43ff, 8))
  if script[n] then for _, s in ipairs(script[n]) do key[s[1]] = s[3] and key[s[1]] | s[2] or key[s[1]] & ~s[2] end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
