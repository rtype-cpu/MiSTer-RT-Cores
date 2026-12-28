-- MAME autoboot script: runs the game from a script of inputs and saves its memory and picture
-- env: OUT folder, LAST last frame, SCRIPT lines "frame name value" (dsw1 dsw2 in pad auto), PIC save every n-th picture
local out, last = os.getenv("OUT"), tonumber(os.getenv("LAST") or "1800")
local every = tonumber(os.getenv("PIC") or "0")
local m = manager.machine
local scr, sp = m.screens[":screen"], m.devices[":maincpu"].spaces["program"]
local S = {dsw1 = 0xDF, dsw2 = 0xFD, ["in"] = 0x0E, pad = 0x80, auto = 0}
local reg = {[0] = 0, 0, 0, 0, 0, 0, 0, 0}
local script = {}
for l in io.lines(os.getenv("SCRIPT")) do
  local f, k, v = l:match("^(%d+)%s+(%w+)%s+(%w+)")
  if f then script[#script + 1] = {tonumber(f), k, tonumber(v)} end
end
taps = {}
local function rd(a, k) taps[#taps + 1] = sp:install_read_tap(a, a, k, function() return S[k] end) end
rd(0x4000, "pad"); rd(0x6000, "dsw1"); rd(0xa000, "dsw2"); rd(0xc000, "in")
local log = assert(io.open(out .. "/writes.log", "w"))
local frame = 0
taps[#taps + 1] = sp:install_write_tap(0xc000, 0xc007, "io", function(o, d)
  local a = o & 7
  if a == 0 and d ~= reg[0] then log:write(string.format("%d %02X\n", frame, d)) end
  reg[a] = d
end)
local ram, pix = assert(io.open(out .. "/ram.bin", "wb")), assert(io.open(out .. "/pix.bin", "wb"))
local times = assert(io.open(out .. "/times.log", "w"))
local function run() for _, s in ipairs(script) do if s[1] == frame then S[s[2]] = s[3] end end end
local function block(a) local t = {} for i = 0, 1023 do t[i + 1] = string.char(sp:read_u8(a + i)) end return table.concat(t) end
run()
local due = false
emu.register_frame_done(function()
  if m.time:as_double() == 0 then return end
  frame = frame + 1
  if frame <= 20 then times:write(string.format("%d %.9f\n", frame, m.time:as_double())); times:flush() end
  if due then pix:write((scr:pixels())); due = false end
  ram:write(block(0xe000), block(0x5000), block(0x7000), string.char(reg[0], reg[1], reg[5], reg[6], reg[7]))
  if every > 0 and frame % every == 0 then due = true end
  run()
  if S.auto > 0 then
    local p = sp:read_u8(0xe039) - 5 + (frame // 64 * 7) % 9
    p = math.max(13, math.min(232, p)); S.pad = (p >> 4) | (p & 15) << 4
  end
  if frame > last then ram:close(); pix:close(); log:close(); m:exit() end
end)
