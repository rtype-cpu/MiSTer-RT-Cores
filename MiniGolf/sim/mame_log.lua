-- Runs in MAME (-autoboot_script). Environment: OUTDIR folder, SCRIPT file, FRAMES
-- log.txt: W cycle address value (writes to 0000-007F) | F cycle (picture done)
-- D cycle value: the two dial bits read by the program, when they change
-- pix.gz: all pixels of every picture, ram.gz: 0800-0BFF at that moment
-- script lines: picture field-name-with-underscores value
local dir = os.getenv("OUTDIR")
local log = io.open(dir .. "/log.txt", "w")
local pix = io.popen("gzip -1 > " .. dir .. "/pix.gz", "w")
local ram = io.popen("gzip -1 > " .. dir .. "/ram.gz", "w")
local maxf = tonumber(os.getenv("FRAMES"))
local m = manager.machine
local mem = m.devices[":maincpu"].spaces["program"]
local scr = m.screens[":screen"]
-- FILL=<seed>: random contents of the RAM before the first instruction, the same as fill=<seed> in tb
local seed = tonumber(os.getenv("FILL") or "")
if seed then local s = seed for i = 0, 1023 do s = (s * 1103515245 + 12345) & 0x7fffffff; mem:write_u8(0x800 + i, (s >> 16) & 255) end end
local function cyc() return m.time:as_ticks(756000) end
local last = -1
taps = {mem:install_write_tap(0x0000, 0x007f, "io", function(o, d) log:write("W ", cyc(), string.format(" %04x %02x\n", o, d)) end),
  mem:install_read_tap(0x0041, 0x0041, "dial", function(o, d) if d & 3 ~= last then last = d & 3; log:write("D ", cyc(), string.format(" %02x\n", last)) end end)}
local fields = {}
local list = io.open(dir .. "/fields.txt", "w")
for t, p in pairs(m.ioport.ports) do for n, f in pairs(p.fields) do
  local k = n:gsub(" ", "_"); fields[k] = f
  list:write(string.format("%s %s mask %02x default %02x\n", t, k, f.mask, f.defvalue))
end end
list:close()
local todo = {}
local sf = os.getenv("SCRIPT")
if sf then for l in io.lines(sf) do
  local f, n, v = l:match("^(%d+)%s+(%S+)%s+(%d+)")
  if f then f = tonumber(f); todo[f] = todo[f] or {}; table.insert(todo[f], {assert(fields[n], n), tonumber(v)}) end
end end
local fr = 0
sub = emu.add_machine_frame_notifier(function()
  log:write("F ", cyc(), "\n")
  pix:write((scr:pixels()))
  ram:write(mem:read_range(0x800, 0xbff, 8))
  if todo[fr] then for _, t in ipairs(todo[fr]) do t[1]:set_value(t[2]) end end
  fr = fr + 1
  if fr >= maxf then log:close(); pix:close(); ram:close(); m:exit(); maxf = 1e9 end
end)
