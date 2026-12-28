-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, HERE this folder, FRAMES, SCRIPT file with lines "frame port mask value" (port P1 P2 DSW), DSW P1 P2 hex start values,
-- PIX=0 no pictures, VR pictures between two dumps of the video memory, CROP "x y"
-- NORAND=2 as norand=2 of tb; NORAND=1 fixed value in place of the refresh register the programs take for random numbers
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local cpu = m.devices[":maincpu"]
local ps, io_ = cpu.spaces["program"], cpu.spaces["io"]
local vspace; for k, v in pairs(m.devices[":v9958"].spaces) do vspace = v end
local scr = m.screens[":screen"]
local pzl = m.system.name == "pzlestar"
local log = assert(io.open(out .. "/log.txt", "w"))
local pix = os.getenv("PIX") ~= "0" and assert(io.popen(os.getenv("HERE") .. "/obj_tb/shrink " .. (os.getenv("CROP") or "") .. " | gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local vr = assert(io.popen("gzip -1 > " .. out .. "/vram.gz", "w"))
local VR = tonumber(os.getenv("VR") or "60")
local function cyc() return m.time:as_ticks(21477272) end
local pc = cpu.state["CURPC"]
taps = { io_:install_write_tap(0x00, 0xff, "ports", function(o, d) log:write(string.format("w %d %02x %02x %04x\n", cyc(), o & 255, d, pc.value)) end) }
local nr = tonumber(os.getenv("NORAND") or "0")
if nr > 0 then
  local rom = m.memory.regions[":user1"]
  for _, a in ipairs(pzl and {0x12076, 0x16076} or {0x1588}) do assert(rom:read_u8(a) == 0xed and rom:read_u8(a + 1) == 0x5f); if nr == 2 then assert(rom:read_u16(a + 2) == 0x8081); for i, v in ipairs{0x78, 0x0f, 0x81, 0x3d} do rom:write_u8(a + i - 1, v) end else rom:write_u8(a, 0x3e); rom:write_u8(a + 1, 0x5d) end end
end
local P = m.ioport.ports
for _, p in ipairs{"DSW", "P1", "P2"} do local v = tonumber(os.getenv(p) or "", 16)
  if v then for b = 0, 7 do local f = P[":" .. p]:field(1 << b); if f and f.type_class == "dipswitch" then f.user_value = v & f.mask end end end end
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d+)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end
end end
local bot = os.getenv("BOT") and dofile(os.getenv("HERE") .. "/bot.lua")     -- plays by itself from BOTFROM on
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d 0\n", cyc(), n))
  if os.getenv("PCS") then io.stderr:write(string.format("f %d pc %04x sp %04x slots %02x sub %02x 9f00 %02x c582 %04x c586 %04x c58a %04x music reads %d\n", n, cpu.state["PC"].value, cpu.state["SP"].value, io_:read_u8(0xa8), ps:read_u8(0xffff), ps:read_u8(0x9f00), ps:read_u16(0xc582), ps:read_u16(0xc586), ps:read_u16(0xc58a), hits or 0)) end
  if pix then pix:write((scr:pixels())) end
  ram:write(ps:read_range(0, 0xffff, 8))
  if n % VR == 0 then vr:write(vspace:read_range(0, 0x1ffff, 8)) end
  if script[n] then for _, s in ipairs(script[n]) do
    local f = P[s[1]]:field(s[2]); if f then f:set_value(s[3]) else print("no field", s[1], s[2]) end
  end end
  if bot then bot(n) end
  n = n + 1
  if n >= frames then log:close(); ram:close(); vr:close(); if pix then pix:close() end; m:exit() end
end)
