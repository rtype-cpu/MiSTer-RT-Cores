-- MAME autoboot script, with cap.lua: saves every write into the two pictures with its time
-- env: WOUT file. 8 bytes each: clocks of 48 MHz since the start of the picture, address, value, number of the draw port
-- address FFFF: end of a picture, the first number is the picture's, value = port A of the sound chip (scroll)
dofile("/w/core/sim/cap.lua")
local m = manager.machine
local sl = m.devices[":slave"]
local wo = assert(io.open(os.getenv("WOUT"), "wb"))
local last = tonumber(os.getenv("LAST"))
local vreg
for k, v in pairs(m.devices[":"].items) do if k:match("m_vreg$") then vreg = emu.item(v) end end
local mode, n, buf, pack = 0, 0, {}, string.pack
wtaps = { sl.spaces["io"]:install_read_tap(0, 0xff, "mode", function(o, d) mode = o & 0xff end),
  sl.spaces["program"]:install_write_tap(0xc000, 0xffff, "vram", function(o, d)
    buf[#buf + 1] = pack("<I4I2BB", math.floor(m.time:as_double() * 48e6 - n * 800000 + 0.5), o & 0x3fff, d & 0xff, mode)
    if #buf > 8000 then wo:write(table.concat(buf)); buf = {} end end) }
emu.register_frame_done(function()
  n = n + 1; buf[#buf + 1] = pack("<I4I2BB", n, 0xffff, vreg:read(14), mode)
  if n >= last - 1 then wo:write(table.concat(buf)); buf = {}; wo:flush() end
end)
