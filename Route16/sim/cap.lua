-- MAME autoboot script: saves what the simulation is compared with
-- env: OUT folder, EVERY frames, LAST frame, SCRIPT "frame name value" (names: dsw p1 p2, values as the board's ports; m4023: writes to RAM)
local out, every, last = os.getenv("OUT") or ".", tonumber(os.getenv("EVERY") or "60"), tonumber(os.getenv("LAST") or "1800")
local PIX = tonumber(os.getenv("PIXEVERY") or "0")
local m = manager.machine
local scr = m.screens[":screen"]
local c1, c2 = m.devices[":cpu1"].spaces["program"], m.devices[":cpu2"].spaces["program"]
local io1 = m.devices[":cpu1"].spaces["io"]
local log = assert(io.open(out .. "/writes.log", "w"))
local ram, pix = assert(io.open(out .. "/run.ram", "wb")), assert(io.open(out .. "/run.pix", "wb"))
local function now() return m.time:as_double() end
local reg, vrd = {0, 0}, {0, 0}
taps = {}
taps[1] = c1:install_write_tap(0x4800, 0x4800, "o0", function(o, d) reg[1] = d; log:write(string.format("%.7f 0 %02X\n", now(), d)) end)
taps[2] = c1:install_write_tap(0x5000, 0x5000, "o1", function(o, d) reg[2] = d; log:write(string.format("%.7f 1 %02X\n", now(), d)) end)
taps[3] = io1:install_write_tap(0x000, 0x1ff, "ay", function(o, d) log:write(string.format("%.7f %s %02X %04X\n", now(), (o & 0x100) ~= 0 and "a" or "d", d, o)) end)
taps[4] = c2:install_write_tap(0x2800, 0x2800, "dac", function(o, d) log:write(string.format("%.7f v %02X\n", now(), d)) end)
taps[5] = c1:install_read_tap(0x8000, 0xbfff, "r1", function(o, d) vrd[1] = vrd[1] + 1 end)
taps[6] = c2:install_read_tap(0x8000, 0xbfff, "r2", function(o, d) vrd[2] = vrd[2] + 1 end)
-- BPATCH: another first instruction for CPU B (it is DI, not needed after a reset): 0x03 starts it 2 clocks later, 0x0A 3, 0x09 7
-- BADDR: patch this address instead (4 with value 1 on Stratovox and Space Echo: clears one byte less at the start, CPU B 39 clocks earlier)
if os.getenv("BPATCH") then m.memory.regions[":cpu2"]:write_u8(tonumber(os.getenv("BADDR") or "0"), tonumber(os.getenv("BPATCH"))) end
local P, script, last_pc = m.ioport.ports, {}, 0
if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
end end
local function set(k, v)
  local a = k:match("^m(%x%x%x%x)$"); if a then c1:write_u8(tonumber(a, 16), v); return end
  local p = P[({dsw = ":DSW", p1 = ":P1", p2 = ":P2"})[k]]
  for b = 0, 7 do local f = p:field(1 << b)
    if f then if k == "dsw" then f.user_value = v & f.mask else f:set_value((v >> b) & 1) end end
  end
end
local function run(n) for _, s in ipairs(script) do if s.f == n then set(s.k, s.v) end end end
local function mem(s, a, n) return s:read_range(a, a + n - 1, 8) end
run(0)
local frame, due = 0, nil
emu.register_frame_done(function()
  frame = frame + 1
  if due then pix:write(string.pack("<I4", due), (scr:pixels())); due = nil end
  if frame % every == 0 then
    ram:write(string.pack("<I4", frame), mem(c1, 0x4000, 0x400), mem(c1, 0x8000, 0x4000), mem(c2, 0x8000, 0x4000), string.char(reg[1], reg[2]))
  end
  if PIX > 0 and frame % PIX == 0 then due = frame end
  run(frame)
  if frame == 1 then print(string.format("frame1 at %.7f", now())) end
  if frame >= last then print("vram reads", vrd[1], vrd[2]); log:close(); ram:close(); pix:close(); m:exit() end
end)
