-- MAME autoboot script: logs what the game writes to the video, sound and system
-- registers and saves video RAM + raw picture on chosen frames.
-- When this script runs at the end of frame n, scr:pixels() still gives the picture that was
-- drawn from the memory as it was at the end of frame n-1. The files named after frame n
-- therefore hold the memory of frame n-1 and the picture read at frame n: they belong together.
-- The palette is the exception: pixels() looks the colours up when it is called, so it is saved then.
-- env: OUT (folder), FRAMES (comma list), LAST (exit frame), INPUTS (frame:port:mask:len;...)
local out   = os.getenv("OUT") or "."
local last  = tonumber(os.getenv("LAST") or "3600")
local want  = {}
for f in (os.getenv("FRAMES") or ""):gmatch("%d+") do want[tonumber(f)] = true end
local scr   = manager.machine.screens[":screen"]
local cpu   = manager.machine.devices[":maincpu"]
local sp    = cpu.spaces["program"]
local log   = assert(io.open(out .. "/regs.txt", "w"))
local ymz   = assert(io.open(out .. "/ymz.txt", "w"))
local frame = 0
local reg, stat = {}, {}
taps = {}  -- global on purpose: a local table is garbage collected after the script ends and the taps stop
-- MAME 0.276 Lua has no screen:vpos(), and time_until_vblank_start() crashes inside a tap:
-- count lines from the machine time, anchored at every vblank start (line 224 of 263)
local line, total = scr.scan_period, math.floor(scr.frame_period / scr.scan_period + 0.5)
local t0, l0 = 0, 0
local function v()
  return (l0 + math.floor((manager.machine.time:as_double() - t0) / line + 1e-3)) % total
end
-- MAME drops errors raised inside a tap without a message: print the first one
local failed = false
local function safe(fn)
  return function(off, data, mask)
    local ok, e = pcall(fn, off, data, mask)
    if not ok and not failed then failed = true print("TAP ERROR " .. tostring(e)) end
  end
end
local function bump(name, off, mask)
  local s = stat[name]
  if not s then s = {n=0, lo=off, hi=off, bytes=0, lines={}} stat[name] = s end
  s.n = s.n + 1
  if off < s.lo then s.lo = off end
  if off > s.hi then s.hi = off end
  if (mask & 0xffff) ~= 0xffff then s.bytes = s.bytes + 1 end
  local l = v() // 8; s.lines[l] = (s.lines[l] or 0) + 1
end
local function area(name, a, b)
  taps[#taps+1] = sp:install_write_tap(a, b, name, safe(function(off, data, mask) bump(name, off, mask) end))
end
local function regs(name, a, b)
  taps[#taps+1] = sp:install_write_tap(a, b, name, safe(function(off, data, mask)
    bump(name, off, mask)
    if reg[off] ~= data then
      log:write(string.format("%d %d %06X %04X %04X\n", frame, v(), off, data & 0xffff, mask & 0xffff))
      reg[off] = data
    end
  end))
end
area("obj", 0x100000, 0x103fff) area("obj2", 0x104000, 0x107fff) area("work", 0x108000, 0x10ffff)
area("pri", 0x200000, 0x23ffff) area("pal", 0x300000, 0x31ffff)
area("fg4", 0x400000, 0x403fff) area("bg4", 0x404000, 0x407fff) area("x4", 0x408000, 0x409fff)
area("line", 0x500000, 0x50ffff) area("rot", 0x600000, 0x60ffff)
area("fg8", 0x800000, 0x803fff) area("bg8", 0x804000, 0x807fff) area("x8", 0x808000, 0x809fff)
area("nv", 0x900000, 0x903fff)
regs("snd", 0xa30000, 0xa30001) regs("bank", 0xa44000, 0xa44001) regs("yrst", 0xa48000, 0xa48001)
regs("coin", 0xb00000, 0xb00001) regs("b2", 0xb20000, 0xb20001) regs("scr", 0xb40000, 0xb4003f)
regs("rotr", 0xb60000, 0xb6002f) regs("sys", 0xba0000, 0xba002f)
taps[#taps+1] = sp:install_write_tap(0xa40000, 0xa40003, "ymz", safe(function(off, data, mask)
  ymz:write(string.format("%.7f %d %02X\n", manager.machine.time:as_double(), (off >> 1) & 1, data & 0xff))
end))
-- the sample bank, as register 2 in the same log
taps[#taps+1] = sp:install_write_tap(0xa44000, 0xa44001, "ymzbank", safe(function(off, data, mask)
  ymz:write(string.format("%.7f 2 %02X\n", manager.machine.time:as_double(), data & 0xffff))
end))
taps[#taps+1] = sp:install_read_tap(0xa40000, 0xa40003, "ymzr", safe(function(off, data, mask) bump("ymzrd"..((off>>1)&1), off, mask) end))
taps[#taps+1] = sp:install_read_tap(0x900000, 0x903fff, "nvr", safe(function(off, data, mask) bump("nvrd", off, mask) end))
local inputs = {}
for f, p, m, n in (os.getenv("INPUTS") or ""):gmatch("(%d+):(%w+):(%x+):(%d+)") do
  inputs[#inputs+1] = {f=tonumber(f), p=":"..p, m=tonumber(m,16), n=tonumber(n)}
end
local function field(p, m)
  for _, f in pairs(manager.machine.ioport.ports[p].fields) do if f.mask == m then return f end end
end
local function dump(name, a, b, n)
  local t = {}
  for i = a, b, 2 do local w = sp:read_u16(i); t[#t+1] = string.char(w & 255, w >> 8) end
  local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, n, name), "wb")); h:write(table.concat(t)); h:close()
end
local hi = manager.machine.system.name ~= "rockn" and manager.machine.system.name ~= "rockna"
emu.register_frame_done(function()
  frame = frame + 1
  if frame % 1000 == 1 then print(string.format("FRAME %d time %.6f line %d", frame, manager.machine.time:as_double(), v())) end
  t0, l0 = manager.machine.time:as_double(), scr.height
  for _, i in ipairs(inputs) do
    if frame == i.f then field(i.p, i.m):set_value(1) end
    if frame == i.f + i.n then field(i.p, i.m):clear_value() end
  end
  if want[frame] then
    local px, w, hh = scr:pixels()
    local h = assert(io.open(string.format("%s/f%05d_pix_%dx%d.raw", out, frame, w, hh), "wb")); h:write(px); h:close()
    dump("pal", 0x300000, 0x31ffff, frame)
  end
  if want[frame + 1] then
    dump("obj", 0x100000, 0x103fff, frame + 1) dump("pri", 0x200000, 0x23ffff, frame + 1)
    dump("fg", hi and 0x800000 or 0x400000, hi and 0x803fff or 0x403fff, frame + 1)
    dump("bg", hi and 0x804000 or 0x404000, hi and 0x807fff or 0x407fff, frame + 1)
    dump("rot", 0x600000, 0x60ffff, frame + 1) dump("line", 0x500000, 0x50ffff, frame + 1)
    local h2 = assert(io.open(string.format("%s/f%05d_regs.txt", out, frame + 1), "w"))
    for a, d in pairs(reg) do h2:write(string.format("%06X %04X\n", a, d & 0xffff)) end
    h2:close()
  end
  if frame >= last then
    for n, s in pairs(stat) do
      log:write(string.format("# %s n=%d lo=%06X hi=%06X partial=%d lines/8:", n, s.n, s.lo, s.hi, s.bytes))
      for l = 0, 80 do if s.lines[l] then log:write(string.format(" %d=%d", l, s.lines[l])) end end
      log:write("\n")
    end
    log:close() ymz:close() manager.machine:exit()
  end
end)
