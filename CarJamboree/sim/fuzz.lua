-- MAME autoboot script: random picture memory and register values, saved like cap.lua,
-- so that everything the picture circuit can do is compared, not only what the game shows.
local out, last = os.getenv("OUT"), tonumber(os.getenv("LAST") or "64")
local m = manager.machine; local scr = m.screens[":screen"]
local cpu = m.devices[":maincpu"]; local sp = cpu.spaces["program"]
math.randomseed(1234)
local frame, due, bg, flip = 0, nil, 0, 0
do local h = assert(io.open(out .. "/palette.txt", "w")); for i = 0, 63 do h:write(string.format("%06X\n", m.palettes[":palette"]:pen_color(i) & 0xffffff)) end h:close() end
local function save(kind, data, n) local h = assert(io.open(string.format("%s/f%05d_%s.bin", out, n, kind), "wb")); h:write(data); h:close() end
local function mem(a, n) local t = {}; for i = 0, n - 1 do t[#t + 1] = string.char(sp:read_u8(a + i)) end return table.concat(t) end
local function r() return math.random(0, 255) end
emu.register_frame_done(function()
  frame = frame + 1
  if frame < 5 then return end
  if due then save("pix", scr:pixels(), due); due = nil; if frame > last * 2 then m:exit() end end
  if frame % 2 == 0 then
    save("ram", mem(0x9000, 0x800) .. mem(0x9800, 0x100) .. string.char(~bg & 1, (~bg >> 1) & 1, flip), frame); due = frame
  else
    sp:write_u8(0x8000, 0x18); sp:write_u8(0x8001, 0xfe); cpu.state["PC"].value = 0x8000
    bg, flip = frame >> 1 & 3, frame >> 3 & 1
    sp:write_u8(0x8805, ~bg & 255); sp:write_u8(0x8807, flip)
    local thin = frame % 3
    for a = 0x9000, 0x97ff do sp:write_u8(a, thin == 0 and r() or math.random(0, 5) == 0 and r() or 0x10) end
    for a = 0x9800, 0x98ff do sp:write_u8(a, r()) end
    if thin == 1 then for i = 0, 31 do sp:write_u8(0x9800 + 4 * i, 100 + i % 20) end end      -- all sprites near one line
  end
end)
