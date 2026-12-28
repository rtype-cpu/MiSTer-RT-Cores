-- run with NOLOOPS=1. MAME: every EVERYth list of the vector generator from T0: memory (lists.bin) and end points (mvec.txt).  env: OUT, SCRIPT, SW2, T0, EVERY
dofile("/w/dbg/loops.lua")
local m=manager.machine
local c=m.devices[":maincpu"].spaces["program"]
local a=m.devices[":avg"]
local it={} for k,v in pairs(a.items) do it[k:match("/(.*)$")]=emu.item(v) end
local fb=io.open(os.getenv("OUT").."/lists.bin","wb")
local f=io.open(os.getenv("OUT").."/mvec.txt","w")
local T0=tonumber(os.getenv("T0") or 6) local EV=tonumber(os.getenv("EVERY") or 40)
local function s32(x) if x>=0x80000000 then return x-0x100000000 end return x end
local col={} for i=0,15 do col[i]=0 end local control=0
local prev,nl,rec=0,0,false
taps[11]=c:install_write_tap(0x950000,0x95001f,"c2",function(o,d) col[(o>>1)&15]=d&15 if rec and not dirty then dirty=true f:write("DIRTY\n") end end)
taps[12]=c:install_write_tap(0x958000,0x958001,"ct",function(o,d) control=d&255 end)
taps[14]=c:install_read_tap(0x800000,0x801fff,"vr",function(o,d)
  if inside then return end
  if math.abs(o-0x800000-(it.m_pc:read(0)&0x1ffe))>2 then return end -- the processor reads, too
  if rec and snap:byte(o-0x800000+1)*256+snap:byte(o-0x800000+2)~=d and not dirty then dirty=true f:write("DIRTY\n") end
  local st=it.m_state_latch:read(0)&7
  if rec and prev==7 and st~=7 then local ci=it.m_color:read(0) local il=it.m_int_latch:read(0)
    f:write(string.format("V %d %d %d %X %d %d\n",s32(it.m_xpos:read(0)),s32(it.m_ypos:read(0)),it.m_op:read(0),col[ci&15],(il==2) and it.m_intensity:read(0) or il,it.m_scale:read(0))) end
  prev=st
  if st==1 and o==0x800000 then
    rec=false nl=nl+1
    if m.time:as_double()>=T0 and nl%EV==0 then rec=true dirty=false
      f:write(string.format("L %.6f\n",m.time:as_double())) inside=true snap=c:read_range(0x800000,0x801fff,8) inside=false fb:write(snap)
      local s="" for i=0,15 do s=s..string.char(col[i]) end fb:write(s..string.char(control).."\0\0\0\0\0\0\0") end
  end
end)
