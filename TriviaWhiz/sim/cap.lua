-- MAME autoboot script, writes the same log as tb.cpp
-- env: OUT folder, FRAMES, SCRIPT file "frame name value" (in0 in1 in2 dsw), DSW, PIX every n-th picture (0 none)
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local every = tonumber(os.getenv("PIX") or "1")
local m = manager.machine
local sp, io_ = m.devices[":maincpu"].spaces["program"], m.devices[":maincpu"].spaces["io"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = every > 0 and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(2500000) end
local function tap(s, a, b, k) return s:install_write_tap(a, b, k .. a, function(o, d) log:write(string.format("%s %d %04x %02x\n", k, cyc(), o, d)) end) end
-- every memory write counts here: a sum over address and value, written down after each 1000. The stack (6780-67FF) is only counted:
-- an interrupt can come one instruction later in the core, and then another return address is there. RND: the first of 3 bytes with MAME's random bit 7
local wn, wh, ws, rnd = 0, 0, 0, tonumber(os.getenv("RND") or "0x6681")
alltap = sp:install_write_tap(0x0000, 0xffff, "all", function(o, d)
  if o >= 0x6780 and o < 0x6800 then ws = ws + 1 return end
  if o >= rnd and o < rnd + 3 then d = d & 0x7f end
  wh = (wh * 31 + o * 257 + d) & 0xffffffff; wn = wn + 1
  if wn % 1000 == 0 then log:write(string.format("W %d %d %08x %d\n", cyc(), wn, wh, ws)) end
end)
local pal = m.memory.shares[":palette"]
taps = {tap(sp, 0x0000, 0x5fff, "m"), tap(sp, 0x6800, 0xe7ff, "m"), tap(sp, 0xfc00, 0xffff, "m"), tap(io_, 0x0000, 0xffff, "i")}
local P = m.ioport.ports
local cur = {}
local function port(p, v) for b = 0, 7 do local f = P[p]:field(1 << b); if f then f:set_value((v ~ f.defvalue) >> b & 1) end end end
local function set(n, v)
  if n == "dsw" then for b = 0, 7 do local f = P[":DSW"]:field(1 << b); if f then f.user_value = v & f.mask end end
  else port(":" .. n:upper(), v) end
end
set("dsw", tonumber(os.getenv("DSW") or "0xfe"))
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {k, tonumber(v)}) end
end end
local n, due = 0, false
notifier = emu.add_machine_frame_notifier(function()
  if pix and due then pix:write((scr:pixels())) end
  log:write(string.format("F %d %d %d %d\n", cyc(), n, scr.width, scr.height))
  local t = {}; for i = 0, 1023 do t[#t + 1] = string.char(pal:read_u8(i)) end
  ram:write(sp:read_range(0x6000, 0x67ff, 8), sp:read_range(0xe800, 0xefff, 8), sp:read_range(0xf000, 0xf7ff, 8), table.concat(t))
  due = every > 0 and n % every == 0
  n = n + 1
  if script[n] then for _, s in ipairs(script[n]) do set(s[1], s[2]) end end
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
