-- MAME autoboot script: everything the simulation is compared with.
-- env: OUT folder, FRAMES, SCRIPT file with lines "frame port mask 0|1" (port as in MAME: IN3 PL1_1 ..), PIX=<n> every n-th picture, 0 none
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local cpu = m.devices[":maincpu"]
local sp, so = cpu.spaces["program"], cpu.spaces["io"]
local scr = m.screens[":screen"]
local log = assert(io.open(out .. "/log.txt", "w"))
local every = tonumber(os.getenv("PIX") or "1")
local pix = every > 0 and assert(io.popen("gzip -1 > " .. out .. "/pix.gz", "w"))
local ram = assert(io.popen("gzip -1 > " .. out .. "/ram.gz", "w"))
local rd = assert(io.open(out .. "/reads.bin", "wb"))
local rpc = os.getenv("RPC") and {}
local ay = emu.item(m.devices[":aysnd"].items["0/m_regs"])
local ayf = assert(io.open(out .. "/ay.bin", "wb"))
local mux_set
local function cyc() return m.time:as_ticks(15468480) end          -- crystal clocks
tapw = so:install_write_tap(0, 0xff, "w", function(o, d) if (o & 0xff) == 3 then mux_set(d) end; log:write(string.format("m %d %x %02x %04x\n", cyc(), o & 0xff, d, cpu.state["PC"].value)) end)
-- NINE1, NINE2: the button Nine Tiles, which MAME only has together with a bit that is no button. Here it is that bit alone
local mux, nine, nine_next = 0xff, {0, 0}, {0, 0}
mux_set = function(d) mux = d end
tapr = so:install_read_tap(0, 0xff, "r", function(o, d, mask)
  local p = o & 0xff
  if (mux & 8) == 0 and ((p == 1 and nine[1] == 1) or (p == 3 and nine[2] == 1)) then d = d & 0xfd end
  rd:write(string.char(p, d))
  if rpc then local k = string.format("%04x %x", cpu.state["PC"].value, p); rpc[k] = (rpc[k] or 0) + 1 end
  return d
end)
local script = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do
  local f, p, k, v = l:match("^(%d+)%s+(%S+)%s+(%w+)%s+(%d)")
  if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end
end end
local shots = {}; for s in (os.getenv("SHOTS") or ""):gmatch("%d+") do shots[tonumber(s)] = true end
local n = 0
notifier = emu.add_machine_frame_notifier(function()
  log:write(string.format("F %d %d\n", cyc(), n))
  if pix and n % every == 0 then pix:write((scr:pixels())) end
  ram:write(sp:read_range(0x8000, 0x8fff, 8))
  for i = 0, 15 do ayf:write(string.char(ay:read(i))) end
  if shots[n] then scr:snapshot(string.format("%s/s%05d.png", out, n)) end
  nine[1], nine[2] = nine_next[1], nine_next[2]
  if script[n] then for _, s in ipairs(script[n]) do
    if s[1]:sub(2, 5) == "NINE" then nine_next[tonumber(s[1]:sub(6))] = s[3]; goto done end
    local f = m.ioport.ports[s[1]]:field(s[2]); if f then f:set_value(s[3]) else print("no field", s[1], s[2]) end
    ::done::
  end end
  n = n + 1
  if n >= frames then log:close(); ram:close(); ayf:close(); rd:close(); if pix then pix:close() end
    if rpc then local f = io.open(out .. "/rpc.txt", "w"); for k, v in pairs(rpc) do f:write(k, " ", v, "\n") end; f:close() end; m:exit() end
end)
