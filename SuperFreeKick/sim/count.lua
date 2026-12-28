-- the same counts as watch=1 of tb.cpp, from MAME: starts at address 0, pulses on port AA, pauses between two writes to the sound chip, credits
-- env: OUT FRAMES SCRIPT DSW1 DSW2
local out, frames = os.getenv("OUT"), tonumber(os.getenv("FRAMES"))
local m = manager.machine
local main, snd = m.devices[":maincpu"], m.devices[":soundcpu"]
local page = m.devices[":page3"].spaces["program"]
local n53, wym, last, gaps, r1, r2, n = 0, 0, nil, {}, 0, 0, 0
local function cyc() return m.time:as_ticks(21477272) end
taps = {
  main.spaces["io"]:install_write_tap(0xaa, 0xaa, "p", function(o, d) if d == 0x53 then n53 = n53 + 1 end end),
  snd.spaces["io"]:install_write_tap(0x04, 0x05, "y", function(o, d) local c = cyc(); if last and c - last > 21477 then gaps[#gaps + 1] = {c - last, last} end; last = c; wym = wym + 1 end),
  main.spaces["program"]:install_read_tap(0, 0, "r1", function(o, d) if main.state["PC"].value <= 1 then r1 = r1 + 1 end end),
  snd.spaces["program"]:install_read_tap(0, 0, "r2", function(o, d) if snd.state["PC"].value <= 1 then r2 = r2 + 1 end end),
}
local P = m.ioport.ports
local function dip(port, v) for b = 0, 7 do local f = P[port]:field(1 << b); if f then f.user_value = v & f.mask end end end
dip(":DSW1", tonumber(os.getenv("DSW1") or "bf", 16)); dip(":DSW2", tonumber(os.getenv("DSW2") or "3b", 16))
local script, ser, p53 = {}, {}, 0
for l in io.lines(os.getenv("SCRIPT")) do local f, p, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d+)"); if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(v)}) end end
notifier = emu.add_machine_frame_notifier(function()
  if script[n] then for _, s in ipairs(script[n]) do P[s[1]]:field(s[2]):set_value(s[3]) end end
  n = n + 1
  if n % 1500 == 0 then ser[#ser + 1] = n53 - p53; p53 = n53 end
  if n >= frames then
    table.sort(gaps, function(a, b) return a[1] > b[1] end)
    local g = io.open(out .. "/count.txt", "w")
    g:write(string.format("MAME %s, pictures %d, %.1f s\nstarts at address 0: main %d, sound %d\npulses on port AA %d\n", emu.app_version(), n, m.time:as_double(), r1, r2, n53))
    g:write("pulses in every 1500 pictures: " .. table.concat(ser, " ") .. "\n")
    g:write(string.format("sound chip writes %d, pauses over 1 ms %d, longest (ms at s):", wym, #gaps))
    for i = 1, math.min(12, #gaps) do g:write(string.format(" %.2f at %.1f", gaps[i][1] / 21477.272, gaps[i][2] / 21477272)) end
    g:write(string.format("\ncredits %02x\n", page:read_u8(0x3d109))); g:close(); m:exit()
  end
end)
