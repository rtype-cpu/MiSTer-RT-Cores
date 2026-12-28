-- env: SCRIPT OUT FRAMES SKIP
local out=os.getenv("OUT"); local N=tonumber(os.getenv("FRAMES")); local skip=tonumber(os.getenv("SKIP") or "0")
local m=manager.machine
local ev={}
local f=io.open(os.getenv("SCRIPT")); for l in f:lines() do local a,p,k,d=l:match("(%d+)%s+(%w+)%s+(%w+)%s+(%d+)"); if a then ev[#ev+1]={tonumber(a),tonumber(p),tonumber(k),tonumber(d)} end end f:close()
local fo=io.open(out..".vram","wb"); local fr=io.open(out..".ram","wb"); local fa=io.open(out..".ay","w")
local cur={[0]=0xff,[1]=0xff}
local mem=m.devices[":maincpu"].spaces["program"]
local ds=os.getenv("DSW"); local n=0; local reg=0
tap=mem:install_write_tap(0x1efe,0x1eff,"ay",function(o,d,k) if o==0x1efe then reg=d else fa:write(string.format("%d %02x %02x %s\n",n,reg,d,tostring(m.time:as_double()))) end end)
local dsv=tonumber(ds or '') or 0x02
tapr=mem:install_read_tap(0x1efc,0x1eff,'in',function(o,d,k) if o==0x1efc then return cur[0] elseif o==0x1efd then return cur[1] elseif o==0x1efe then return dsv end end)
local sh={}
for i=0,2 do sh[i]=m.memory.shares[":videoram"..i] end
sub=emu.add_machine_frame_notifier(function()
  if n>=skip then
   for i=0,2 do local t={} for a=0,0x1fff do t[#t+1]=string.char(sh[i]:read_u8(a)) end fo:write(table.concat(t)) end
   local t={} for a=0x1800,0x1bff do t[#t+1]=string.char(mem:read_u8(a)) end fr:write(table.concat(t))
  end
  n=n+1
  for _,e in ipairs(ev) do if e[1]==n and e[2]==9 then mem:write_u16(e[3],e[4]) elseif e[1]==n then if e[4]==1 then cur[e[2]]=cur[e[2]] & ~e[3] else cur[e[2]]=cur[e[2]] | e[3] end end end
  if n>=N then fo:close() fr:close() fa:close() m:exit() end
end)
