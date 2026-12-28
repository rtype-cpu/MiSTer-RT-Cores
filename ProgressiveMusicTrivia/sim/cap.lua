-- MAME autoboot script, writes the same log as tb.cpp
-- env: OUT folder, FRAMES, SCRIPT file "frame name value" (in0 in1 coin), PIX every n-th picture (0 none)
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local every = tonumber(os.getenv("PIX") or "1")
local m = manager.machine
local sp = m.devices[":maincpu"].spaces["program"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = every > 0 and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(2952000) end
local port, ctl = {in0 = 0xff, in1 = 0xff}, 0
taps = {
  sp:install_write_tap(0x9000, 0xbfff, "w", function(o, d) if o == 0xb800 then ctl = d end; log:write(string.format("m %d %04x %02x\n", cyc(), o, d)) end),
  sp:install_read_tap(0xb000, 0xb000, "r", function(o, d) if ctl == 0x86 then return port.in0 elseif ctl == 0x94 then return port.in1 end end),
  sp:install_read_tap(0x1458, 0x1f15, "R", function(o, d) if o == 0x1458 or o == 0x1800 or o == 0x1cfe or o == 0x1f15 then log:write(string.format("R %d %04x %02x\n", cyc(), o, m.devices[":maincpu"].state["R"].value & 0x7f)) end end),
  sp:install_read_tap(0x0066, 0x0066, "n", function(o, d) log:write(string.format("N %d\n", cyc())) end)
}
local coin = m.ioport.ports[":COIN"]:field(1)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {k, tonumber(v)}) end
end end
local n, due = 0, false
notifier = emu.add_machine_frame_notifier(function()
  if pix and due then pix:write((scr:pixels())) end
  log:write(string.format("F %d %d %d %d\n", cyc(), n, scr.width, scr.height))
  ram:write(sp:read_range(0x8000, 0x87ff, 8), sp:read_range(0xc000, 0xc7ff, 8), sp:read_range(0xe000, 0xe7ff, 8))
  due = every > 0 and n % every == 0
  n = n + 1
  if script[n] then for _, s in ipairs(script[n]) do if s[1] == "coin" then coin:set_value(s[2]) else port[s[1]] = s[2] end end end
  if n >= frames then log:close(); ram:close(); if pix then pix:close() end; m:exit() end
end)
