-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT folder, FIRST EVERY LAST frames to save, SCRIPT file of "frame name value" lines, PIX=1 pictures
-- names: steer 0-63, pedal 0-29, gear 0/1, coin 0/1, dsw 0-255
local out = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local m = manager.machine
local scr = m.screens[":screen"]
local cpu = m.devices[":maincpu"]
local sp, io = cpu.spaces["program"], cpu.spaces["io"]
local frame, script = 0, {}
local st
local log = assert(_G.io.open(out .. "/io.log", "w"))
taps = {}
taps[1] = io:install_write_tap(0x00, 0xff, "iow", function(o, d)
  log:write(string.format("%d %.6f %02X %02X\n", frame, m.time:as_double(), o & 255, d))
  if (o & 255) == 0 and st.snd1 then return st.snd1 end         -- sound tests: the script plays the sound ports
  if (o & 255) == 1 and st.snd2 then return st.snd2 end
end)
taps[2] = sp:install_write_tap(0x7f00, 0x7f17, "led", function(o, d)
  log:write(string.format("%d %.6f %04X %02X\n", frame, m.time:as_double(), o, d)) end)
if os.getenv("SCRIPT") then
  for l in _G.io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
-- steering and pedal are given to the program as the encoder code, past MAME's own dial handling
local gray = {[0]=0x3f,0x3e,0x3c,0x3d,0x39,0x38,0x3a,0x3b,0x33,0x32,0x30,0x31,0x35,0x34,0x36,0x37,
 0x27,0x26,0x24,0x25,0x21,0x20,0x22,0x23,0x2b,0x2a,0x28,0x29,0x2d,0x2c,0x2e,0x2f,
 0x0f,0x0e,0x0c,0x0d,0x09,0x08,0x0a,0x0b,0x03,0x02,0x00,0x01,0x05,0x04,0x06,0x07,
 0x17,0x16,0x14,0x15,0x11,0x10,0x12,0x13,0x1b,0x1a,0x18,0x19,0x1d,0x1c,0x1e,0x1f}
st = {steer=0, pedal=0, gear=0, coin=0, dsw=0x28}
taps[3] = io:install_read_tap(0x00, 0xff, "ior", function(o, d)
  o = o & 255
  if o == 0 then return gray[st.steer & 63] elseif o == 1 then return gray[(st.pedal + 2) & 63] & 0x1f
  elseif o == 3 then return st.dsw
  elseif o == 4 then return 0x03 | (st.gear == 0 and 4 or 0) | (st.coin == 0 and 8 or 0) end
  log:write(string.format("%d odd read %02X\n", frame, o))
end)
local function save(n, kind, data) local h = assert(_G.io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close() end
local function run(f) for _, s in ipairs(script) do if s.f == f then
  local a = s.k:match("^poke(%x+)$")
  if a then sp:write_u8(tonumber(a, 16), s.v) else st[s.k] = s.v end end end end
run(0)
local due
emu.register_frame_done(function()
  frame = frame + 1
  log:write(string.format("%d %.6f F\n", frame, m.time:as_double()))
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if os.getenv("PIX") and frame >= first and (frame - first) % every == 0 then
    save(frame, "ram", sp:read_range(0x2000, 0x21ff, 8)); due = frame end
  run(frame)
  if frame > last then log:close(); m:exit() end
end)
