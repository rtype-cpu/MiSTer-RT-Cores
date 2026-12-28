-- Everything of one run: bus of the main CPU, sound writes, pictures, times of the frames.
-- env: OUT prefix, LAST frame, EVERY/NEAR pictures, DSW1 DSW2, SCRIPT "frame key value" as for tb
--      (keys p1 p2 coin; coin 2 = Coin 1 of MAME, 1 = Coin 2, 3 = Service), PATCH list of address=value for the program ROM
local out, last, every, near = os.getenv("OUT"), tonumber(os.getenv("LAST")), tonumber(os.getenv("EVERY") or "50"), tonumber(os.getenv("NEAR") or "1")
local m = manager.machine; local cpu = m.devices[":maincpu"]; local mem = cpu.spaces["program"]; local snd = m.devices[":audiocpu"].spaces["program"]
local scr, ports = m.screens[":screen"], m.ioport.ports
local function each(p, g) for _, f in pairs(ports[p].fields) do g(f) end end
for _, k in ipairs{"DSW1", "DSW2"} do local v = tonumber(os.getenv(k)); each(":" .. k, function(f) if f.type_class == "dipswitch" then f.user_value = v & f.mask end end) end
for a, v in (os.getenv("PATCH") or ""):gmatch("(%x+)=(%x+)") do m.memory.regions[":maincpu"]:write_u8(tonumber(a, 16), tonumber(v, 16)) end
local ev = {}
for l in io.lines(os.getenv("SCRIPT")) do local f, k, v = l:match("^(%d+) (%w+) (%w+)"); if f then f = tonumber(f); ev[f] = ev[f] or {}; table.insert(ev[f], {k, tonumber(v)}) end end
local t, wl, tm = assert(io.open(out .. ".trace", "wb")), assert(io.open(out .. ".wr", "w")), assert(io.open(out .. ".times", "w"))
local fr, buf, n = 0, {}, 0
local function put(o, d, w) n = n + 1; buf[n] = string.pack("<I2BB", o, d, w); if n == 4096 then t:write(table.concat(buf)); n = 0; buf = {} end end
r1 = mem:install_read_tap(0, 0xffff, "r", function(o, d) if fr <= last then put(o, d, 0) end end)
w1 = mem:install_write_tap(0, 0xffff, "w", function(o, d) if fr <= last then put(o, d, 1); if o >> 12 == 9 and o ~= 0x9e00 then wl:write(string.format("%d m %04x %02x\n", fr, o, d)) end end end)
w2 = snd:install_write_tap(0x4000, 0x8fff, "s", function(o, d) wl:write(string.format("%d s %04x %02x %.6f\n", fr, o >> 12, d, m.time:as_double())) end)
nt = emu.add_machine_frame_notifier(function()
  if fr >= 60 and fr % every < near then local f = assert(io.open(string.format("%s_%05d.raw", out, fr), "wb")); f:write((scr:pixels())); f:close() end
  tm:write(string.format("%d %.9f\n", fr, m.time:as_double()))
  fr = fr + 1
  for _, e in ipairs(ev[fr] or {}) do
    if e[1] == "coin" then       if e[2] ~= 0 then held = e[2] end
      local v = e[2] ~= 0 and 1 or 0
      if held == 3 then each(":DSW1", function(f) if f.mask == 0x40 then f:set_value(v) end end)
      else each(":COINS", function(f) if f.mask == (held == 2 and 0x40 or 0x80) then f:set_value(v) end end) end
    elseif e[1] == "p1" or e[1] == "p2" then each(e[1] == "p1" and ":P1" or ":P2", function(f) f:set_value((e[2] & f.mask) ~= 0 and 1 or 0) end) end
  end
  if fr > last then t:write(table.concat(buf)); t:close(); wl:close(); tm:close(); m:exit() end
end)
