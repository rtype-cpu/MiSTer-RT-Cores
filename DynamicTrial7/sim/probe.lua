local m=manager.machine
local a=m.devices[":audiocpu"] local mc=m.devices[":maincpu"] local sc=m.devices[":subcpu"]
for k,v in pairs(a.spaces) do print("space",k) end
for k,v in pairs(m.ioport.ports) do for n,f in pairs(v.fields) do print("port",k,n,string.format("%x",f.mask)) end end
local seen={}
local d=a.spaces["data"]
T={}
T[1]=d:install_write_tap(0x100,0x1ff,"s",function(o,v,mm) local k=string.format("SFR W %03x=%x/%x",o,v,mm) if not seen[k] then seen[k]=1 print(k,string.format("%.5f pc=%05x",m.time:as_double(),a.state["CURPC"].value)) end end)
T[2]=d:install_read_tap(0x100,0x1ff,"r",function(o,v,mm) local k=string.format("SFR R %03x/%x",o,mm) if not seen[k] then seen[k]=1 print(k,string.format("%.5f pc=%05x",m.time:as_double(),a.state["CURPC"].value)) end end)
local w={}
local function cnt(sp,lo,hi,n) T[#T+1]=sp:install_read_tap(lo,hi,n,function(o,v,mm) local k=n..string.format(" R %06x",o&~0xff) w[k]=(w[k] or 0)+1 end) T[#T+1]=sp:install_write_tap(lo,hi,n,function(o,v,mm) local k=n..string.format(" W %06x",o&~0xff) w[k]=(w[k] or 0)+1 end) end
cnt(mc.spaces.program,0x300000,0x48ffff,"main") cnt(sc.spaces.program,0x500000,0x50ffff,"sub") cnt(mc.spaces.program,0x500000,0x50ffff,"main") cnt(a.spaces.program,0x50000,0x5ffff,"snd")
local maxpc={0,0}
local rp={} 
T[#T+1]=mc.spaces.program:install_read_tap(0,0x7ffff,"mr",function(o) rp[o>>10]=(rp[o>>10] or 0)+1 end)
local rs={}
T[#T+1]=sc.spaces.program:install_read_tap(0,0xfffff,"sr",function(o) rs[o>>10]=(rs[o>>10] or 0)+1 end)
local fr=0
N=emu.add_machine_frame_notifier(function() fr=fr+1
 if fr%600==0 or fr==200 then for k,s in pairs(m.screens) do s:snapshot(string.format("f%05d_%s.png",fr,k:sub(2))) end end
 if fr==1500 then local f=io.open("/m/out/v25.bin","wb") f:write(a.spaces.program:read_range(0,0x7fff,8)) f:close()
  f=io.open("/m/out/shr.bin","wb") f:write(mc.spaces.program:read_range(0x500000,0x50ffff,8)) f:close() end
 if fr==4800 then local t={} for k,v in pairs(w) do t[#t+1]=k.." "..v end table.sort(t) print(table.concat(t,"\n"))
  for n,r in ipairs{rp,rs} do local t={} local tot=0 for i=0,1023 do if r[i] then t[#t+1]=string.format("%x:%d",i,r[i]) tot=tot+r[i] end end print("ROMpages",n,#t,tot) print(table.concat(t," ")) end
  m:exit() end end)
