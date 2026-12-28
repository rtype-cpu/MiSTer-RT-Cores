-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port P1 P2, or W to write a number to the main memory), DSW hex value, PIX=0 no pictures
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local sp, ss = m.devices[":maincpu"].spaces["program"], m.devices[":audiocpu"].spaces["program"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(3072000) end
local function main(o, d) log:write(string.format("m %d %04x %02x\n", cyc(), o, d)) end
local function snd(o, d) log:write(string.format("s %d %04x %02x\n", cyc(), o, d)) end
taps = {
  sp:install_write_tap(0xb400, 0xb407, "b4", main), sp:install_write_tap(0xb800, 0xb807, "b8", main), sp:install_write_tap(0x8800, 0x8801, "ppi", main),
  ss:install_write_tap(0x9000, 0x97ff, "ay", snd), ss:install_write_tap(0x6000, 0x6000, "f1", snd), ss:install_write_tap(0x7000, 0x7000, "f2", snd),
}
-- SND=1: what reaches the sound processor from outside: its interrupts and what it reads from the ports of the sound chips
if os.getenv("SND") == "1" then
  local reg = {[0x9000] = 0, [0x9400] = 0}
  taps[#taps + 1] = ss:install_write_tap(0x9200, 0x9200, "sel1", function(o, d) reg[0x9000] = d end)
  taps[#taps + 1] = ss:install_write_tap(0x9600, 0x9600, "sel2", function(o, d) reg[0x9400] = d end)
  local function port(o, d) if reg[o] and reg[o] >= 14 then log:write(string.format("r %d %04x %02x\n", cyc(), o + reg[o], d)) end end
  taps[#taps + 1] = ss:install_read_tap(0x9000, 0x9000, "rd1", port)
  taps[#taps + 1] = ss:install_read_tap(0x9400, 0x9400, "rd2", port)
  taps[#taps + 1] = ss:install_read_tap(0xfff8, 0xfff8, "irq", function(o, d) log:write(string.format("i %d %04x %02x\n", cyc(), o, d)) end)
end
local P = m.ioport.ports
local v = tonumber(os.getenv("DSW") or "0", 16)
for b = 0, 5 do local f = P[":P2"]:field(1 << b); if f then f.user_value = v & f.mask end end
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, s = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(s)}) end
end end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  ram:write(sp:read_range(0x8000, 0x87ff, 8), sp:read_range(0xa000, 0xafff, 8), ss:read_range(0x8000, 0x83ff, 8), ss:read_range(0x0000, 0x007f, 8))
  if script[n] then for _, s in ipairs(script[n]) do
    if s[1] == ":W" then sp:write_u8(s[2], s[3]) else
    local f = P[s[1]]:field(s[2]); if f then f:set_value(s[3]) else print("no field", s[1], s[2]) end end
  end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
