-- MAME autoboot script, writes the same log as tb.cpp
-- env: OUT folder, FRAMES, SCRIPT file "frame name value", PIX, RAM every n-th (0 none), NV start contents
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local pe, re = tonumber(os.getenv("PIX") or "1"), tonumber(os.getenv("RAM") or "1")
local m = manager.machine
local cpu, slv = m.devices[":master"], m.devices[":slave"]
local sp, io, ss = cpu.spaces["program"], cpu.spaces["io"], slv.spaces["program"]
local scr = m.screens[":screen"]
local log = assert(_G.io.open(out .. "/log.txt", "w"))
local pix = pe > 0 and assert(_G.io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = re > 0 and assert(_G.io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function clk() return math.floor(m.time:as_double() * 14318181.8181818 + 0.5) end
local st = {start1 = 0, start2 = 0, coin1 = 0, coin2 = 0, service = 0, gas1 = 0, gas2 = 0, wheel1 = 0, wheel2 = 0}
local gray = {[0] = 0xff, 0xef, 0xcf, 0xdf, 0x9f, 0xbf, 0x3f, 0x7f}
local wh = {{0, 0, 0}, {0, 0, 0}}
local function wheel(k)     -- counter of the steps, bit 7 = left
  local w, p = wh[k], st["wheel" .. k]; local d = ((p - w[1] + 128) & 255) - 128
  if d ~= 0 then w[1] = p; w[3] = d < 0 and 128 or 0; w[2] = (w[2] + math.abs(d)) & 31 end
  return w[3] | w[2]
end
local function trace(s) if os.getenv("TRACE") then log:write(s) end end
local late, rv, rt = tonumber(os.getenv("LATE") or "0"), 0, nil   -- the sound board's answer comes LATE clocks later
taps = {
  io:install_write_tap(0x00, 0xff, "w", function(o, d)
    o = o & 255
    if o >= 0xc0 and o < 0xe0 or o >= 0xf0 then log:write(string.format("m %d %02x %02x\n", clk(), o, d)) end end),
  io:install_read_tap(0x00, 0xff, "r", function(o, d)
    o = o & 255
    if o >= 0xc0 then trace(string.format("r %d %02x\n", clk(), o)) end
    if o == 0xf2 and late > 0 then if d == rv then rt = nil; return d end; rt = rt or clk(); if clk() - rt > late then rv = d; rt = nil end; return rv end
    if o == 0xc0 then return gray[st.gas1]
    elseif o == 0xc1 then return (d & 0xf1) | (0x0e ~ (st.service << 1 | st.coin2 << 2 | st.coin1 << 3))
    elseif o == 0xd0 then return gray[st.gas2]
    elseif o == 0xd1 then return (d & 0xf3) | (0x0c ~ (st.start2 << 2 | st.start1 << 3))
    elseif o == 0xfb then return wheel(1)
    elseif o == 0xf8 then return wheel(2) end end),
  ss:install_write_tap(0xf803, 0xf803, "s", function(o, d) log:write(string.format("s %d f803 %02x\n", clk(), d)) end)
}
for tag, d in pairs(m.devices) do if tag:match("audiocpu$") then taps[#taps + 1] = d.spaces["io"]:install_write_tap(0x4000, 0x7fff, "d", function(o, d, k)
  if k == 0xff00 then o = o + 1; d = d >> 8 end; log:write(string.format("d %d %d %02x %02x\n", clk(), o >> 9 & 7, o >> 1 & 255, d & 255)) end) end end
-- SND=1: every write of the sound program to its timer chips, latches (1000-12FF) too; the chip selects move the handlers, so the tap is put back
if os.getenv("SND") then for tag, d in pairs(m.devices) do if tag:match("audiocpu$") then
  local sp = d.spaces["program"]
  sndtap = sp:install_write_tap(0x1000, 0x13ff, "p", function(o, d, k) log:write(string.format("p %d %04x %04x %04x\n", clk(), o, d, k)) end)
  local busy = false; sndnote = sp:add_change_notifier(function(m) if not busy then busy = true; sndtap:reinstall(); busy = false end end) end end end
if os.getenv("PCS") then for a in os.getenv("PCS"):gmatch("%x+") do local n = tonumber(a, 16)
  taps[#taps + 1] = sp:install_read_tap(n, n, "p" .. a, function(o, d) if cpu.state["CURPC"].value == n then log:write(string.format("P %d %s\n", clk(), a)) end end) end end
local fields = {coin1 = {":IN1", 8}, coin2 = {":IN1", 4}, service = {":IN1", 2}}
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in _G.io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {k, tonumber(v)}) end
end end
local vram
for tag, dev in pairs(m.devices) do for name, id in pairs(dev.items) do if name:match("m_video_ram") then vram = emu.item(id) end end end
local ee = m.devices[":eeprom"]
local shares = m.memory.shares
local mr, br, pr = shares[":mainram"], shares[":battery"], shares[":palette"]
local function share(s, len)
  local t = {}
  for i = 0, len - 4, 4 do t[#t + 1] = s:read_u32(i) end
  return string.pack("<" .. string.rep("I4", 256):rep(1), table.unpack(t, 1, 256)) .. (len > 1024 and share2(t, 257) or "")
end
function share2(t, i)
  local o = {}
  while i <= #t do o[#o + 1] = string.pack("<" .. string.rep("I4", 256), table.unpack(t, i, i + 255)); i = i + 256 end
  return table.concat(o)
end
local n, due = 0, false
if script[0] then for _, s in ipairs(script[0]) do st[s[1]] = s[2] end end
local function frame()
  if pix and due then pix:write((scr:pixels())) end
  log:write(string.format("F %d %d\n", clk(), n))
  if ram and n % re == 0 then ram:write(sp:read_range(0xe000, 0xefff, 8), ss:read_range(0xe000, 0xefff, 8), share(br, 0x4000), share(pr, 0x400), vram:read_block(0, 0x10000)) end
  due = pe > 0 and n % pe == 0
  n = n + 1
  if script[n] then for _, s in ipairs(script[n]) do st[s[1]] = s[2]; local f = fields[s[1]]; if f then m.ioport.ports[f[1]]:field(f[2]):set_value(s[2]) end end end
  if n >= frames then log:close(); if ram then ram:close() end; if pix then pix:close() end; m:exit() end
end
notifier = emu.add_machine_frame_notifier(function() local ok, e = pcall(frame); if not ok then print(e); m:exit() end end)
