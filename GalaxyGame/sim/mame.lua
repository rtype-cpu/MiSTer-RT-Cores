-- SCR script, OUT file, PASSES
local mem=manager.machine.devices[":maincpu"].spaces["program"]
local ram=mem
local sc={}; for l in io.lines(os.getenv("SCR")) do local p,s,c=l:match("(%d+) (%d+) (%d+)"); sc[#sc+1]={tonumber(p),tonumber(s),tonumber(c)} end
local o=io.open(os.getenv("OUT"),"w"); local lim=tonumber(os.getenv("PASSES")); local D=os.getenv("DUMP") and io.open(os.getenv("OUT")..".pts","w")
local pass,si,h,n,sr,coin,over=0,1,0,0,0,0,false
local t0=0
T1=mem:install_write_tap(318,319,"psh",function(a,d,m) if over then return end
  local rh=0; if pass%50==0 then for i=5,4095 do if i~=158 then rh=(rh*31+mem:readv_u16(i*2))&0xffffffff end end end
  local t=manager.machine.time:as_double()
  o:write(string.format("%d %d %08x %08x %.0f\n",pass,n,h,rh,(t-t0)*1e6)); t0=t; pass=pass+1; h=0; n=0
  while sc[si] and sc[si][1]<=pass do sr=sc[si][2]; coin=sc[si][3]; si=si+1 end
  if pass>=lim then over=true; o:close(); if D then D:close() end; local f=io.open(os.getenv("OUT")..".ram","wb"); for i=0,4095 do f:write(string.pack("<I2",mem:readv_u16(i*2))) end; f:close(); manager.machine:exit() end end)
local function w(k,name) return function(a,d,m) h=(h*31+((k<<16)|d))&0xffffffff; n=n+1; if D and not over then D:write(string.format("%d %s %d\n",pass,name,d)) end end end
T2=mem:install_write_tap(0xff52,0xff53,"y",w(0,"Y"))
T3=mem:install_write_tap(0xff5a,0xff5b,"x",w(1,"X"))
T4=mem:install_read_tap(0xff54,0xff55,"c",function(a,d,m) return coin end)
T5=mem:install_read_tap(0xff5c,0xff5d,"s",function(a,d,m) return sr end)
