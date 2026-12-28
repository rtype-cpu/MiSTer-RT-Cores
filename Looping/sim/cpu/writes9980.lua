local m=manager.machine; local snd=m.devices[":audiocpu"].spaces["program"]; local out=io.open(os.getenv("OUTN"),"w")
T=snd:install_write_tap(0x3800,0x3bff,"s",function(a,d,k) out:write(string.format("%04X %02X\n",a,d&255)) end)
emu.add_machine_stop_notifier(function() out:close() end)
