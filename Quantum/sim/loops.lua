-- MAME: memory at every watchdog write of the main program, like tb loops=1.  env: OUT, SCRIPT (see tb.cpp), SW1 SW2
local m=manager.machine
local cpu=m.devices[":maincpu"]
local c=cpu.spaces["program"]
local ft=io.open(os.getenv("OUT").."/loops.txt","w")
local fb=io.open(os.getenv("OUT").."/loops.bin","wb")
local irqs=0
local fi=io.open(os.getenv("OUT").."/irq.txt","w")
local P=m.ioport.ports
local function now() return m.time:as_double() end
local bits={test=0x80,c1=0x20,c2=0x10,s2=0x08,s1=0x04,c3=0x02}
local s={} if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do local t,k,v=l:match("^(%S+)%s+(%S+)%s+(%S+)"); if t then s[#s+1]={tonumber(t),k,tonumber(v)} end end end
local h,v,hr,vr,ha,va=0,0,0,0,0,0
local pressed=0
if os.getenv("SW2") then for b=0,7 do local f=P[":DSW0"]:field(1<<b) if f then f.user_value=tonumber(os.getenv("SW2")) & f.mask end end end
local sp=1
taps={}
local function inputs()
  local t=now()
  while s[sp] and s[sp][1]<=t do local e=s[sp]; sp=sp+1
    if bits[e[2]] then if e[3]~=0 then pressed=pressed|bits[e[2]] else pressed=pressed&~bits[e[2]] end
    elseif e[2]=="h" then h=h+e[3] elseif e[2]=="v" then v=v+e[3] elseif e[2]=="hr" then hr=e[3] elseif e[2]=="vr" then vr=e[3] elseif e[2]=="score" then manager.machine.devices[":maincpu"].spaces["program"]:write_u16(0x01be38,e[3]) end end
  ha=ha+hr/256; va=va+vr/256
  while ha>=1 do h=h+1 ha=ha-1 end while ha<=-1 do h=h-1 ha=ha+1 end while va>=1 do v=v+1 va=va-1 end while va<=-1 do v=v-1 va=va+1 end
end
taps[1]=c:install_read_tap(0x940000,0x940001,"ball",function(o,d) return ((h&15)<<4)|(v&15) end)
taps[2]=c:install_read_tap(0x948000,0x948001,"sw",function(o,d) return (d|0xfe)&~pressed end)
local inirq=false
local n=0
taps[3]=c:install_read_tap(0x0064,0x0065,"irq",function(o,d) if now()>5 then irqs=irqs+1 inirq=true local sp=cpu.state["SP"].value fi:write(string.format("%.9f %06X\n",now(),c:read_u32(sp+2))) inputs() end end)
taps[4]=c:install_write_tap(0x978000,0x978001,"wd",function(o,d)
  if os.getenv("NOLOOPS") or now()<5 then return end
  if inirq then inirq=false return end
  if irqs==0 then return end
  ft:write(string.format("%.7f %d %04X\n",now(),irqs,c:read_u16(0x1c8fa)))
  fb:write(c:read_range(0x1b000,0x1cfff,8)) fb:write(c:read_range(0x800000,0x801fff,8))
end)
