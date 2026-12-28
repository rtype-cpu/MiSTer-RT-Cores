-- MAME capture of one game of tenspot. The program's port reads are answered from the script.
--   TS_GAME=n FRAMES=n OUT=prefix [SCRIPT=file] [IN0= IN1= IN2=] [PICS=1] [RAM=1] [SNAP=n]
-- script line: "n name value": from frame n on (or from the n-th NMI on) name in0/in1/in2 reads as value
-- OUT.log  "clock w addr data" for 6000-7fff, "clock f n" for each picture
-- OUT.ram  per picture 4000-43ff 5000-53ff 5800-58ff ; OUT.raw pictures 768 x 224 x 32 bit
local frames,out=tonumber(os.getenv("FRAMES")),os.getenv("OUT")
local v={in0=tonumber(os.getenv("IN0") or "0"),in1=tonumber(os.getenv("IN1") or "0"),in2=tonumber(os.getenv("IN2") or "0")}
local script={}
if os.getenv("SCRIPT") then for l in io.lines(os.getenv("SCRIPT")) do local n,k,x=l:match("^(%d+)%s+(%w+)%s+(%w+)"); if n then n=tonumber(n); script[n]=script[n] or {}; table.insert(script[n],{k,tonumber(x)}) end end end
local m=manager.machine; local cpu=m.devices[":maincpu"]; local s=cpu.spaces["program"]; local scr=m.screens:at(1)
local log=io.open(out..".log","w"); local ram=os.getenv("RAM")~="0" and io.open(out..".ram","wb"); local raw=os.getenv("PICS")~="0" and io.open(out..".raw","wb")
local function now() return m.time:as_ticks(3072000) end
local snap=tonumber(os.getenv("SNAP") or "0"); local quiet=os.getenv("QUIET")
T1=s:install_write_tap(0x6000,0x7fff,"w",function(o,d,k) local a=o&0xf807; if a>=0x7800 then a=0x7800 end; log:write(now()," w ",string.format("%x %02x\n",a,d)) end)
T2=s:install_read_tap(0x6000,0x77ff,"r",function(o,d,k) if o<0x6800 then return v.in0 elseif o<0x7000 then return v.in1 else return v.in2 end end)
local fr=0
for _,k in ipairs{"IX","IY"} do cpu.state[k].value=0 end   -- the T80 starts with 0 there
local function step() for _,e in ipairs(script[fr] or {}) do v[e[1]]=e[2] end end
step()
emu.register_frame_done(function()
 if fr>=frames then return end
 if raw then raw:write((scr:pixels())) end
 if ram then ram:write(s:read_range(0x4000,0x43ff,8),s:read_range(0x5000,0x53ff,8),s:read_range(0x5800,0x58ff,8)) end
 log:write(now()," f ",fr,"\n")
 if snap>0 and fr%snap==snap-1 then scr:snapshot(string.format("%05d.png",fr+1)) end
 fr=fr+1; step()
 if fr>=frames then log:close(); if ram then ram:close() end; if raw then raw:close() end; m:exit() end
end)
