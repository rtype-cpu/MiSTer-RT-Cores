-- sim/tap.lua after mame.lua: who writes / reads some words, TF from..TT frames
dofile("/m/sim/mame.lua")
local m=manager.machine local TF,TT=tonumber(os.getenv("TF")),tonumber(os.getenv("TT")) local n=0 local seen={}
taps={}
for _,c in ipairs{":maincpu",":subcpu"} do local d=m.devices[c] if d then local s=d.spaces["program"]
 for a in string.gmatch(os.getenv("ADR"),"%x+") do local ad=tonumber(a,16)
  taps[#taps+1]=s:install_write_tap(ad,ad+1,"w"..a,function(o,v,k) local f=m.screens[":screen0"]:frame_number() if f>=TF and f<=TT then print(f,c,"W",a,string.format("pc %x v %04x",d.state["CURPC"].value,v)) end end)
  if os.getenv("RD") then taps[#taps+1]=s:install_read_tap(ad,ad+1,"r"..a,function(o,v,k) local f=m.screens[":screen0"]:frame_number() if f>=TF and f<=TT then print(f,c,"R",a,string.format("pc %x v %04x",d.state["CURPC"].value,v)) end end) end
 end end end
