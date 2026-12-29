-- Runs in MAME (-autoboot_script). Environment: OUTDIR folder, SCRIPT file, FRAMES, DSW1/DSW2 hex
-- log.txt: W cycle address value | F cycle (picture done)
-- pix.gz: all pixels of every picture, ram.gz: 0000-3FFF at that moment
-- script lines: picture field-name-with-underscores value; P2_Left etc. second joystick; poke_<address> writes the memory
local dir = os.getenv("OUTDIR")
local log = io.open(dir .. "/log.txt", "w")
local pix = io.popen("gzip -1 > " .. dir .. "/pix.gz", "w")
local ram = io.popen("gzip -1 > " .. dir .. "/ram.gz", "w")
local maxf = tonumber(os.getenv("FRAMES"))
local m = manager.machine
local mem = m.devices[":maincpu"].spaces["program"]
local scr = m.screens[":screen"]
local function cyc() return m.time:as_ticks(1250000) end
local out, reg = 0, 0
local function w(o, d) if o & 0xf007 == 0x8005 then out = d end; if o & 0xf003 == 0x6003 then reg = d end; log:write("W ", cyc(), string.format(" %04x %02x\n", o, d)) end
taps = {mem:install_write_tap(0x6000, 0x6fff, "ay", w), mem:install_write_tap(0x8000, 0x8fff, "out", w)}
local tr = tonumber(os.getenv("TRACE") or "0")     -- all bus cycles of 60 cycles from here, trace.txt
if tr > 0 then
  local tf = io.open(dir .. "/trace.txt", "w")
  local function rec(k) return function(o, d) local c = cyc(); if c >= tr and c < tr + 60 then tf:write(c, string.format(" %04x %02x ", o, d), k, "\n"); tf:flush() end end end
  taps[3] = mem:install_read_tap(0, 0xffff, "tr", rec("R")); taps[4] = mem:install_write_tap(0, 0xffff, "tw", rec("W"))
end
local fields = {}
local list = io.open(dir .. "/fields.txt", "w")
for t, p in pairs(m.ioport.ports) do for n, f in pairs(p.fields) do
  local k = n:gsub(" ", "_"); fields[k] = f
  list:write(string.format("%s %s mask %02x default %02x\n", t, k, f.mask, f.defvalue))
end end
list:close()
for t, v in pairs({[":DSW1"] = os.getenv("DSW1"), [":DSW2"] = os.getenv("DSW2")}) do
  for n, f in pairs(m.ioport.ports[t].fields) do f.user_value = tonumber(v, 16) & f.mask end
end
-- switches that only the Recel program reads: MAME keeps DSW1 5 to 8 and DSW2 1 and 2 at 1
if emu.romname() == "cocolocoa" then
  local sw = {[14] = tonumber(os.getenv("DSW1"), 16), [15] = tonumber(os.getenv("DSW2"), 16)}
  taps[6] = mem:install_read_tap(0x6001, 0x6001, "sw", function(o, d) return sw[reg] or d end)
end
-- MAME hands a changed field to the game one picture later; the memory and the second joystick change at once, so they wait one
local todo = {}
local stick2, own2 = 0, false     -- second joystick of board 112-025, which MAME lacks: chosen by 8005
local sf = os.getenv("SCRIPT")
if sf then for l in io.lines(sf) do
  local f, n, v = l:match("^(%d+)%s+(%S+)%s+(%d+)")
  if f and n:match("^poke_") then f = tonumber(f) + 1; local a, x = tonumber(n:sub(6), 16), tonumber(v)
    todo[f] = todo[f] or {}; table.insert(todo[f], {{set_value = function(_, y) mem:write_u8(a, y) end}, x})
  elseif f and n:match("^P2_") then f = tonumber(f) + 1; local b = ({P2_Left = 8, P2_Right = 16, P2_Down = 32, P2_Up = 64})[n]; own2 = true
    todo[f] = todo[f] or {}; table.insert(todo[f], {{set_value = function(_, y) stick2 = y > 0 and (stick2 | b) or (stick2 & ~b) end}, tonumber(v)})
  elseif f then f = tonumber(f); todo[f] = todo[f] or {}; table.insert(todo[f], {assert(fields[n], n), tonumber(v)}) end
end end
if own2 then taps[5] = mem:install_read_tap(0xa000, 0xa000, "in", function(o, d) if out & 0x30 == 0x10 then return d & 0x87 | stick2 end end) end
local fr = 0
sub = emu.add_machine_frame_notifier(function()
  log:write("F ", cyc(), "\n")
  pix:write((scr:pixels()))
  ram:write(mem:read_range(0, 0x3fff, 8))
  if todo[fr] then for _, t in ipairs(todo[fr]) do t[1]:set_value(t[2]) end end
  fr = fr + 1
  if fr >= maxf then log:close(); pix:close(); ram:close(); m:exit(); maxf = 1e9 end
end)
