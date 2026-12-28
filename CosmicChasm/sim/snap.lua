-- MAME pictures of the same run as cap.lua: SNAPS = list of pictures
local want={}; for v in os.getenv("SNAPS"):gmatch("%d+") do want[tonumber(v)]=true end
local s=manager.machine.screens[":screen"]; local last=-1
SN=emu.add_machine_frame_notifier(function() if CUR and CUR>last then for k in pairs(want) do if k<=CUR then s:snapshot(string.format("%05d.png",k)); want[k]=nil end end last=CUR end end)
