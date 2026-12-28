-- MAME autoboot script: a driver that looks at the picture and writes what it does as a script for cap.lua and tb
-- env: SOUT script file, LAST frame, SEED. STEER -1/1 direction of the axis
local last, seed = tonumber(os.getenv("LAST") or "3000"), tonumber(os.getenv("SEED") or "1")
local m = manager.machine
local sp, sd = m.devices[":maincpu"].spaces["program"], m.devices[":slave"].spaces["program"]
local items, vreg, vram = m.devices[":"].items
for k, v in pairs(items) do if k:match("m_videoram$") then vram = emu.item(v) elseif k:match("m_vreg$") then vreg = emu.item(v) end end
local st = {steer = 128, b1 = 0, b2 = 0, b3 = 0, coin1 = 0}
local out, frame = assert(io.open(os.getenv("SOUT"), "w")), 0
local steer = m.ioport.ports[":STEER"]:field(0xff)
dofile("/w/core/sim/pilot.lua")
taps = {sp:install_read_tap(0x2800, 0x2803, "ppi", function(o, d)
  if o == 0x2800 then return 0xd0 | (d & 15) | (st.coin1 == 0 and 0x20 or 0) elseif o == 0x2802 then return (d & 0xf0) | 8 | (7 ~ (st.b1 | st.b2 << 1 | st.b3 << 2)) end end),
  sp:install_read_tap(0x4000, 0x4000, "da", function() return 0 end), sp:install_read_tap(0x5800, 0x5800, "db", function() return 0 end),
  sp:install_read_tap(0x3800, 0x3800, "ay", function() return vreg:read(15) end)}
local function set(k, v) if st[k] ~= v then st[k] = v; out:write(string.format("%d %s %d\n", frame, k, v)); if k == "steer" then steer:set_value(v) end end end
steer:set_value(128)
emu.register_frame_done(function()
  frame = frame + 1
  if frame % 700 == 300 or frame % 700 == 320 then set("coin1", 1) elseif frame % 700 == 306 or frame % 700 == 326 then set("coin1", 0) end
  local w = {} for i = 0, 8 do w[i] = sp:read_u16(0x2080 + 2 * i) end
  if os.getenv("DUMP") and frame % (tonumber(os.getenv("DUMP"))) == 0 then local s = {} for i = 0, 8 do s[#s + 1] = string.format("%04x", w[i]) end
    print(frame, table.concat(s, " "), string.format("sec %02x prog %02x cmd %02x speed %d time %02x score %02x%02x steer %d scroll %02x", sp:read_u8(0x2095), sp:read_u8(0x20ef), sp:read_u8(0x2092), sp:read_u8(0x20c3), sp:read_u8(0x2040), sp:read_u8(0x2043), sp:read_u8(0x2044), st.steer, vreg:read(14))) end
  if os.getenv("POKE") then        -- to the other stages: extended play chosen at the end of each stage, the first stage cut short, time kept
    local function poke(a, v) sp:write_u8(a, v); out:write(string.format("%d poke %d\n", frame, a * 256 + v)) end
    local pr, ex = sp:read_u8(0x20ef), sp:read_u8(0x20b3)
    if frame == 720 then poke(0x20ef, 3) end
    if frame > 700 and pr < 2 and ex == 0 then poke(0x20b3, 0xff) elseif frame > 700 and pr > 5 and ex ~= 0 then poke(0x20b3, 0) end
    if frame > 700 and frame % 600 == 0 then poke(0x2040, 0x90) end
  end
  if DRIVE then DRIVE(w, set, frame, vram, vreg, sp) elseif frame > 400 then set("steer", (frame // 100) % 3 == 0 and 170 or (frame // 100) % 3 == 1 and 128 or 86) end
  if frame >= last then out:close(); m:exit() end
end)
