-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT file, FIRST EVERY LAST frames to save, SCRIPT file of "frame name value" lines
-- names: poke address * 256 + value (of the main processor), steer 1-255, b1 b2 b3 coin1 coin2 0/1, dswa dswb 0-255. PLAIN=1: no corrections of MAME
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "600")
local old, plain = os.getenv("OLD") == "1", os.getenv("PLAIN") == "1"
local m = manager.machine
local scr = m.screens[":screen"]
local main, draw = m.devices[":maincpu"], m.devices[":slave"]
local sp, sd = main.spaces["program"], draw.spaces["program"]
local st = {steer = 128, b1 = 0, b2 = 0, b3 = 0, coin1 = 0, coin2 = 0, dswa = 0, dswb = 0}
local items = m.devices[":"].items
local vram, vreg = nil, nil
for k, v in pairs(items) do if k:match("m_videoram$") then vram = emu.item(v) elseif k:match("m_vreg$") then vreg = emu.item(v) end end
local digits = {} for i = 0, 29 do digits[i] = 0 end
local out = assert(io.open(os.getenv("OUT"), "wb"))
local script, frame = {}, 0
if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
end end
local steer = m.ioport.ports[":STEER"]:field(0xff)
local function run(f) for _, s in ipairs(script) do if s.f == f then if s.k == 'poke' then sp:write_u8(s.v >> 8, s.v & 255) else st[s.k] = s.v end end end; steer:set_value(st.steer) end
taps = {}
taps[1] = sp:install_read_tap(0x2800, 0x2803, "ppi", function(o, d)
  local gear = 7 ~ (st.b1 | st.b2 << 1 | st.b3 << 2)
  if o == 0x2800 then
    if old then return 0xe0 | gear | (st.coin1 == 0 and 8 or 0) | (st.coin2 == 0 and 16 or 0) end
    return 0x90 | (d & 15) | (st.coin1 == 0 and 0x20 or 0) | (st.coin2 == 0 and 0x40 or 0)
  elseif o == 0x2802 and not old then return (d & 0xf0) | 8 | gear end
end)
taps[2] = sp:install_read_tap(0x4000, 0x4000, "da", function(o, d) return st.dswa end)
if not plain then
  taps[3] = sp:install_read_tap(0x5800, 0x5800, "db", function(o, d) return st.dswb end)
  taps[4] = sp:install_read_tap(0x3800, 0x3800, "ayb", function(o, d) return vreg:read(15) end)     -- port B of the sound chip
else taps[3] = sp:install_read_tap(0x5800, 0x5800, "db", function(o, d) return st.dswa end) end
taps[5] = sp:install_read_tap(0x6000, 0x6000, "dc", function(o, d) return st.dswb end)
taps[6] = sp:install_write_tap(0x5000, 0x50ff, "led", function(o, d)
  local i, j = (o >> 3) & 7, o & 7; if o < 0x5040 and i < 5 and j < 6 then digits[i * 6 + j] = d & 15 end end)
run(0)
emu.register_frame_done(function()
  frame = frame + 1
  if frame == 1 then print("time of frame 1", m.time:as_double(), vram, vreg) end
  if frame >= first and (frame - first) % every == 0 then
    local t = {} for i = 0, 29 do t[#t + 1] = string.char(digits[i]) end
    out:write(string.pack("<I4", frame), sp:read_range(0x2000, 0x23ff, 8), sd:read_range(0x4000, 0x43ff, 8), vram:read_block(0, 0x8000), table.concat(t),
      string.char(vreg:read(14), vreg:read(15)), (scr:pixels()))
  end
  run(frame)
  if frame >= last then out:close(); m:exit() end
end)
