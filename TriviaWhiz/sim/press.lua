-- one press of a coin in MAME: env PRESS "frame mask frames"; prints credits and coins 36 frames after the release
local f0, mask, len = os.getenv("PRESS"):match("(%d+) (%d+) (%d+)")
f0, mask, len = tonumber(f0), tonumber(mask), tonumber(len)
local m = manager.machine
local sp, n = m.devices[":maincpu"].spaces["program"], 0
local p = m.ioport.ports[":IN1"]:field(mask)
for b = 0, 7 do local f = m.ioport.ports[":DSW"]:field(1 << b); if f then f.user_value = 0xfe & f.mask end end
notifier = emu.add_machine_frame_notifier(function()
  if n == f0 then p:set_value(1) end
  if n == f0 + len then p:set_value(0) end
  if n == f0 + len + 36 then print(string.format("PRESS %d %d %d credits %02x coins %02x", f0, mask, len, sp:read_u8(0x602b), sp:read_u8(0x6058))); m:exit() end
  n = n + 1
end)
