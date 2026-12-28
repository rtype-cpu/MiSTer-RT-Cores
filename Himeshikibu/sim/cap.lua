-- MAME autoboot script: saves what a comparison with the core needs.
-- env: OUT folder, EVERY pictures and memory each so many frames (OFFSET later: the core counts one picture less), LAST frame to stop at
--      SCRIPT text file with lines "frame port value" (p1 p2 sys dsw1 dsw2), as for tb
--      FORCE address:file, the values that the program writes there are replaced by those of the file, in order
--            (Himeshikibu shuffles with the processor's refresh register; this gives MAME the core's cards)
--      WRITES list of frames ",120,121,": all writes to sprites, colours, background and scroll in them, in memwrites.txt
--      CHECK=1 in each picture how often the processors started the interrupt programs and from 0000: check.txt
--            frame, main 0038, main 0000, sound 0066, sound 0038, sound 0000
--      POKE list of frame:address:value written into memory each frame from then on
local out, every, last = os.getenv("OUT"), tonumber(os.getenv("EVERY") or "60"), tonumber(os.getenv("LAST") or "1800")
local machine = manager.machine
local scr = machine.screens[":screen"]
local sp  = machine.devices[":maincpu"].spaces["program"]
local ios = machine.devices[":maincpu"].spaces["io"]
local ap  = machine.devices[":sub"].spaces["io"]
local frame, script, poke = 0, {}, {}
local offset = tonumber(os.getenv("OFFSET") or "0")
local ctrl, sy, sx1, sx0 = 0, 0, 0, 0
for f, a, v in (os.getenv("POKE") or ""):gmatch("(%d+):(%w+):(%w+)") do poke[#poke + 1] = {tonumber(f), tonumber(a), tonumber(v)} end
local log = assert(io.open(out .. "/writes.txt", "w"))
taps = {}   -- global, or the garbage collector removes them
taps[1] = ios:install_write_tap(0x00, 0x0f, "io", function(o, d)
  o = o & 0xff
  if o == 6 then ctrl = d
  elseif o == 7 then if d & 0x80 ~= 0 then ctrl = 0 elseif d & 1 == 1 then ctrl = ctrl | (1 << (d >> 1 & 7)) else ctrl = ctrl & ~(1 << (d >> 1 & 7)) end
  elseif o == 8 then sy = d elseif o == 9 then sx1 = d elseif o == 10 then sx0 = d end
  if o < 8 or o == 11 then log:write(string.format("%.6f %d 0 %02x %02x\n", machine.time:as_double(), frame, o, d)) end
end)
if os.getenv("FORCE") then
  local a, name = os.getenv("FORCE"):match("^(%w+):(.+)$"); a = tonumber(a)
  local list, n, same = {}, 0, 0
  for l in io.lines(name) do list[#list + 1] = tonumber(l, 16) end
  taps[2] = sp:install_write_tap(a, a, "force", function(o, d)
    n = n + 1; if list[n] == d then same = same + 1 end
    if n % 50 == 0 or n >= #list then print(string.format("force: %d writes, %d of ours, %d were the same", n, #list, same)) end
    if list[n] then machine.devices[":maincpu"].state["A"].value = list[n] end        -- the program goes on with the register
    return list[n] or d end)
end
if os.getenv("WRITES") then
  local want = {}; mw = assert(io.open(out .. "/memwrites.txt", "w"))
  for f in os.getenv("WRITES"):gmatch("%d+") do want[tonumber(f)] = true end
  taps[3] = sp:install_write_tap(0xa000, 0xbfff, "mem", function(o, d)
    if want[frame] then mw:write(string.format("%d %.7f %04x %02x\n", frame, machine.time:as_double(), o, d)) end end)
  taps[4] = ios:install_write_tap(0x06, 0x0a, "regs", function(o, d)
    if want[frame] then mw:write(string.format("%d %.7f %04x %02x\n", frame, machine.time:as_double(), o & 0xff, d)) end end)
end
local ck
if os.getenv("CHECK") then
  ck = assert(io.open(out .. "/check.txt", "w")); cn = {0, 0, 0, 0, 0}
  local function count(dev, a, i)
    local st = machine.devices[dev].state["CURPC"]
    taps[#taps + 1] = machine.devices[dev].spaces["program"]:install_read_tap(a, a, "ck" .. i, function(o, d) if st.value == a then cn[i] = cn[i] + 1 end end)
  end
  count(":maincpu", 0x38, 1); count(":maincpu", 0, 2); count(":sub", 0x66, 3); count(":sub", 0x38, 4); count(":sub", 0, 5)
end
local reg = 0
taps[#taps + 1] = ap:install_write_tap(0x00, 0x01, "ym", function(o, d)
  if o & 1 == 0 then reg = d else log:write(string.format("%.6f ym %02x %02x\n", machine.time:as_double(), reg, d)) end
end)
if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
end end
local names = {p1 = "1P", p2 = "2P", sys = "OTHERS", dsw1 = "DSW1", dsw2 = "DSW2"}
local function set(k, value)              -- by bit: fields of the same name ("Unknown") hide each other in the list
  local port = machine.ioport.ports[":" .. names[k]]
  for b = 0, 7 do
    local f = port:field(1 << b)
    if f and k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
    elseif f then f:set_value((value & f.mask) == 0 and 1 or 0) end
  end
end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
local function save(f, kind, data) local h = assert(io.open(string.format("%s/f%05d.%s", out, f, kind), "wb")); h:write(data); h:close() end
run(0)
local due, held
local first = tonumber(os.getenv("FIRST") or "0")
emu.register_frame_done(function()
  frame = frame + 1
  if ck then ck:write(frame, " ", table.concat(cn, " "), "\n"); cn = {0, 0, 0, 0, 0} end
  -- pixels() gives what was drawn from the memory at the frame before, but in the colours of now
  if due then
    save(due, "pix", (scr:pixels()))
    save(due, "ram", held:sub(1, 0x2800) .. sp:read_range(0xa800, 0xafff, 8) .. held:sub(0x3001) .. held:sub(0x2801, 0x3000))      -- and the colours of then at the end
    due = nil
  end
  if (frame - offset) % every == 0 and frame >= first then held = sp:read_range(0x8000, 0xbfff, 8) .. string.char(ctrl, sy, sx1, sx0); due = frame end
  for _, p in ipairs(poke) do if frame >= p[1] then sp:write_u8(p[2], p[3]) end end
  run(frame)
  if frame > last then log:close(); if mw then mw:close() end; if ck then ck:close() end; machine:exit() end
end)
