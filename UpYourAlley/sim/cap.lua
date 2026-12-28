-- MAME autoboot script, writes the same log as tb.cpp
-- env: OUT folder, FRAMES, SCRIPT file "frame name value", PIX, RAM every n-th (0 none), NV start contents
-- alleymas: ADC=1 undoes MAME's change of E0CA and puts an ADC0832 on the board instead
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local pe, re = tonumber(os.getenv("PIX") or "1"), tonumber(os.getenv("RAM") or "1")
local adc = os.getenv("ADC") == "1"
local m = manager.machine
local cpu, slv = m.devices[":master"], m.devices[":slave"]
local sp, io, ss = cpu.spaces["program"], cpu.spaces["io"], slv.spaces["program"]
local scr = m.screens[":screen"]
local log = assert(_G.io.open(out .. "/log.txt", "w"))
local pix = pe > 0 and assert(_G.io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = re > 0 and assert(_G.io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
-- NOR=1: LD A,R takes a fixed number for each place, the same as in the ROM file of tools/nor.py
if os.getenv("NOR") == "1" then
  local g, c = m.memory.regions[":master"], 0
  for i = 0, g.size - 2 do if g:read_u8(i) == 0xed and g:read_u8(i + 1) == 0x5f then g:write_u8(i, 0x3e); g:write_u8(i + 1, ((i & 0x1fff) * 37 + 11) & 0x7f); c = c + 1; print(string.format("%05x %02x", i, g:read_u8(i + 1))) end end
  for i = 0, g.size - 6 do if g:read_u32(i) == 0x226fad87 and g:read_u16(i + 4) == 0xec0b then g:write_u8(i + 3, 0); g:write_u8(i + 4, 0); g:write_u8(i + 5, 0); print(string.format("random number held %05x", i)) end end
  print("LD A,R changed: " .. c)
end
local function clk() return math.floor(m.time:as_double() * 14318181.8181818 + 0.5) end
local st = {b1 = 0, b2 = 0, b3 = 0, b4 = 0, start1 = 0, start2 = 0, coin1 = 0, coin2 = 0, service = 0, y = 128, x = 128}
local ch = 0
local a_n, a_sk, a_s, a_d, a_dr = 0, 0, 0, 1, false     -- ADC0832
local function trace(s) if os.getenv("TRACE") then log:write(s) end end
taps = {
  io:install_write_tap(0x00, 0xff, "w", function(o, d)
    o = o & 255
    if o == 0xfe then ch = d & 15 end
    if o == 0xca and adc then
      a_dr = (d & 0xc0) == 0x80
      if not a_dr then a_n = 0; a_d = 1 else
        local sk = d >> 5 & 1
        if sk == 1 and a_sk == 0 then
          if a_n == 0 then a_n = d >> 4 & 1 elseif a_n < 3 then a_n = a_n + 1; if a_n == 3 then a_s = (d >> 4 & 1) == 1 and st.x or st.y end end
        elseif sk == 0 and a_sk == 1 and a_n >= 3 then
          if a_n == 3 then a_d = 0; a_n = 4 else a_d = a_s >> 7 & 1; a_s = a_s << 1 & 255 end
        end
        a_sk = sk
      end
    end
    if o >= 0xc0 and o < 0xe0 or o >= 0xf0 then log:write(string.format("m %d %02x %02x\n", clk(), o, d)) end end),
  io:install_read_tap(0x00, 0xff, "r", function(o, d)
    o = o & 255
    if o >= 0xc0 then trace(string.format("r %d %02x\n", clk(), o)) end
    if o == 0xc0 then return 0xff ~ (st.b1 << 7 | st.b4 << 6)
    elseif o == 0xc1 then return (d & 0xf1) | (0x0e ~ (st.service << 1 | st.coin2 << 2 | st.coin1 << 3))
    elseif o == 0xd0 then return 0xff ~ (st.b2 << 7 | st.b3 << 6)
    elseif o == 0xd1 then return (d & 0xf3) | (0x0c ~ (st.start2 << 2 | st.start1 << 3))
    elseif o == 0xfd then return ch == 0 and st.y or ch == 1 and st.x or 0
    elseif o == 0xc3 and adc and a_dr then return 0xfe | a_d end end),
  ss:install_write_tap(0xf803, 0xf803, "s", function(o, d) log:write(string.format("s %d f803 %02x\n", clk(), d)) end)
}
if adc then taps[#taps + 1] = sp:install_read_tap(0xe0ca, 0xe0ca, "k", function(o, d) return 0 end) end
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
