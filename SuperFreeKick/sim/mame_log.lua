-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask value" (port IN0 IN1 DIAL), DSW1 DSW2 hex, PIX=0 no pictures, VR pictures between two dumps of the video memory
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local main, snd = m.devices[":maincpu"], m.devices[":soundcpu"]
local mi, si = main.spaces["io"], snd.spaces["io"]
local page = m.devices[":page3"].spaces["program"]
local vspace; for k, v in pairs(m.devices[":v9938"].spaces) do vspace = v end
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("/w/core/sim/obj_tb/shrink | gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local vr = assert(io.popen("gzip -1 > " .. out .. "/vram.gz", "w"))
local VR = tonumber(os.getenv("VR") or "60")
local function cyc() return m.time:as_ticks(21477272) end
-- The random numbers come from the refresh register: B780 HL=(D027), LD A,R, A=A+L+H, L=H, H=A. R depends on the length of
-- every wait, so the simulation gets the values MAME had.
local rl, rh = 0, 0
local second, first, r15 = false, 0, 0
taps = {
  page:install_write_tap(0x3d027, 0x3d028, "random", function(o, d)
    if o == 0x3d027 then rn = d else
      local pc = main.state["PC"].value
      if pc >= 0xb780 and pc <= 0xb790 then log:write(string.format("r %d %02x %02x\n", cyc(), (d - rl - rh) & 255, d)) end
      rl, rh = rn, d
    end end),
  -- The program waits for the copy commands by looking at status 2. How often it looks depends on single cycles, so the
  -- simulation gets each answer from here and only counts where its own would have been another.
  mi:install_read_tap(0x99, 0x99, "status", function(o, d) second = false; if r15 == 2 then log:write(string.format("q %d %02x 00\n", cyc(), d)) end end),
  mi:install_write_tap(0x98, 0x9b, "vdp", function(o, d)
    if (o & 3) == 1 then if second then second = false; if d == 0x8f then r15 = first & 15 end else second = true; first = d end end
    log:write(string.format("m %d %02x %02x\n", cyc(), o & 255, d)) end),
  mi:install_write_tap(0xa0, 0xab, "ppi", function(o, d) log:write(string.format("m %d %02x %02x\n", cyc(), o & 255, d)) end),
  si:install_write_tap(0x00, 0xff, "ym", function(o, d) log:write(string.format("s %d %02x %02x\n", cyc(), o & 255, d)) end),
}
local P = m.ioport.ports
local function dip(port, v) for b = 0, 7 do local f = P[port]:field(1 << b); if f then f.user_value = v & f.mask end end end
dip(":DSW1", tonumber(os.getenv("DSW1") or "bf", 16))
dip(":DSW2", tonumber(os.getenv("DSW2") or "3b", 16))
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end
end end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  ram:write(page:read_range(0x3c000, 0x3ffff, 8))
  if n % VR == 0 then vr:write(vspace:read_range(0, 0x1ffff, 8)) end
  if script[n] then for _, s in ipairs(script[n]) do
    local f = P[s[1]]:field(s[2]); if f then f:set_value(s[3]) else print("no field", s[1], s[2]) end
  end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); vr:close(); if pix then pix:close() end; m:exit() end
end)
