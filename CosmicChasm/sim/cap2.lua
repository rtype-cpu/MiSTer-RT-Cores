-- MAME side of the comparison. env: OUT, SCRIPT (frame btn dialrate test coinmask), DSW, FRAMES
local OUT=os.getenv("OUT"); local LAST=tonumber(os.getenv("FRAMES")); local DSW=tonumber(os.getenv("DSW") or "df",16)
local lst=io.open(OUT..".lst","wb"); local ev=io.open(OUT..".ev","w"); local cf=io.open(OUT..".coins","w")
local S={}; for l in io.lines(os.getenv("SCRIPT")) do local f,b,r,t,c=l:match("(%d+) (%x+) (%-?%d+) (%d) (%d)"); if f then S[#S+1]={tonumber(f),tonumber(b,16),tonumber(r),tonumber(t),tonumber(c)} end end
local cpu=manager.machine.devices[":maincpu"]; local mem=cpu.spaces["program"]; local snd=manager.machine.devices[":audiocpu"].spaces["program"]
local n,rate,dial,btn,test,coin,si=-1,0,0,0,0,0,1
local function now() return manager.machine.time:as_double() end
local t0,fn,fd=0,-1,0
local P=manager.machine.ioport.ports[":IN3"]
local C={P.fields["Coin 1"],P.fields["Coin 2"],P.fields["Coin 3"]}
T1=mem:install_write_tap(0x050000,0x050001,"rf",function(o,d,m)
  if (d>>8)~=0x37 then ev:write(string.format("R %d %.3f\n",n,(now()-t0)*1e3)); return end
  n=n+1; CUR=n; t0=now(); ev:write(string.format("F %d %.6f\n",n,t0))
  local w={}; local k=0
  while k<10240 do local v=mem:read_u16(0xffb000+2*k); w[#w+1]=string.pack("<I2",v); k=k+1; if k>18 and v<0x1000 then break end end
  lst:write(string.pack("<i4i4",n,k),table.concat(w))
  while S[si] and S[si][1]<=n do btn,rate,test,coin=S[si][2],S[si][3],S[si][4],S[si][5]; si=si+1 end
  dial=(dial+rate)&255
  if n>=LAST then local r=io.open(OUT..'.ram','wb'); for a=0xffb000,0xfffffe,2 do r:write(string.pack('>I2',mem:read_u16(a))) end r:close(); lst:close(); ev:close(); cf:close(); manager.machine:exit() end
end)
T2=mem:install_read_tap(0xf8000a,0xf8000b,"b",function(o,d,m) return ((btn~0xff)<<8)|(d&0xff) end)
T3=mem:install_read_tap(0xf80010,0xf80011,"d",function(o,d,m) return (dial<<8)|(d&0xff) end)
T4=mem:install_read_tap(0x060000,0x060001,"s",function(o,d,m) local pc=cpu.state["CURPC"].value; if not SEEN then SEEN={} end; if not SEEN[pc] then SEEN[pc]=1; print(string.format("DSW read at %06x picture %d",pc,n)) end; return (d&0xff00)|DSW end)
T5=mem:install_read_tap(0xf80004,0xf80005,"t",function(o,d,m) return (d&0xfeff)|((test~1)<<8) end)
T6=mem:install_write_tap(0xf80000,0xf8000f,"c",function(o,d,m) if m&0xff00~=0 then ev:write(string.format("C %d %d %02x\n",n,(o-0xf80000)//2,(d>>8)&0xff)) end end)
T7=snd:install_write_tap(0x6000,0x6fff,"z",function(o,d,m) ev:write(string.format("Z %d %02x %02x\n",n,o&0x61,d)) end)
local seen=7
local function coins(v,a,b) if v~=seen then seen=v; cf:write(string.format("%d %.7f %x\n",a,b,(~v)&7)) end end
T8=snd:install_read_tap(0x6000,0x6000,"k",function(o,d,m) coins(d&7,fn,fd) end)
emu.register_frame_done(function()
  coins((P:read()>>4)&7,n,now()-t0)
  fn=n; fd=now()-t0
  for i=1,3 do C[i]:set_value((coin>>(i-1))&1) end
end)
-- MAME pictures of the same run as cap.lua: SNAPS = list of pictures
local want={}; for v in os.getenv("SNAPS"):gmatch("%d+") do want[tonumber(v)]=true end
local s=manager.machine.screens[":screen"]; local last=-1
SN=emu.add_machine_frame_notifier(function() if CUR and CUR>last then for k in pairs(want) do if k<=CUR then s:snapshot(string.format("%05d.png",k)); want[k]=nil end end last=CUR end end)
