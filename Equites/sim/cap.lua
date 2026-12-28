-- MAME autoboot script: logs what the game writes to the registers and the sound
-- board, and saves the picture and video RAM on chosen frames.
-- env: OUT (folder), FRAMES (comma list), LAST (exit frame), INPUTS (frame:port:mask:len;...)
local out   = os.getenv("OUT") or "."
local last  = tonumber(os.getenv("LAST") or "3600")
local want  = {}
for f in (os.getenv("FRAMES") or ""):gmatch("%d+") do want[tonumber(f)] = true end
local m     = manager.machine
local scr   = m.screens[":screen"]
local sp    = m.devices[":maincpu"].spaces["program"]
local acpu  = m.devices[":sound_board:audiocpu"]
local asp   = acpu.spaces["program"]
local aio   = acpu.spaces["io"]
local log   = assert(io.open(out .. "/regs.txt", "w"))
local snd   = assert(io.open(out .. "/snd.txt", "w"))
local frame = 0
local taps, stat = {}, {}
local function now() return m.time:as_double() end
-- scan line, from the time: 60 pictures of 256 lines a second
local function vpos() return math.floor(now() * 60 * 256) % 256 end
local todo = {}
local function main(...) todo[#todo+1] = {0, ...} end
local function area(...) todo[#todo+1] = {1, ...} end
local main_, area_
main_ = function(name, a, b)
  taps[#taps+1] = sp:install_write_tap(a, b, name, function(off, data, mask)
    log:write(string.format("%d %.7f %s %06X %04X %04X\n", frame, now(), name, off, data & 0xffff, mask & 0xffff)) end)
end
area_ = function(name, a, b)
  taps[#taps+1] = sp:install_write_tap(a, b, name, function(off, data, mask)
    local s = stat[name]; if not s then s = {n=0, l={}, lo=off, hi=off}; stat[name] = s end
    s.n = s.n + 1; local l = vpos() // 8; s.l[l] = (s.l[l] or 0) + 1
    if off < s.lo then s.lo = off end; if off > s.hi then s.hi = off end end)
end
main("latch", 0x180000, 0x1bffff) main("scroll", 0x1c0000, 0x1c0001) main("bg", 0x380000, 0x380001) main("wdog", 0x780000, 0x780001)
main("bit", 0x580000, 0x5bffff)
area("spr", 0x100000, 0x1001ff) area("fgr", 0x080000, 0x080fff) area("bgr", 0x0c0000, 0x0c0fff) area("mcu", 0x140000, 0x1407ff)
local function sbyte(space, name, a, b)
  taps[#taps+1] = space:install_write_tap(a, b, name, function(off, data, mask)
    snd:write(string.format("%.7f %s %04X %02X\n", now(), name, off, data & 0xff)) end)
end
if m.system.name ~= "bngotime" then
sbyte(asp, "w", 0xc080, 0xc0ff) sbyte(aio, "io", 0xe0, 0xe7)
taps[#taps+1] = asp:install_read_tap(0xc000, 0xc000, "r", function(off, data) if data ~= 0 then snd:write(string.format("%.7f r %02X\n", now(), data)) end end)
end
local inputs = {}
for f, p, k, n in (os.getenv("INPUTS") or ""):gmatch("(%d+):(%w+):(%x+):(%d+)") do
  inputs[#inputs+1] = {f=tonumber(f), p=":"..p, m=tonumber(k,16), n=tonumber(n)}
end
local function field(p, k) for _, f in pairs(m.ioport.ports[p].fields) do if f.mask == k then return f end end end
local function dump(name, a, b)
  local t = {}
  for i = a, b, 2 do local w = sp:read_u16(i); t[#t+1] = string.char(w >> 8, w & 255) end
  local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, frame + 1, name), "wb")); h:write(table.concat(t)); h:close()
end
emu.register_frame_done(function()
  frame = frame + 1
  -- taps on the main processor only work once it has started
  if frame == 1 then for _, t in ipairs(todo) do if t[1] == 0 then main_(t[2], t[3], t[4]) else area_(t[2], t[3], t[4]) end end end
  for _, i in ipairs(inputs) do
    if frame == i.f then field(i.p, i.m):set_value(1) end
    if frame == i.f + i.n then field(i.p, i.m):clear_value() end
  end
  -- the picture handed out on a frame was drawn one frame earlier, so the RAM is saved then
  if want[frame + 1] then
    dump("spr", 0x100000, 0x1001ff) dump("fg", 0x080000, 0x080fff) dump("bg", 0x0c0000, 0x0c01ff)
  end
  -- FLIP=frame: from then on the game's "flip off" writes switch the flip latch on
  if frame == tonumber(os.getenv("FLIP") or "-1") then
    local r, n = m.memory.regions[":maincpu"], 0
    for i = 0, r.size - 4, 2 do if r:read_u16(i) == 0x0018 and r:read_u16(i + 2) == 0x4000 then r:write_u16(i, 0x001a); n = n + 1 end end
    print("flip writes changed: " .. n)
  end
  if want[frame] then
    local px, w, h2 = scr:pixels()
    local h = assert(io.open(string.format("%s/f%05d_pix_%dx%d.raw", out, frame, w, h2), "wb")); h:write(px); h:close()
  end
  if frame >= last then
    for n, s in pairs(stat) do
      log:write(string.format("# %s n=%d %06X-%06X lines/8:", n, s.n, s.lo, s.hi))
      for l = 0, 40 do if s.l[l] then log:write(string.format(" %d=%d", l * 8, s.l[l])) end end
      log:write("\n")
    end
    log:close() snd:close() m:exit()
  end
end)
