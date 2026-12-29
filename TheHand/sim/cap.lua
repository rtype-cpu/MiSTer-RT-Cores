-- frame capture: RAM + raw pixels, scripted inputs from INP file: "frame port field value"
local out=os.getenv("OUT"); local last=tonumber(os.getenv("NF")); local every=tonumber(os.getenv("EV") or "1")
local ev={}; local f=io.open(os.getenv("INP") or "/dev/null")
if f then for l in f:lines() do local a,p,n,v=l:match("^(%d+)%s+(%S+)%s+(.-)%s+(%d+)$"); if a then a=tonumber(a); ev[a]=ev[a] or {}; table.insert(ev[a],{p,n,tonumber(v)}) end end end
local m=manager.machine; local sp=m.devices[":maincpu"].spaces["program"]; local n=0; local reg={0,0,0}
local bf=io.open(out..".ram","wb"); local pf=io.open(out..".pix","wb"); local sf=io.open(out..".snd","w")
tap=sp:install_write_tap(0x6004,0x6006,"r",function(o,d,mask) reg[o-0x6003]=d&255; if o==0x6005 then sf:write(n," ",d&255,"\n") end end)
if os.getenv("LIST") then for t,p in pairs(m.ioport.ports) do for k,v in pairs(p.fields) do print(t,k,v.mask) end end end
if os.getenv("RND") then local rn=0; local pc=m.devices[":maincpu"].state["CURPC"]; rtap=sp:install_read_tap(0x5001,0x5001,"rnd",function(o,d,mask)
  local p=pc.value; if not dumping and p>=0xe00 and p<0x1000 then local v=(rn*157+(rn>>3)*89+37)&255; rn=(rn+1)&255; return v end end) end
emu.register_frame_done(function()
  n=n+1
  if ev[n] then for _,e in ipairs(ev[n]) do local fl=m.ioport.ports[":"..e[1]].fields[e[2]]; if fl then if e[1]~="X" and os.getenv("DIPSET") and fl.type_class=="dipswitch" then fl.user_value=e[3] else fl:set_value(e[3]) end else print("nofield",e[1],e[2]) end end end
  if n%every==(tonumber(os.getenv("OFF") or "0")) then
    dumping=true; bf:write(string.pack("<I4BBBB",n,reg[1],reg[2],reg[3],0)); bf:write(sp:read_range(0xc000,0xd3ff,8)); bf:write(sp:read_range(0x5000,0x57ff,8)); dumping=false
    if not os.getenv("NOPIX") and not os.getenv("PE") then local s=m.screens[":screen"]:pixels(); pf:write(s) end
  end
  if os.getenv("PE") and n>1 and n%tonumber(os.getenv("PE"))==1 then pf:write(m.screens[":screen"]:pixels()) end
  if n>=last then bf:close(); pf:close(); sf:close(); m:exit() end
end,"cap")
