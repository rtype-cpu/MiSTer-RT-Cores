-- progress of a game: writes the stage and the score whenever the stage changes
local frames = tonumber(os.getenv("FRAMES")); local m = manager.machine; local sp = m.devices[":maincpu"].spaces["program"]; local P = m.ioport.ports
P[":P2"]:field(0x10).user_value = 0x10; P[":P2"]:field(0x20).user_value = 0x20
local script = {}
for l in io.lines(os.getenv("SCRIPT")) do local f, p, k, s = l:match("^(%d+)%s+(%w+)%s+(%w+)%s+(%d+)"); if f then f = tonumber(f); script[f] = script[f] or {}; table.insert(script[f], {":" .. p, tonumber(k, 16), tonumber(s)}) end end
local n, last, max, line = 0, -1, 0, ""
notifier = emu.add_machine_frame_notifier(function()
  if script[n] then for _, s in ipairs(script[n]) do if s[1] == ":W" then sp:write_u8(s[2], s[3]) else local f = P[s[1]]:field(s[2]); if f then f:set_value(s[3]) end end end end
  local st = sp:read_u8(0x81d4); if st ~= last then line = line .. string.format(" %d:%d", n, st); last = st end
  n = n + 1; if n >= frames then print("STAGES " .. os.getenv("SCRIPT") .. line); m:exit() end
end)
