-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port as in MAME: COINS PL1_1 ..), PIX=0 no pictures
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local sp, so = m.devices[":maincpu"].spaces["program"], m.devices[":maincpu"].spaces["io"]
local scr = m.screens[":screen"]
local vr = m.memory.shares[":vram"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(4608000) end
tap = so:install_write_tap(0x00, 0xff, "io", function(o, d) log:write(string.format("m %d %x %02x\n", cyc(), o & 7, d)) end)
local P = m.ioport.ports
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%S+)%s+(%w+)%s+(%d)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end
end end
local n = 0
local function share() local t = {}; for i = 0, 8191 do t[i + 1] = string.pack("<I4", vr:read_u32(i * 4)) end; return table.concat(t) end
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  ram:write(sp:read_range(0xc000, 0xc7ff, 8)); if n % 16 == 0 then ram:write(share()) end
  if script[n] then for _, s in ipairs(script[n]) do
    local f = P[s[1]]:field(s[2]); if f then f:set_value(s[3]) else print("no field", s[1], s[2]) end
  end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
