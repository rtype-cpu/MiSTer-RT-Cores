-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port INPUTS EXTRA; 1 = pressed), DSW hex "1122" for DSW0 and DSW1,
--      PIX=0 no pictures, AUTO="first last seed": frames in which the stick moves by itself, SHOTS "n n n"
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local cpu = m.devices[":maincpu"]
local sp, io = cpu.spaces["program"], cpu.spaces["io"]
local scr = m.screens[":screen"]
local log = assert(_G.io.open(out .. "/log.txt", "w"))
local rin = assert(_G.io.open(out .. "/reads.bin", "wb"))
local pix = os.getenv("PIX") ~= "0" and assert(_G.io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(_G.io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(3500000) end
print("start", cyc())
local P = m.ioport.ports
for name, port in pairs(P) do for fn, f in pairs(port.fields) do print(name, fn, string.format("%02x", f.mask), f.defvalue) end end
local coin2 = false   -- the second coin input, which MAME does not know
taps = {
  io:install_write_tap(0x00, 0xff, "io", function(o, d) log:write(string.format("m %d %02x %02x\n", cyc(), o & 255, d)) end),
  io:install_read_tap(0x16, 0x1c, "in", function(o, d) o = o & 255; if o == 0x1c and coin2 then d = d | 2 end; if o == 0x16 or o == 0x18 or o == 0x1c then rin:write(string.char(o, d & 255)) end; return d end),
  -- the unknown speech chip says "ready" on port A of the second sound chip; MAME has nothing there and reads 0. With as_mame=1 the core is always ready
  io:install_read_tap(0x08, 0x08, "ready", function(o, d) return d | 1 end),
  sp:install_read_tap(0x0066, 0x0066, "nmi", function(o, d) log:write(string.format("N %d 0 0\n", cyc())) end),
}
local function dip(port, v) for b = 0, 7 do local f = P[port]:field(1 << b); if f then f.user_value = v & f.mask end end end
local d = tonumber(os.getenv("DSW") or "0000", 16)
dip(":DSW0", d >> 8); dip(":DSW1", d & 255)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in _G.io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end
end end
local function key(port, mask, v) if port == ":INPUTS" and mask == 2 then coin2 = v == 1; return end; local f = P[port]:field(mask); if f then f:set_value(v) else print("no field", port, mask) end end
local shots = {} for s in string.gmatch(os.getenv("SHOTS") or "", "%d+") do shots[tonumber(s)] = true end
local a0, a1, seed = (os.getenv("AUTO") or ""):match("(%d+) (%d+) (%d+)")
if a0 then a0, a1 = tonumber(a0), tonumber(a1); math.randomseed(tonumber(seed)) end
local dir, left = nil, 0
local function auto(n)
  if left > 0 then left = left - 1; return end
  if dir then key(":EXTRA", dir, 0) end
  dir = ({4, 8, 16, 32})[math.random(4)]; left = 10 + math.random(50); key(":EXTRA", dir, 1)
end
local help = tonumber(os.getenv("HELP") or "0")
local function poke(n, a, v) if sp:read_u8(a) ~= v then sp:write_u8(a, v); log:write(string.format("K %d %04x %02x\n", n, a, v)) end end
local function aid(n)
  if sp:read_u8(0xf802) & 1 == 0 then return end
  if help == 2 and sp:read_u8(0xfd27) == 1 then poke(n, 0xfd27, 2) end
  if sp:read_u8(0xf92b) == 1 then poke(n, 0xf92b, 3) end
  -- the house: the task that waits for the player to take the object, to open the door and to leave gets what it waits for
  local w = sp:read_u8(0xf8ff)
  if sp:read_u8(0xf800) == 3 and n % 64 == 0 and sp:read_u8(0xf8d6) & 0x40 ~= 0 and (sp:read_u8(0xf8d3) | sp:read_u8(0xf8d7)) & 0x40 == 0 and (w == 2 or w == 3 or w == 0) then
    if w == 3 then poke(n, 0xfd82, 0) elseif w == 2 then poke(n, 0xf800, 0) end
    poke(n, 0xf8ff, w == 0 and 5 or w)
    poke(n, 0xf8d3, sp:read_u8(0xf8d3) | 0x40); poke(n, 0xf8d4, sp:read_u8(0xf8d4) & 0xbf); poke(n, 0xf8d5, sp:read_u8(0xf8d5) & 0xbf)
  end
end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if n == 3 then print("screen", scr.width, scr.height, scr.refresh, #scr:pixels()) end
  if pix then pix:write((scr:pixels())) end
  local v, c = m.memory.shares[":videoram"], m.memory.shares[":colorram"]
  local t = {} for i = 0, 255 do t[#t + 1] = string.char(v:read_u8(i)) end for i = 0, 255 do t[#t + 1] = string.char(c:read_u8(i)) end
  ram:write(sp:read_range(0xf800, 0xffff, 8), table.concat(t))
  if script[n] then for _, s in ipairs(script[n]) do key(s[1], s[2], s[3]) end end
  if a0 and n >= a0 and n < a1 then auto(n) end
  if a0 and n == a1 and dir then key(":EXTRA", dir, 0) end
  if help > 0 and n > 440 then aid(n) end
  if shots[n] then scr:snapshot(string.format("%s/s%05d.png", out, n)) end
  n = n + 1
  if n >= frames then log:close(); ram:close(); rin:close(); if pix then pix:close() end; m:exit() end
end)
