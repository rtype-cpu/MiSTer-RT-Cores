-- One record a picture (1040 bytes): IN0 IN1 ANALOG0 ANALOG1 DIPSW 0 0 0, ports 80 81 8002 8003, count and hash of all sound writes, 2 x 0, RAM, VRAM.
-- env: OUT, FRAMES, EV (frame name value), PIX=k (every k-th picture, 196608 bytes, to OUT.pix), BOT, MISS, SNAP
local m=manager.machine
local cpu=m.devices[":maincpu"]; local mem=cpu.spaces["program"]
local f=assert(io.open(os.getenv("OUT"),"wb"))
local frames=tonumber(os.getenv("FRAMES")); local bot=os.getenv("BOT"); local miss=tonumber(os.getenv("MISS") or "0")
local pk=tonumber(os.getenv("PIX") or "0"); local fp=pk>0 and assert(io.open(os.getenv("OUT")..".pix","wb"))
local P={}; for i,t in ipairs{":IN0",":IN1",":ANALOG0",":ANALOG1",":DIPSW"} do P[i]=m.ioport.ports[t] end
local function fld(p,mask) for _,x in pairs(P[p].fields) do if x.mask==mask then return x end end error("field") end
local F={serve1=fld(1,1),serve2=fld(2,1),start1=fld(1,2),start2=fld(1,4),coin=fld(1,8),p1=fld(3,0xff),p2=fld(4,0xff)}
local D={service=fld(5,1),bonus=fld(5,6),lives=fld(5,0x18)}
local ev={}
if os.getenv("EV") then for l in io.lines(os.getenv("EV")) do local a,b,c=l:match("^(%d+)%s+(%S+)%s+(%S+)"); if a then a=tonumber(a); ev[a]=ev[a] or {}; table.insert(ev[a],{b,tonumber(c)}) end end end
local snap={}; for s in (os.getenv("SNAP") or ""):gmatch("%d+") do snap[tonumber(s)]=true end
local pt={0,255,255,255}; local sn,sh=0,0
tap=mem:install_write_tap(0x8002,0x8003,"w",function(o,d) pt[(o&3)+1]=d&255 end)
tap2=cpu.spaces["io"]:install_write_tap(0x80,0x81,"i",function(o,d) pt[(o&1)+1]=d&255; if o&1==1 then sn=(sn+1)&255; sh=(sh*31+(d&255))&255 end end)
local n=0; local seed=tonumber(os.getenv('SEED') or '0'); local die=tonumber(os.getenv('DIE') or '1000000000')
local function setv(k,v) if F[k] then F[k]:set_value(v) else D[k].user_value=v end end
local scr=m.screens[":screen"]
local wl=assert(io.open(os.getenv("OUT")..".w","w"))
tap3=mem:install_write_tap(0x3000,0x31ff,"v",function(o,d,m) if n>=3546 and n<=3552 then wl:write(string.format("%d %d %04x %02x\n",n,0,o,d&255)) wl:flush() end end)
local function frame()
 local b={}; for i=1,5 do b[#b+1]=string.char(P[i]:read()&255) end
 b[#b+1]="\0\0\0"..string.char(pt[1],pt[2],pt[3],pt[4],sn,sh).."\0\0"
 b[#b+1]=mem:read_range(0x2000,0x21ff,8); b[#b+1]=mem:read_range(0x3000,0x31ff,8)
 f:write(table.concat(b))
 if pk>0 and n%pk==0 then fp:write((scr:pixels())) end
 if snap[n] then m.video:snapshot() end
 if ev[n] then for _,e in ipairs(ev[n]) do setv(e[1],e[2]) end end
 if bot then
  local y=mem:read_u8(0x2161)
  local x=y-0x12+((n//97+seed*(n//200))%7-3)*4
  if n>=die or miss>0 and (n//600)%miss==miss-1 then x=(x+110)&255 end
  if x<0 then x=0 elseif x>255 then x=255 end
  setv("p1",x) setv("p2",x)
  local s=(n%90<12) and 1 or 0
  setv("serve1",s) setv("serve2",s)
 end
 n=n+1
 if n>=frames then f:close(); if fp then fp:close() end; m:exit() end
end
sub=emu.add_machine_frame_notifier(frame)
