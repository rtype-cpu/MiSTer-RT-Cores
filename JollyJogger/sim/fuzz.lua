-- MAME autoboot script: random picture memory and register values, saved like cap.lua,
-- so that everything the picture circuit can do is compared, not only what a game shows.
local out, last = os.getenv("OUT"), tonumber(os.getenv("LAST") or "64")
local m = manager.machine; local scr = m.screens[":screen"]
local cpu = m.devices[":maincpu"]; local sp = cpu.spaces["program"]
math.randomseed(1234)
local frame, due, misc = 0, nil, 0
local function save(kind, data, n) local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, n, kind), "wb")); h:write(data); h:close() end
local function mem(a, n) local t = {}; for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end return table.concat(t) end
local function r() return math.random(0, 255) end
emu.register_frame_done(function()
  frame = frame + 1
  if frame < 5 then return end
  if due then save("pix", scr:pixels(), due); due = nil; if frame > last * 2 then m:exit() end end
  if frame % 2 == 0 then
    save("ram", mem(0x9000, 0x400) .. mem(0x9800, 0x100) .. mem(0xa000, 0x6000) .. string.char(misc), frame); due = frame
  else
    sp:write_u8(0x8000, 0x18); sp:write_u8(0x8001, 0xfe); cpu.state["PC"].value = 0x8000
    misc = r() & 0x7f; if frame % 4 == 1 then misc = misc & 0x3f end
    sp:write_u8(0x8ffc, misc)
    for a = 0x9000, 0x93ff do sp:write_u8(a, r()) end
    for a = 0x9800, 0x98ff do sp:write_u8(a, r()) end
    local thin = frame % 3
    for a = 0xa000, 0xffff do sp:write_u8(a, thin == 0 and r() or (r() & r() & r() & r())) end
  end
end)
