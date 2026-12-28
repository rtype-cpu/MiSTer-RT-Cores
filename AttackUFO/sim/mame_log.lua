-- Runs in MAME (-autoboot_script). Environment: OUT folder, SCRIPT file, FRAMES
-- log.txt: W cycle address value | R cycle address value (6821) | F cycle (picture done)
-- pix.raw: all pixels of every picture, ram.raw: 0000-0FFF and 1C00-1FFF at that moment
-- script lines: picture field-name-with-underscores value, or picture @address(hex) value: writes to RAM
local dir = os.getenv("OUTDIR")
local log = io.open(dir .. "/log.txt", "w")
local pix = io.open(dir .. "/pix.raw", "wb")
local ram = io.open(dir .. "/ram.raw", "wb")
local maxf = tonumber(os.getenv("FRAMES"))
local m = manager.machine
local mem = m.devices[":maincpu"].spaces["program"]
local scr = m.screens[":screen"]
local function cyc() return m.time:as_ticks(1022727) end
taps = {}
local function w(o, d) log:write("W ", cyc(), string.format(" %04x %02x\n", o, d)) end
taps[1] = mem:install_write_tap(0x1000, 0x17ff, "iow", w)
taps[2] = mem:install_read_tap(0x1400, 0x17ff, "pior", function(o, d) log:write("R ", cyc(), string.format(" %04x %02x\n", o, d)) end)
local fields = {}
for _, p in pairs(m.ioport.ports) do for n, f in pairs(p.fields) do fields[(n:gsub(" ", "_"))] = f end end
local todo = {}
local sf = os.getenv("SCRIPT")
if sf then for l in io.lines(sf) do
  local f, n, v = l:match("^(%d+)%s+(%S+)%s+(%d+)")
  if f then f = tonumber(f); todo[f] = todo[f] or {}; local ad = n:match("^@(%x+)$")
    table.insert(todo[f], {ad and {set_value = function(_, d) mem:write_u8(tonumber(ad, 16), d) end} or assert(fields[n], n), tonumber(v)}) end
end end
local dsw = os.getenv("DSW")
if dsw then dsw = tonumber(dsw, 16); for n, f in pairs(fields) do if n == "Lives" or n == "Bonus_Life" or n == "Unused" then f.user_value = dsw & f.mask end end end
local fr = 0
sub = emu.add_machine_frame_notifier(function()
  log:write("F ", cyc(), "\n")
  pix:write((scr:pixels()))
  ram:write(mem:read_range(0, 0xfff, 8), mem:read_range(0x1c00, 0x1fff, 8))
  if todo[fr] then for _, t in ipairs(todo[fr]) do t[1]:set_value(t[2]) end end
  fr = fr + 1
  if fr >= maxf then log:close(); pix:close(); ram:close(); m:exit(); maxf = 1e9 end
end)
