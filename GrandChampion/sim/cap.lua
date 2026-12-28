-- MAME autoboot script: saves what the simulation needs for a comparison.
-- env: OUT     folder for the results
--      FIRST, EVERY  save memory, registers and picture of every n-th frame
--      LAST    frame to stop at
--      SCRIPT  text file with lines "frame port value" (accel wheel dswa dswb in6), as for tb
-- The ports are replaced at the processor, so both sides read the same bytes at the same frame.
local out   = os.getenv("OUT") or "."
local last  = tonumber(os.getenv("LAST") or "1800")
local every = tonumber(os.getenv("EVERY") or "60")
local first = tonumber(os.getenv("FIRST") or every)
local machine = manager.machine
local scr   = machine.screens[":screen"]
local dev   = machine.devices
local mp, mi = dev[":maincpu"].spaces["program"], dev[":maincpu"].spaces["io"]
local sp, si = dev[":sub"].spaces["program"], dev[":sub"].spaces["io"]
local ap    = dev[":audiocpu"].spaces["program"]
local frame, script = 0, {}
local port  = {accel = 0, wheel = 0, dswa = 0, dswb = 0x45, in6 = 0x3b}
local o0, o1, comm = {}, {}, {}
for i = 0, 15 do o0[i] = 0; o1[i] = 0; comm[i] = 0 end
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
-- A reset by the watchdog starts this script again: carry on with the frame number and the same file.
local frame0 = math.floor(machine.time:as_double() / 0.0165 + 0.01)
frame = frame0
local log = assert(io.open(out .. "/writes.txt", frame0 > 0 and "a" or "w"))
log:setvbuf("line")                                              -- the script before the reset still has the file open
if frame0 > 0 then print("reset at frame " .. frame0) end
-- time in microseconds, frame, lines since the end of the picture, what, value
local t0 = frame0 * 0.0165
local function put(what, v) local t = machine.time:as_double(); log:write(string.format("%.2f %d %.1f %s %02X\n", t * 1e6, frame, (t - t0) * 16000, what, v)) end
local function wt(space, a, b, f) taps[#taps + 1] = space:install_write_tap(a, b, "w" .. #taps, f) end
local function rt(space, a, b, f) taps[#taps + 1] = space:install_read_tap(a, b, "r" .. #taps, f) end

rt(mi, 0, 0xff, function(o, d)
  o = o & 0xff
  if (o & 0x80) ~= 0 and o ~= 0x91 then return end
  local n = o & 7
  if n == 0 then return port.accel elseif n == 3 then return port.wheel elseif n == 4 then return port.dswa
  elseif n == 5 then return port.dswb elseif n == 6 then return port.in6 end
  if n == 1 then put("rcol" .. (o >> 3 & 3), d) end
end)
wt(mi, 0, 0xff, function(o, d)
  o = o & 0xff
  if (o & 0xb0) == 0 then
    o = o & 15
    if o ~= 13 then
      if o0[o] ~= d or o == 1 or o == 14 then put(string.format("m%X", o), d) end
      o0[o] = d
    end
  elseif (o & 0xb0) == 0x10 then comm[o & 3] = d; put("c" .. (o & 3), d)
  elseif (o & 0x20) ~= 0 then put(string.format("led%X", o & 12), d) end
end)
wt(si, 0, 0xff, function(o, d)
  o = o & 15
  if o1[o] ~= d then put(string.format("s%X", o), d) end
  o1[o] = d
end)
local at, ayonly = {0, 0, 0}, os.getenv("AYONLY")
wt(ap, 0x4800, 0x4807, function(o, d)
  o = o & 7
  local n = (o >= 4) and 3 or (o >= 2) and 2 or 1
  if (o & 1) == 0 then at[n] = d & 15 else put(string.format("ay%d%X", n, at[n]), d) end
  -- AYONLY: the converter stands still, so that the recording has only the three AYs
  if ayonly and n == 1 and (o & 1) == 1 and at[1] >= 14 then return 0x80 end
end)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {k, tonumber(v)}) end
  end
end
local function save(kind, f, data)
  local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, f, kind), "wb")); h:write(data); h:close()
end
local function mem(s, a, n)
  local t = {}
  for i = 0, n - 1 do t[#t + 1] = string.char(s:read_u8(a + i)) end
  return table.concat(t)
end
local function bytes(t) local r = {} for i = 0, 15 do r[#r + 1] = string.char(t[i]) end return table.concat(r) end
local function run(f) for _, s in ipairs(script[f] or {}) do port[s[1]] = s[2] end end
for f = 0, frame0 do run(f) end
-- pixels() gives the picture of the frame before, so it is saved one frame after its memory
local due
emu.register_frame_done(function()
  frame = frame + 1; t0 = machine.time:as_double()
  if frame <= frame0 + 3 then print(string.format("frame %d done at %.3f us", frame, t0 * 1e6)) end
  if due then
    local px, w, h = scr:pixels(); assert(w == 256 and h == 224, "picture size " .. w .. "x" .. h)
    save("pix", due, px); due = nil
  end
  if frame >= first and (frame - first) % every == 0 then
    -- main 4000-43FF, 4800-4BFF, 5000-53FF, 5800-58FF, sub 2000-37FF, 4000-43FF, main and sub outputs
    save("ram", frame, mem(mp, 0x4000, 0x400) .. mem(mp, 0x4800, 0x400) .. mem(mp, 0x5000, 0x400) .. mem(mp, 0x5800, 0x100)
      .. mem(sp, 0x2000, 0x1800) .. mem(sp, 0x4000, 0x400) .. bytes(o0) .. bytes(o1) .. bytes(comm))
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
