-- MAME reference capture. Environment: OUT (path prefix), IN (input script), FRAMES, PIX=1 for pictures
-- Input script lines: frame<TAB>field name<TAB>0 or 1
local out, nf = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local ev = io.open(out .. ".ev", "w")
local px = os.getenv("PIX") and io.popen("gzip -1 > " .. out .. ".pix.gz", "w")
local scr = m.screens[":screen"]
local n = 0
local F, S = {}, {}
for _, p in pairs(m.ioport.ports) do for k, f in pairs(p.fields) do F[k] = f end end
local function names() local t = {} for k in pairs(F) do t[#t + 1] = k end table.sort(t) return table.concat(t, "|") end
ev:write("# ", emu.app_version(), " ", names(), "\n")
if os.getenv("IN") then for l in io.lines(os.getenv("IN")) do
  local a, b, c = l:match("^(%d+)\t(.-)\t(%d)") if a then a = tonumber(a) S[a] = S[a] or {} table.insert(S[a], { b, tonumber(c) }) end
end end
local function t() return m.time:as_ticks(10816000) end
local io1 = m.devices[":cdp1802"].spaces["io"]
local io2 = m.devices[":sound3:soundcpu"].spaces["io"]
local last = {}
T1 = io1:install_write_tap(0, 7, "w", function(o, d) ev:write(string.format("%d W %d %02X\n", t(), o, d & 255)) end)
T2 = io1:install_read_tap(0, 7, "r", function(o, d)
  if o > 3 then ev:write(string.format("%d R %d %02X\n", t(), o, d & 255))
  elseif last[o] ~= d then last[o] = d ev:write(string.format("%d I %d %02X\n", t(), o, d & 255)) end end)
T3 = io2:install_write_tap(0, 7, "sw", function(o, d) ev:write(string.format("%d S %d %02X\n", t(), o, d & 255)) end)
T4 = io2:install_read_tap(0, 7, "sr", function(o, d) ev:write(string.format("%d Q %d %02X\n", t(), o, d & 255)) end)
emu.register_frame_done(function()
  n = n + 1
  ev:write(string.format("%d F %d\n", t(), n))
  if px then local s = scr:pixels() if n == 1 then ev:write("# size ", #s, " ", scr.width, " ", scr.height, "\n") end px:write(s) end
  if S[n] then for _, e in ipairs(S[n]) do
    if F[e[1]] then F[e[1]]:set_value(e[2]) else ev:write("# no field ", e[1], "\n") end end end
  if n >= nf then ev:close() if px then px:close() end m:exit() end
end)
