-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port P1 P2 DSW1 DSW2; 1 = pressed), DSW hex "1122" for both switches,
--      PIX=0 no pictures, AUTO="first last seed": frames in which the flippers play by themselves, HOP=1 imitation of the coin hopper (2: sensor the wrong way round), SHOTS "n n n"
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local sp, ss = m.devices[":maincpu"].spaces["program"], m.devices[":audiocpu"].spaces["program"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local rin = assert(io.open(out .. "/reads.bin", "wb"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local function cyc() return m.time:as_ticks(3072000) end
print("start", cyc())
taps = {
  sp:install_write_tap(0xa000, 0xa1ff, "io", function(o, d) log:write(string.format("m %d %04x %02x\n", cyc(), o, d)) end),
  sp:install_read_tap(0xa000, 0xa1ff, "in", function(o, d) rin:write(string.char(o >> 7 & 3, d & 255)) end),
  ss:install_write_tap(0x3000, 0x7fff, "ay", function(o, d) log:write(string.format("s %d %04x %02x\n", cyc(), o, d)) end),
}
local P = m.ioport.ports
local function dip(port, v) for b = 0, 7 do local f = P[port]:field(1 << b); if f then f.user_value = v & f.mask end end end
local d = tonumber(os.getenv("DSW") or "8007", 16)
dip(":DSW1", d >> 8); dip(":DSW2", d & 255)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end
end end
local function key(port, mask, v) local f = P[port]:field(mask); if f then f:set_value(v) else print("no field", port, mask) end end
local shots = {} for s in string.gmatch(os.getenv("SHOTS") or "", "%d+") do shots[tonumber(s)] = true end
local a0, a1, seed = (os.getenv("AUTO") or ""):match("(%d+) (%d+) (%d+)")
if a0 then a0, a1 = tonumber(a0), tonumber(a1); math.randomseed(tonumber(seed)) end
local held = {0, 0, 0}
local function auto(n)
  local port = ":P1"
  if sp:read_u8(0x786a) == 0 and (d >> 8 & 8) ~= 0 then port = ":P2" end
  local bx, by = sp:read_u8(0x7883), sp:read_u8(0x7885)
  local near = AUTOZONE(bx, by)
  for i, k in ipairs({4, 2}) do
    if held[i] > 0 then held[i] = held[i] - 1; if held[i] == 0 then key(":P1", k, 0); key(":P2", k, 0) end
    elseif held[i] < 0 then held[i] = held[i] + 1
    elseif near and math.random(3) == 1 then held[i] = 6 + math.random(10); key(port, k, 1) end
  end
  if held[1] == 0 and held[2] == 0 then end
  local t = n % 100
  if t == 0 then held[3] = 20 + math.random(60); key(port, 1, 1) elseif t == held[3] then key(":P1", 1, 0); key(":P2", 1, 0) end
end
-- the flippers are at the low end of the table
function AUTOZONE(x, y) return true end
local z = os.getenv("ZONE") if z and z ~= "" then AUTOZONE = load("return function(x, y) return " .. z .. " end")() end
local hopn = 0
local motor, hop = 0, (os.getenv("HOP") or "0") ~= "0"
if hop then taps[4] = sp:install_write_tap(0xa000, 0xa000, "hop", function(o, v) motor = v & 1 end) end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if pix then pix:write((scr:pixels())) end
  ram:write(sp:read_range(0x7000, 0x7fff, 8), sp:read_range(0x8000, 0x8fff, 8), sp:read_range(0x9800, 0x99ff, 8), ss:read_range(0x2000, 0x23ff, 8))
  if script[n] then for _, s in ipairs(script[n]) do if s[1] == ":POKE" then sp:write_u8(s[2], s[3]) else key(s[1], s[2], s[3]) end end end
  if a0 and n >= a0 and n < a1 then auto(n) end
  if a0 and n == a1 then for _, k in ipairs({1, 2, 4}) do key(":P1", k, 0); key(":P2", k, 0) end end
  if hop then       -- as in superwng_board.sv: never empty, a coin at the sensor in 6 of 18 pictures while the motor runs
    hopn = motor == 1 and (hopn + 1) % 18 or 0
    local coin = hopn >= 12 if (d >> 8 & 1 == 1) ~= (os.getenv("HOP") == "2") then coin = not coin end
    key(":P2", 0x20, 1); key(":P2", 0x10, coin and 1 or 0)
  end
  if shots[n] then scr:snapshot(string.format("%s/s%05d.png", out, n)) end
  n = n + 1
  if n >= frames then log:close(); ram:close(); rin:close(); if pix then pix:close() end; m:exit() end
end)
