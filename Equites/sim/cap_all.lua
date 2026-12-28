-- MAME autoboot script: sends every picture to the file or pipe PIPE.
-- env: WRITES (see below), PIPE, LAST (exit frame), INPUTS (frame:port:mask:len;...),
--      DIPS (port:mask:value, hex)
local m, frame, inputs = manager.machine, 0, {}
local scr, last = m.screens[":screen"], tonumber(os.getenv("LAST") or "2400")
local W = os.getenv("WRITES")
local h = not W and assert(io.open(os.getenv("PIPE"), "wb"))
for f, p, k, n in (os.getenv("INPUTS") or ""):gmatch("(%d+):(%w+):(%x+):(%d+)") do
  inputs[#inputs+1] = {f=tonumber(f), p=":"..p, m=tonumber(k,16), n=tonumber(n)}
end
-- a mask may hold several controls, such as the same button of both players
local function press(p, k, on)
  local rest = k
  for _, f in pairs(m.ioport.ports[p].fields) do
    if f.mask & k == f.mask then
      rest = rest & ~f.mask
      if on then f:set_value(1) else f:clear_value() end
    end
  end
  if rest ~= 0 then print(string.format("no control for %s %x", p, rest)) os.exit(1) end
end
for p, k, v in (os.getenv("DIPS") or ""):gmatch("(%w+):(%x+):(%x+)") do
  for _, f in pairs(m.ioport.ports[":" .. p].fields) do
    if f.mask & tonumber(k, 16) ~= 0 then f.user_value = tonumber(v, 16) & f.mask end
  end
end
-- WRITES=<folder> keeps every write in place of the pictures: main program (no work RAM, no watchdog), sound
-- program (memory C000-C0FF and ports), and the work RAM after picture LAST
taps = {}                    -- global: Lua would otherwise throw the taps away
local w, sw
if W then
  w = assert(io.open(W .. "/mame_wr.txt", "w")) sw = assert(io.open(W .. "/mame_snd.txt", "w"))
  local mp = m.devices[":maincpu"].spaces["program"]
  local function main(a, d, k)
    if a & 0xfc0000 == 0x780000 then return end
    w:write(string.format("%d %06X %d %04X\n", frame, a & 0xfffffe, (k & 0xff00 ~= 0 and 2 or 0) + (k & 0xff ~= 0 and 1 or 0), d & k))
  end
  taps[1] = mp:install_write_tap(0x080000, 0x5fffff, "w", main)
  local s = m.devices[":sound_board:audiocpu"].spaces
  taps[2] = s["program"]:install_write_tap(0xc000, 0xc0ff, "s", function(a, d) sw:write(string.format("%d w %04X %02X\n", frame, a, d)) end)
  taps[3] = s["io"]:install_write_tap(0, 0xff, "p", function(a, d) sw:write(string.format("%d io %04X %02X\n", frame, a & 255, d)) end)
end
emu.register_frame_done(function()
  frame = frame + 1
  for _, i in ipairs(inputs) do
    if frame == i.f then press(i.p, i.m, true) end
    if frame == i.f + i.n then press(i.p, i.m, false) end
  end
  if h then h:write((scr:pixels())) end
  if frame >= last then
    if h then h:close() end
    if W then
      local r = assert(io.open(W .. "/mame_ram.bin", "wb")) local mp = m.devices[":maincpu"].spaces["program"]
      for a = 0x40000, 0x40fff do r:write(string.char(mp:read_u8(a))) end
      r:close() w:close() sw:close()
    end
    m:exit()
  end
end)
