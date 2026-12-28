-- MAME script: how long the demo goes on before the program looks at the credits again. SECONDS=n
local m, last, n, sum, top, h = manager.machine, nil, 0, 0, 0, {}
local mem, stop = m.devices[":maincpu"].spaces["program"], tonumber(os.getenv("SECONDS"))
TAP = mem:install_read_tap(0x0e0b, 0x0e0b, "c", function()
	local t = m.time:as_double()
	if last and t - last > 0.0001 then local d = t - last; n = n + 1; if d > top then top = d; print(string.format("%.2f s: longest so far %.3f s", t, d)) end; local k = math.floor(d * 4) / 4; h[k] = (h[k] or 0) + 1 end
	last = t
end)
SUB = emu.add_machine_frame_notifier(function() if m.time:as_double() > stop then print("checks " .. n .. " longest " .. top); for k = 0, 20, .25 do if h[k] then print(k, h[k]) end end; m:exit() end end)
