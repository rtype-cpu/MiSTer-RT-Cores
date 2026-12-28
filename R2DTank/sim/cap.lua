-- MAME autoboot script: saves what the simulation of the board is compared with.
-- env: OUT     folder for the results
--      FIRST, EVERY, LAST  frames to save (picture, memory), LAST is where it stops
--      SCRIPT  text file with lines "frame name value" (in0 in1 dswa dswb), as for tb
--      RAM     1 to save the memory too
--      SNDLATE n  starts the sound program n x 8.9 us later (n turns of its first waiting loop), to compare MAME with itself
--      BOARD   1 to correct the answers of the sound processor as on the board, where the data bus is inverted
local out  = os.getenv("OUT") or "."
local first, every, last = tonumber(os.getenv("FIRST") or "1"), tonumber(os.getenv("EVERY") or "1"), tonumber(os.getenv("LAST") or "1800")
local board = os.getenv("BOARD") == "1"
local machine = manager.machine
local scr   = machine.screens[":screen"]
local cpu, snd = machine.devices[":maincpu"], machine.devices[":audiocpu"]
local sp, sn = cpu.spaces["program"], snd.spaces["program"]
local frame, script = 0, {}
taps = {}   -- global, or Lua's garbage collector removes the taps after a second
local log = assert(io.open(out .. "/writes.log", "w"))
local function now() return machine.time:as_double() end
local function put(f, ...) log:write(string.format("%.6f " .. f .. "\n", now(), ...)) end
local function pc(c) return c.state["CURPC"].value end
taps[1] = sp:install_write_tap(0x8000, 0x8004, "pia", function(o, d) put(o == 0x8004 and "snd %02X" or "pia" .. (o & 3) .. " %02X", d) end)
local crt = 0
taps[2] = sp:install_write_tap(0xb000, 0xb001, "crt", function(o, d) if o == 0xb000 then crt = d else put("crt%X %02X", crt, d) end end)
local pa, pb, reg, bank, answer = 0, 0, {[0] = 0, 0}, 0, 255
taps[3] = sn:install_write_tap(0xf000, 0xf000, "ans", function(o, d) local p = pc(snd); answer = (p == 0xfb0f or p == 0xfb12) and ~d & 255 or d | 2; put("ans %02X", answer) end)
local function psg()     -- at the end of the write strobe
  for c = 0, 1 do if pb & (8 << c) ~= 0 then
    if pb & 1 ~= 0 then reg[c] = pa & 15 else put("ay%d_%X %02X", c, reg[c], pa) end
  end end
end
taps[4] = sn:install_write_tap(0xd000, 0xd003, "ay", function(o, d)
  if o == 0xd000 then pa = d elseif o == 0xd002 then
    if (pb ~ d) & 0x20 ~= 0 then put("bank %d", d >> 5 & 1) end
    local old = pb; pb = d; bank = d >> 5 & 1; if old & 4 ~= 0 and d & 4 == 0 then pb = old; psg(); pb = d end end
end)
if board then taps[9] = sp:install_read_tap(0x8000, 0x8000, "blank", function(o, d) return d ~ 0x80 end) end
if board then taps[5] = sp:install_read_tap(0x8004, 0x8004, "ansr", function(o, d) return answer end) end
local late = tonumber(os.getenv("SNDLATE") or "0")
if late > 0 then taps[10] = sn:install_read_tap(0xf809, 0xf809, "late", function(o, d)
  if late > 0 and snd.state["CURPC"].value == 0xf809 or late > 0 and snd.state["PC"].value >= 0xf809 and snd.state["PC"].value <= 0xf80a then
    snd.state["A"].value = snd.state["A"].value + 1; snd.state["X"].value = late; put("late %02X", late); late = 0 end
end) end
local tr0, tr1 = tonumber(os.getenv("TR0") or "0"), tonumber(os.getenv("TR1") or "0")   -- log of the sound program between two times
if tr1 > 0 then taps[11] = sn:install_read_tap(0x0000, 0xffff, "trace", function(o, d) local t = now(); if t >= tr0 and t < tr1 then put("sr %04X %02X", o, d) end end)
taps[12] = sn:install_write_tap(0x0000, 0xffff, "tracew", function(o, d) local t = now(); if t >= tr0 and t < tr1 then put("sw %04X %02X", o, d) end end) end
-- BOARD: on the board a command raises CA1 of the sound PIA, and reading the PIA's port A takes the interrupt back.
-- MAME holds the interrupt until it is taken. Here a taken-back one goes straight to an RTI (FA2F), 25 us.
local pend, dlate = false, tonumber(os.getenv("DROPLATE") or "0")   -- DROPLATE n: n x 26 us more, to compare MAME with itself
if board then
  taps[13] = sp:install_write_tap(0x8004, 0x8004, "pend", function(o, d) pend = true end)
  taps[14] = sn:install_read_tap(0xd000, 0xd000, "ack", function(o, d) pend = false end)
  taps[15] = sn:install_read_tap(0xfff8, 0xfff9, "vec", function(o, d) if not pend then if o == 0xfff8 then put("dropped 00") end
    if dlate > 0 then snd.state["A"].value = 0x80; snd.state["X"].value = 0xfa60 - 2 * dlate end
    return o == 0xfff8 and 0xfa or dlate > 0 and 0x20 or 0x2f end end)
end
-- BOARD: what is written to the battery memory comes back inverted and in reverse bit order
if board then taps[16] = sp:install_write_tap(0xc000, 0xc007, "nv", function(o, d) local r = 0; for b = 0, 7 do r = r | (d >> b & 1) << (7 - b) end; return ~r & 255 end) end
local seen = {}         -- program reads of the colour memory and of places without a chip
local quiet
local function odd(o, d) if quiet then return end local k = string.format("%04X", pc(cpu)); if not seen[k] and pc(cpu) ~= 0 then seen[k] = true; put("read %04X from %s = %02X", o, k, d) end end
taps[6] = sp:install_read_tap(0x4000, 0x7fff, "o1", odd)
taps[7] = sp:install_read_tap(0x8001, 0x8001, "o2", odd)
taps[8] = sp:install_read_tap(0x8005, 0xc7ff, "o3", odd)
if os.getenv("SCRIPT") then
  for l in io.lines(os.getenv("SCRIPT")) do
    local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
    if f then script[#script + 1] = {f = tonumber(f), k = k, v = tonumber(v)} end
  end
end
local names = {in0 = "IN0", in1 = "IN1", dswa = "DSWA", dswb = "DSWB"}
local function set(k, value)            -- values are what the processor reads
  local port, done = machine.ioport.ports[":" .. names[k]], {}
  for b = 0, 7 do
    local f = port:field(1 << b)
    if f and not done[f.mask] and not (k == "in0" and b == 7) then
      done[f.mask] = true
      if k:sub(1, 3) == "dsw" then f.user_value = value & f.mask
      else f:set_value((value & f.mask) == 0 and 1 or 0) end
    end
  end
end
local function save(n, kind, data)
  local h = assert(io.open(string.format("%s/f%05d.%s", out, n, kind), "wb")); h:write(data); h:close()
end
local function mem(a, n) return sp:read_range(a, a + n - 1, 8) end
local function run(f) for _, s in ipairs(script) do if s.f == f then set(s.k, s.v) end end end
run(0)
local due
emu.register_frame_done(function()
  frame = frame + 1
  if due then save(due, "pix", (scr:pixels())); due = nil end
  if frame >= first and (frame - first) % every == 0 then
    if os.getenv("RAM") then quiet = true; save(frame, "ram", mem(0, 0x8000) .. mem(0xc000, 8) .. string.char(bank)); quiet = false end
    put("frame %d", frame)
    due = frame
  end
  run(frame)
  if frame > last then log:close(); machine:exit() end
end)
