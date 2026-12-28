-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port IN0 IN1 IN2), DSW hex value of both switches (DSW1 DSW2), PIX=0 no pictures
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local jack = emu.romname():sub(1, 5) == "striv"
local sp, ss, si = m.devices[":maincpu"].spaces["program"], m.devices[":audiocpu"].spaces["program"], m.devices[":audiocpu"].spaces["io"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(3000000) end
local function main(o, d) log:write(string.format("m %d %04x %02x\n", cyc(), o, d)) end
local function snd(o, d) log:write(string.format("s %d %04x %02x\n", cyc(), o, d)) end
taps = {
  sp:install_write_tap(0xb400, 0xb400, "b4", main), si:install_write_tap(0x40, 0x40, "ayd", snd), si:install_write_tap(0x80, 0x80, "aya", snd),
  ss:install_write_tap(0x6000, 0x6fff, "filter", snd),
  jack and sp:install_write_tap(0xb600, 0xb61f, "pal", main) or sp:install_write_tap(0xb700, 0xb700, "b7", main),
}
-- FIXTIMER=1, Super Triv: the timer of the board, 293 Hz on bit 4 of port A of the sound chip, MAME has the command there
if os.getenv("FIXTIMER") == "1" then
  local reg = 0; taps[#taps + 1] = si:install_write_tap(0x80, 0x80, "reg", function(o, d) reg = d end)
  taps[#taps + 1] = si:install_read_tap(0x40, 0x40, "tim", function(o, d, k) if reg & 15 == 14 then return d & 0xef | (cyc() // 5120 & 1) << 4 end end)
end
-- the moments of the interrupts: first instruction of each handler
local function at(t) local c = m.devices[t == "j" and ":audiocpu" or ":maincpu"].state["PC"]; return function(o, d) if o == (t == "n" and 0x66 or 0x38) and c.value - o >= 0 and c.value - o < 2 and not (jack and t == "n") then log:write(string.format("%s %d %04x %02x\n", t, cyc(), o, d)) end end end
taps[#taps + 1] = sp:install_read_tap(0x38, 0x38, "int", at("i")); taps[#taps + 1] = sp:install_read_tap(0x66, 0x66, "nmi", at("n")); taps[#taps + 1] = ss:install_read_tap(0x38, 0x38, "sint", at("j"))
local P = m.ioport.ports
local v = tonumber(os.getenv("DSW") or "0", 16)
for i, n in ipairs({":DSW1", ":DSW2"}) do for b = 0, 7 do local f = P[n]:field(1 << b); if f then f.user_value = (i == 1 and v >> 8 or v) & f.mask end end end
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, s = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%x+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(s, 16)}) end
end end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  if jack then ram:write(sp:read_range(0x4000, 0x5fff, 8), sp:read_range(0xb800, 0xbfff, 8), ss:read_range(0x4000, 0x43ff, 8))
  else ram:write(sp:read_range(0x8000, 0x97ff, 8), sp:read_range(0xb000, 0xb0ff, 8), sp:read_range(0xb800, 0xbfff, 8), ss:read_range(0x4000, 0x43ff, 8)) end
  if script[n] then for _, s in ipairs(script[n]) do
    local f = s[1] ~= ":POKE" and P[s[1]]:field(s[2]); if s[1] == ":POKE" then sp:write_u8(s[2], s[3]) elseif f then f:set_value(s[3]) else print("no field", s[1], s[2]) end
  end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
