-- MAME, one run for steps.cpp and vecs.cpp.  env: OUT SCRIPT
-- data.bin   every data access of the program in order, but reads of the vector memory: address 3, kind 1 (bits 1,0: bytes; 4: read), data 2
-- steps.txt  every interrupt: time, stacked PC, number of accesses so far
-- words.bin  every word the vector generator took from its list: address 2, data 2; FFFF: a list begins
-- mvec.txt   every end point it drew: x y op colour-number brightness scale; L time: a list begins
local m=manager.machine
local cpu=m.devices[":maincpu"] local c=cpu.spaces["program"]
local fw=io.open(os.getenv("OUT").."/data.bin","wb") local fi=io.open(os.getenv("OUT").."/steps.txt","w")
local bits={test=0x80,c1=0x20,c2=0x10,s2=0x08,s1=0x04,c3=0x02}
local s={} for l in io.lines(os.getenv("SCRIPT")) do local t,k,v=l:match("^(%S+)%s+(%S+)%s+(%S+)"); if t then s[#s+1]={tonumber(t),k,tonumber(v)} end end
local h,v,hr,vr,ha,va,pressed,sp=0,0,0,0,0,0,0,1
local poking=false -- "score": sets the score of a running game (rev 1 and prototype)
local function inputs(t)
  while s[sp] and s[sp][1]<=t do local e=s[sp]; sp=sp+1
    if bits[e[2]] then if e[3]~=0 then pressed=pressed|bits[e[2]] else pressed=pressed&~bits[e[2]] end
    elseif e[2]=="h" then h=h+e[3] elseif e[2]=="v" then v=v+e[3] elseif e[2]=="hr" then hr=e[3] elseif e[2]=="vr" then vr=e[3] elseif e[2]=="score" then poking=true manager.machine.devices[":maincpu"].spaces["program"]:write_u16(0x01be38,e[3]) poking=false end end
  ha=ha+hr/256; va=va+vr/256
  while ha>=1 do h=h+1 ha=ha-1 end while ha<=-1 do h=h-1 ha=ha+1 end while va>=1 do v=v+1 va=va-1 end while va<=-1 do v=v-1 va=va+1 end
end
if os.getenv("SW2") then for b=0,7 do local f=m.ioport.ports[":DSW0"]:field(1<<b) if f then f.user_value=tonumber(os.getenv("SW2")) & f.mask end end end
local nw,inside=0,false
local buf,nb={},0
local function put(o,d,k,r) nb=nb+1 nw=nw+1 buf[nb]=string.pack(">I3BI2",o,((k&0xff00)~=0 and 2 or 0)|((k&255)~=0 and 1 or 0)|(r or 0),d&k) if nb==4096 then fw:write(table.concat(buf)) nb=0 buf={} end end
taps={}
local function get(o,d,k) if not inside then put(o,d,k,4) end end
taps[1]=c:install_read_tap(0x940000,0x940001,"ball",function(o,d,k) d=((h&15)<<4)|(v&15) get(o,d,k) return d end)
taps[2]=c:install_read_tap(0x948000,0x948001,"sw",function(o,d,k) d=(d|0xfe)&~pressed get(o,d,k) return d end)
taps[3]=c:install_read_tap(0x018000,0x01ffff,"rr",function(o,d,k) get(o,d,k) end)
taps[4]=c:install_write_tap(0x018000,0x01ffff,"rw",function(o,d,k) if not poking then put(o,d,k) end end)
taps[10]=c:install_read_tap(0x840000,0x84003f,"pr",function(o,d,k) get(o,d,k) end)
taps[11]=c:install_read_tap(0x900000,0x9001ff,"nr",function(o,d,k) get(o,d,k) end)
taps[5]=c:install_write_tap(0x800000,0x801fff,"vw",function(o,d,k) put(o,d,k) end)
taps[6]=c:install_write_tap(0x840000,0x84003f,"pw",function(o,d,k) put(o,d,k) end)
taps[7]=c:install_write_tap(0x900000,0x9001ff,"nw",function(o,d,k) put(o,d,k) end)
taps[8]=c:install_write_tap(0x950000,0x978001,"iw",function(o,d,k) put(o,d,k) end)
taps[9]=c:install_read_tap(0x0064,0x0065,"irq",function(o,d)
  if inside then return end
  local t=m.time:as_double() if t<2 then return end -- before that the ROM test reads here
  inside=true local pc=c:read_u32(cpu.state["SP"].value+2) inside=false
  fi:write(string.format("%.9f %06X %d\n",t,pc,nw)) if t>5 then inputs(t) end end)
local a=m.devices[":avg"] local it={} for k,v in pairs(a.items) do it[k:match("/(.*)$")]=emu.item(v) end
local fl=io.open(os.getenv("OUT").."/words.bin","wb") local f=io.open(os.getenv("OUT").."/mvec.txt","w")
local prev=0 local function s32(x) if x>=0x80000000 then return x-0x100000000 end return x end
taps[14]=c:install_read_tap(0x800000,0x801fff,"vr",function(o,d)
  if math.abs(o-0x800000-(it.m_pc:read(0)&0x1ffe))>2 then return end -- the processor reads, too
  local st=it.m_state_latch:read(0)&7
  if prev==7 and st~=7 then local il=it.m_int_latch:read(0)
    f:write(string.format("V %d %d %d %X %d %d\n",s32(it.m_xpos:read(0)),s32(it.m_ypos:read(0)),it.m_op:read(0),it.m_color:read(0)&15,(il==2) and it.m_intensity:read(0) or il,it.m_scale:read(0))) end
  prev=st
  if st==1 and o==0x800000 then f:write(string.format("L %.6f\n",m.time:as_double())) fl:write("\255\255\0\0") end
  if st==1 or st==3 then fl:write(string.pack(">I2I2",o-0x800000,d)) end
end)
stopn=emu.add_machine_stop_notifier(function() fw:write(table.concat(buf)) fw:close() fl:close() f:close() fi:close() end)
