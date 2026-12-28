-- times of all reads of the coin port in MAME; env FRAMES SCRIPT OUT DSW, as cap.lua
local m = manager.machine
local sp, n, f = m.devices[":maincpu"].spaces["program"], 0, assert(io.open(os.getenv("OUT"), "w"))
for b = 0, 7 do local p = m.ioport.ports[":DSW"]:field(1 << b); if p then p.user_value = tonumber(os.getenv("DSW") or "0xfe") & p.mask end end
local s = {}
if (os.getenv("SCRIPT") or "") ~= "" then for l in io.lines(os.getenv("SCRIPT")) do local a, k, v = l:match("(%d+) (%w+) (%w+)"); a = tonumber(a); s[a] = s[a] or {}; table.insert(s[a], {k, tonumber(v)}) end end
tap = sp:install_read_tap(0xa001, 0xa001, "polls", function(o, d) f:write(m.time:as_ticks(2500000), " ", n, "\n") end)
notifier = emu.add_machine_frame_notifier(function()
  for _, e in ipairs(s[n] or {}) do for b = 0, 7 do local p = m.ioport.ports[":" .. e[1]:upper()]:field(1 << b); if p then p:set_value((e[2] ~ p.defvalue) >> b & 1) end end end
  n = n + 1; if n >= tonumber(os.getenv("FRAMES")) then f:close(); m:exit() end
end)
