-- One record a picture: ports (4 bytes), 8K picture RAM (2000 or 8000), then for rotaryf 7000-73FF and A000-A1FF, then port writes (4 bytes)
-- env: OUT, FRAMES, EV (file: frame name value), PIX=k (every k-th picture's dots to OUT.pix), BOT=seed, BOT0/BOT1 = first and last picture of the bot
local m=manager.machine
local rot=m.system.name=="rotaryf"
local mem=m.devices[":maincpu"].spaces["program"]; local io=m.devices[":maincpu"].spaces["io"]
local f=assert(_G.io.open(os.getenv("OUT"),"wb"))
local frames=tonumber(os.getenv("FRAMES")); local pk=tonumber(os.getenv("PIX") or "0")
local fp=pk>0 and assert(_G.io.open(os.getenv("OUT")..".pix","wb"))
local tags=rot and {":COIN",":INPUTS",":DSW",":COCKTAIL"} or {":DSW",":INPUTS",":EXT"}
local P={}; for i,t in ipairs(tags) do P[i]=m.ioport.ports[t] end
local function fld(p,mask) for _,x in pairs(P[p].fields) do if x.mask==mask then return x end end error("field "..p.." "..mask) end
local F,D
if rot then
 F={coin=fld(1,0x20),fire=fld(2,1),fire2=fld(2,2),right=fld(2,4),left=fld(2,8),right2=fld(2,0x10),left2=fld(2,0x20),start1=fld(2,0x40),start2=fld(2,0x80)}
 D={cocktail=fld(4,1)}
else
 F={coin=fld(2,1),start2=fld(2,2),start1=fld(2,4),fire=fld(2,0x20),left=fld(2,0x40),right=fld(2,0x80),fire2=fld(1,0x20),left2=fld(1,0x40),right2=fld(1,0x80)}
 D={extra=fld(1,3),lives=fld(1,4),bonus=fld(1,8),d10=fld(1,0x10),cab=fld(2,0x10),test=fld(2,8)}
 if m.system.name=="sstrangr2" then D.fast=fld(3,2) end
end
-- four DIPs of rotaryf share one name, so the whole switch bank is given on the bus (dsw)
local dsw
if rot then rtap=io:install_read_tap(0x26,0x26,"r",function(o,d) return dsw or d end) end
local function setv(k,v) local a=k:match("^w(%x%x%x%x)$") if a then mem:write_u8(tonumber(a,16),v) return end if k=="dsw" then dsw=v return end if F[k] then F[k]:set_value(v) else assert(D[k],k).user_value=v end end
local ev={}
if os.getenv("EV") then for l in _G.io.lines(os.getenv("EV")) do local a,b,c=l:match("^(%d+)%s+(%S+)%s+(%S+)"); if a then a=tonumber(a); ev[a]=ev[a] or {}; table.insert(ev[a],{b,tonumber(c)}) end end end
local pw={0,0,0,0}
tap=io:install_write_tap(0,0xff,"w",function(o,d) o=o&255; d=d&255
 if rot then if o==0x28 then pw[1]=d elseif o==0x2a then pw[2]=d elseif o==0x30 then pw[3]=d&1 end
 else if o==0x42 then pw[1]=d&0x3f elseif o==0x44 then pw[2]=d&0x3f elseif o==0x48 then pw[3]=d elseif o==0x41 then pw[4]=d end end end)
local bot=tonumber(os.getenv("BOT") or "0"); local b0=tonumber(os.getenv("BOT0") or "0"); local b1=tonumber(os.getenv("BOT1") or "1000000000")
local r=bot*7919+17; local function rnd(k) r=(r*1103515245+12345)&0x7fffffff; return (r>>8)%k end
local dir,left=0,0
local scr=m.screens[":screen"]; local n=0
local function frame()
 local b={}; for i=1,4 do b[#b+1]=string.char(i==3 and dsw or P[i] and P[i]:read()&255 or 0) end
 if rot then b[#b+1]=mem:read_range(0x8000,0x9fff,8); b[#b+1]=mem:read_range(0x7000,0x73ff,8); b[#b+1]=mem:read_range(0xa000,0xa1ff,8)
 else b[#b+1]=mem:read_range(0x2000,0x3fff,8) end
 b[#b+1]=string.char(pw[1],pw[2],pw[3],pw[4]); f:write(table.concat(b))
 if pk>0 and n%pk==0 then fp:write((scr:pixels():gsub("(...).","%1"))) end
 if ev[n] then for _,e in ipairs(ev[n]) do setv(e[1],e[2]) end end
 if bot>0 and n>=b0 and n<b1 then
  if left<=0 then left=8+rnd(50); dir=rnd(5) end; left=left-1
  for _,s in ipairs{"","2"} do setv("left"..s,(dir<2) and 1 or 0); setv("right"..s,(dir==2 or dir==3) and 1 or 0); setv("fire"..s,(n%8<4) and 1 or 0) end
 end
 n=n+1; if n>=frames then f:close(); if fp then fp:close() end; m:exit() end
end
sub=emu.add_machine_frame_notifier(frame)
