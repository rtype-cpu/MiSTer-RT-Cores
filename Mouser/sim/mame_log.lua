-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port P1 P2 SYSTEM), DSW and HARD hex values, PIX=0 no pictures
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local sp, ss = m.devices[":maincpu"].spaces["program"], m.devices[":audiocpu"].spaces["program"]
local so = m.devices[":audiocpu"].spaces["io"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(4000000) end
taps = {
  sp:install_write_tap(0xa000, 0xa007, "latch", function(o, d) log:write(string.format("m %d %04x %02x\n", cyc(), o, d)) end),
  sp:install_write_tap(0xb800, 0xb800, "sound", function(o, d) log:write(string.format("m %d %04x %02x\n", cyc(), o, d)) end),
  -- the random number 6018 with what it was made from: 6019 counts the turns of the idle loop, 601A pictures
  sp:install_write_tap(0x6018, 0x6018, "random", function(o, d) if m.devices[":maincpu"].state["PC"].value < 0x70 then log:write(string.format("r %d %02x%02x %02x\n", cyc(), sp:read_u8(0x6019), sp:read_u8(0x601a), d)) end end),
  so:install_write_tap(0x00, 0xff, "ay", function(o, d) log:write(string.format("s %d %04x %02x\n", cyc(), o & 255, d)) end),
}
local P = m.ioport.ports
local function dip(port, v, mask) for b = 0, 7 do if mask >> b & 1 == 1 then local f = P[port]:field(1 << b); if f then f.user_value = v & f.mask end end end end
dip(":DSW", tonumber(os.getenv("DSW") or "80", 16), 0xff)
dip(":SYSTEM", tonumber(os.getenv("HARD") or "0", 16) * 0x20, 0x20)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end
end end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  ram:write(sp:read_range(0x6000, 0x6bff, 8), sp:read_range(0x9000, 0x93ff, 8), sp:read_range(0x9800, 0x9bff, 8), sp:read_range(0x9c00, 0x9fff, 8), ss:read_range(0x2000, 0x23ff, 8))
  if script[n] then for _, s in ipairs(script[n]) do
    local f = P[s[1]]:field(s[2]); if f then f:set_value(s[3]) else print("no field", s[1], s[2]) end
  end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
