#!/usr/bin/env python3
"""mame_order.py <MAME 0.276 source folder>: changes MAME so that both processors work in the order of the clocks.
MAME lets each processor run for 4 clocks at a time and reads at the start of a bus cycle. When both use the same byte of the
common RAM within some clocks, the order is then not that of the board. Changes: slices of one clock, data reads one clock
after the point where a write of the same cycle would be, and a write is seen from the next clock on. No instruction gets longer.
Build with SOURCES=src/mame/sunelectronics/route16.cpp SUBTARGET=route16"""
import re, sys
D = sys.argv[1]
def sub(f, L):
    p = f'{D}/{f}'; s = open(p).read()
    for a, b, n in L:
        assert s.count(a) == n, (a, s.count(a)); s = s.replace(a, b)
    open(p, 'w').write(s)
sub('src/devices/cpu/z80/z80.lst', [
    ('macro   rm\n\tm_memrq_cycles !! TDAT8 = data_read(TADR);', 'macro   rm\n\t+ 1\n\tm_memrq_cycles-1 !! TDAT8 = data_read(TADR);', 1),
    ('macro   pop\n\tm_memrq_cycles !! TDAT_L = stack_read(SP);\n\tSP++;\n\tm_memrq_cycles !! TDAT_H = stack_read(SP);',
     'macro   pop\n\t+ 1\n\tm_memrq_cycles-1 !! TDAT_L = stack_read(SP);\n\tSP++;\n\t+ 1\n\tm_memrq_cycles-1 !! TDAT_H = stack_read(SP);', 1)])
p = f'{D}/src/mame/sunelectronics/route16.cpp'; s = open(p).read()
s, n = re.subn(r'config\.set_maximum_quantum\(attotime::from_hz\(m_cpu1->clock\(\) / 4\)\);|config\.set_perfect_quantum\(m_cpu1\);', 'config.set_perfect_quantum(m_cpu1);', s); assert n == 1
o = []; cpu = 0
for l in s.split('\n'):
    m = re.match(r'void \w+::\w+_cpu([12])_map\(', l)
    if m: cpu = int(m[1]) - 1
    if '.ram().share("sharedram")' in l: l = f'\tmap(0x4000, 0x43ff).rw(FUNC(route16_state::order_r<{cpu}>), FUNC(route16_state::order_w<{cpu}>));'
    o.append(l)
s = '\n'.join(o)
i = s.index('class route16_state'); j = s.index('\n};', i)
s = s[:j] + '''
public:
	u8 m_order_ram[0x400]{}, m_order_old[2]{};
	offs_t m_order_adr[2]{};
	u64 m_order_time[2]{};
	template <int N> u8 order_r(offs_t a)
	{
		cpu_device &c = N ? *m_cpu2 : *m_cpu1;
		if (m_order_time[!N] == c.total_cycles() && m_order_adr[!N] == a) return m_order_old[!N];
		return m_order_ram[a];
	}
	template <int N> void order_w(offs_t a, u8 d)
	{
		cpu_device &c = N ? *m_cpu2 : *m_cpu1;
		if (!machine().side_effects_disabled()) { m_order_old[N] = m_order_ram[a]; m_order_adr[N] = a; m_order_time[N] = c.total_cycles(); }
		m_order_ram[a] = d;
	}''' + s[j:]
open(p, 'w').write(s)
