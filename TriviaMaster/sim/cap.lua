-- MAME autoboot script, writes the same log as tb.cpp
-- env: OUT folder, FRAMES, SCRIPT file "frame name value" (in0 in1 coin), DSW, PIX every n-th picture (0 none)
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local every = tonumber(os.getenv("PIX") or "1")
local m = manager.machine
local sp = m.devices[":maincpu"].spaces["program"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = every > 0 and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(3000000) end
local port = {in0 = 0xff, in1 = 0xff}
local dsw = tonumber(os.getenv("DSW") or "0x44")
local P = m.ioport.ports
for n, f in pairs(P[":DSW0"].fields) do f.user_value = dsw & f.mask end
local function bits(p, v) for n, f in pairs(P[p].fields) do if (v & f.mask) == f.mask then f:clear_value() else f:set_value(1) end end end
taps = {
  sp:install_write_tap(0x9000, 0xafff, "w", function(o, d) log:write(string.format("m %d %04x %02x\n", cyc(), o & 0xf800, d)) end),
  sp:install_write_tap(0xc000, 0xc002, "q", function(o, d) log:write(string.format("m %d %04x %02x\n", cyc(), o, d)) end),
  sp:install_read_tap(0x0066, 0x0066, "n", function(o, d) log:write(string.format("N %d\n", cyc())) end)
}
-- sets 2-5 and Trivia Genius start their random numbers from the refresh register
if m.system.name ~= "trvmstr" then taps[#taps + 1] = sp:install_read_tap(0x01e3, 0x01e3, "r", function(o, d) log:write(string.format("R %d %02x\n", cyc(), m.devices[":maincpu"].state["R"].value & 0x7f)) end) end
if os.getenv("AREA") then local f = {}
  taps[#taps + 1] = sp:install_write_tap(0x4000, 0x8fff, "a", function(o, d) f[o] = true end)
  area = f
end
local watch = tonumber(os.getenv("WATCH") or "-5")
local n, due = 0, false
if watch > 0 then
  taps[#taps + 1] = sp:install_write_tap(0x4000, 0x8fff, "W", function(o, d) if n >= watch and n < watch + 2 then log:write(string.format("W %d %04x %02x %04x\n", cyc(), o, d, m.devices[":maincpu"].state["PC"].value)) end end)
end
local ask = tonumber(os.getenv("ASK") or "-1")
if ask >= 0 then taps[#taps + 1] = sp:install_read_tap(0x1f43, 0x1f43, "k", function(o, d) sp:write_u8(0x406f, ask & 255); sp:write_u8(0x4070, ask >> 8) end) end
if os.getenv("QALL") then local f = assert(io.open(out .. "/questions.bin", "wb"))
  for q = 0, 0x1ffff do sp:write_u8(0xc002, q >> 16); sp:write_u8(0xc001, q >> 8 & 255); sp:write_u8(0xc000, q & 255); f:write(string.char(sp:read_u8(0xc000))) end; f:close() end
local coin = P[":FAKE"]:field(1)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {k, tonumber(v)}) end
end end
notifier = emu.add_machine_frame_notifier(function()
  if pix and due then pix:write((scr:pixels())) end
  log:write(string.format("F %d %d %d %d\n", cyc(), n, scr.width, scr.height))
  ram:write(sp:read_range(0x4000, 0x43ff, 8), sp:read_range(0x8000, 0x8fff, 8))
  due = every > 0 and n % every == 0
  n = n + 1
  if script[n] then for _, s in ipairs(script[n]) do
    if s[1] == "coin" then coin:set_value(s[2]) elseif s[1] == "in0" then bits(":IN0", s[2]) elseif s[1] == "in1" then bits(":IN0_COCKTAIL", s[2]) end
  end end
  if n >= frames then
    if area then local t = {}; for a in pairs(area) do t[#t + 1] = a end; table.sort(t); local s, e = nil, nil
      for _, a in ipairs(t) do if e and a == e + 1 then e = a else if s then log:write(string.format("A %04x-%04x\n", s, e)) end; s, e = a, a end end
      if s then log:write(string.format("A %04x-%04x\n", s, e)) end end
    log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
