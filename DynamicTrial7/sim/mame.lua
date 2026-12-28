-- records a run of MAME in the same form as sim/tb.cpp:  OUT prefix, NF frames, SCRIPT file, DUMP / PICS every so many frames, FROM first of them, SHOTS frames
local op=io.open local m=manager.machine local env=os.getenv
local out=env("OUT") local NF=tonumber(env("NF")) local DUMP=tonumber(env("DUMP") or "0") local PICS=tonumber(env("PICS") or "0") local FROM=tonumber(env("FROM") or "0")
local mem=m.devices[":maincpu"].spaces["program"]
local vmem=m.devices[":audiocpu"].spaces["program"]
local shots={} for s in string.gmatch(env("SHOTS") or "","%d+") do shots[tonumber(s)]=true end
local ev={} local sc=env("SCRIPT")
if sc and sc~="" then for l in io.lines(sc) do local f,k,v=l:match("(%d+) (%S+) (%S+)") if f then f=tonumber(f) ev[f]=ev[f] or {} table.insert(ev[f],{k,tonumber(v)}) end end end
local names={in1=":IN1",in2=":IN2",sys=":SYS",sys2=":SYS2"}
local function apply(e) local p=names[e[1]] if p then for b=0,7 do local f=m.ioport.ports[p]:field(1<<b) if f then f:set_value((e[2]>>b)&1) end end end end
local fr=0 local fm=DUMP>0 and op(out..".mem","wb") local fp=PICS>0 and op(out..".pic","wb") local fy=env("YLOG") and op(out..".y","w")
local s1,s2=m.screens[":screen0"],m.screens[":screen1"]
if ev[0] then for _,e in ipairs(ev[0]) do apply(e) end end
if fy then local v=m.devices[":audiocpu"].spaces["program"] tapy=v:install_write_tap(0x58000,0x58007,"y",function(o,d,mk) fy:write(string.format("%d %d %02x\n",fr,o&7,d&255)) end) end
local pk=string.pack
local function frame() fr=fr+1 if fr>NF then return end
  if fm and fr%DUMP==0 and fr>=FROM then fm:write(mem:read_range(0x100000,0x10ffff,8)) fm:write(mem:read_range(0x500000,0x50ffff,8)) fm:write(vmem:read_range(0,0x7fff,8)) end
  if fp and fr%PICS==0 and fr>=FROM then fp:write((s1:pixels())) fp:write((s2:pixels())) end
  if shots[fr] then s1:snapshot(string.format("%s_%05d_1.png",out:match("[^/]*$"),fr)) s2:snapshot(string.format("%s_%05d_2.png",out:match("[^/]*$"),fr)) end
  -- the start value of the random numbers is the number of rounds of a waiting loop at switch-on; POKE gives MAME the core's
  if fr==45 and env("POKE") then mem:write_u16(0x100484,tonumber(env("POKE"))) end
  -- BLINK=frame: the counts of pictures that time all blinking go one back, when the game began a picture earlier in the core
  if fr==tonumber(env("BLINK") or "0") then for _,a in ipairs{0x10d574,0x10d578,0x500030} do mem:write_u16(a,mem:read_u16(a)-1) end vmem:write_u8(0x7004,(vmem:read_u8(0x7004)-1)&7) end
  if ev[fr] then for _,e in ipairs(ev[fr]) do apply(e) end end
  if fr==NF then if fm then fm:close() end if fp then fp:close() end if fy then fy:close() end print("REF DONE",fr,m.time:as_double()) m:exit() end
end
sub=emu.add_machine_frame_notifier(function() local ok,e=pcall(frame) if not ok then print("ERR",e) end end)
