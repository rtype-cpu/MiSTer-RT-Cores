# Run in the folder of the MAME 0.289 source. Adds the recording used by tb.cpp.
# Then: make SUBTARGET=gx SOURCES=src/mame/zaccaria/quasar.cpp
import re
p='src/devices/cpu/s2650/s2650.cpp'; s=open(p).read()
hook='''
#include <cstdio>
#include <cstdlib>
FILE *gx_trace = nullptr; static bool gx_init = false;
static inline void gx_log(uint8_t t, uint8_t d, uint16_t a, uint32_t c)
{
	if (!gx_init) { gx_init = true; const char *n = getenv("GXTRACE"); if (n) gx_trace = fopen(n, "wb"); }
	if (gx_trace) { uint8_t b[8] = { t, d, uint8_t(a), uint8_t(a >> 8), uint8_t(c), uint8_t(c >> 8), uint8_t(c >> 16), uint8_t(c >> 24) }; fwrite(b, 1, 8, gx_trace); }
}
'''
i=s.index('// condition code changes for a byte'); s=s[:i]+hook+'\n'+s[i:]
s=s.replace('#define RDMEM(addr) m_program.read_byte(addr)','#define RDMEM(addr) gx_rd(addr)')
def sub(a,b,n=None):
    global s
    c=s.count(a); assert c and (n is None or c==n),(a,c); s=s.replace(a,b)
sub('inline void s2650_device::set_psu','inline uint8_t s2650_device::gx_rd(uint16_t a) { uint8_t d = m_program.read_byte(a); gx_log(1, d, a, total_cycles()); return d; }\n\ninline void s2650_device::set_psu',1)
sub('	m_program.write_byte(address, source)','	{ uint8_t gd = source; gx_log(2, gd, address, total_cycles()); m_program.write_byte(address, gd); }',1)
s=s.replace('m_data.read_byte(S2650_CTRL_PORT);','gx_l(3, 0, m_data.read_byte(S2650_CTRL_PORT));').replace('m_data.read_byte(S2650_DATA_PORT);','gx_l(4, 0, m_data.read_byte(S2650_DATA_PORT));')
sub('m_reg[m_r] = m_io.read_byte(ARG());','{ uint8_t pa = ARG(); m_reg[m_r] = gx_l(5, pa, m_io.read_byte(pa)); }')
s=s.replace('m_data.write_byte(S2650_CTRL_PORT,m_reg[m_r]);','m_data.write_byte(S2650_CTRL_PORT,gx_l(6, 0, m_reg[m_r]));').replace('m_data.write_byte(S2650_DATA_PORT, m_reg[m_r]);','m_data.write_byte(S2650_DATA_PORT, gx_l(7, 0, m_reg[m_r]));')
m=re.search(r'm_io\.write_byte\(\s*ARG\(\),\s*m_reg\[m_r\]\);',s); print(m)
s=s.replace(m.group(0),'{ uint8_t pa = ARG(); m_io.write_byte(pa, gx_l(8, pa, m_reg[m_r])); }')
sub('			int vector = m_intack_handler();','			int vector = m_intack_handler(); gx_log(9, vector, m_page + m_iar, total_cycles());',1)
sub('		m_ir = ROP();','		m_ir = ROP(); gx_log(0, m_ir, m_ppc, total_cycles());',1)
sub('	if (!m_sense_handler.isunset())\n	{\n		if (m_sense_handler())\n			m_psu |= SI;\n		else\n			m_psu &= ~SI;\n	}','	if (!m_sense_handler.isunset())\n	{\n		if (m_sense_handler())\n			m_psu |= SI;\n		else\n			m_psu &= ~SI;\n		gx_log(10, m_psu, 0, total_cycles());\n	}',1)
open(p,'w').write(s)
p='src/devices/cpu/s2650/s2650.h'; s=open(p).read()
i=s.index('	inline void set_psu'); s=s[:i]+'	inline uint8_t gx_rd(uint16_t a);\n	uint8_t gx_l(uint8_t t, uint16_t a, uint8_t d);\n'+s[i:]
open(p,'w').write(s)
p='src/devices/cpu/s2650/s2650.cpp'; s=open(p).read()
s=s.replace('void s2650_device::device_reset()','uint8_t s2650_device::gx_l(uint8_t t, uint16_t a, uint8_t d) { gx_log(t, d, a, total_cycles()); return d; }\n\nvoid s2650_device::device_reset()'); open(p,'w').write(s)
p='src/devices/machine/s2636.h'; s=open(p).read()
s=s.replace('	void write_intack(int state);','	void write_intack(int state);\n	uint8_t const *gx_regs() const { return m_registers; }',1); open(p,'w').write(s)

p='src/mame/zaccaria/quasar.cpp'; s=open(p).read()
s=s.replace('namespace {','#include <cstdio>\n#include <cstdlib>\nextern FILE *gx_trace;\nstatic FILE *gx_snd = nullptr;\n\nnamespace {',1)
s=s.replace('	void video_page_select_w(offs_t offset, u8 data);','	void gx_dump(bitmap_ind16 *bitmap);\n	FILE *m_gxf = nullptr;\n	void video_page_select_w(offs_t offset, u8 data);',1)
dump="""
// 'before' = effect control, collision, page, io page, 3x256 PVI, 256 bullets, 1K codes, 1K colours, 1K effects
// 'after' = collision, 3x256 PVI, 232x240 pens as 16 bits (lines 16-255)
void quasar_state::gx_dump(bitmap_ind16 *bitmap)
{
	if (!m_gxf) { const char *n = getenv("GXFRAMES"); if (!n) return; m_gxf = fopen(n, "wb"); }
	if (!bitmap)
	{
		u8 h[4] = { m_effectcontrol, m_collision, m_page, m_io_page };
		fwrite(h, 1, 4, m_gxf);
	}
	else fwrite(&m_collision, 1, 1, m_gxf);
	for (int i = 0; i < 3; i++) fwrite(m_s2636[i]->gx_regs(), 1, 256, m_gxf);
	if (!bitmap)
	{
		fwrite(&m_bullet_ram[0], 1, 256, m_gxf); fwrite(&m_video_ram[0], 1, 1024, m_gxf); fwrite(&m_color_ram[0], 1, 1024, m_gxf); fwrite(&m_effectram[0], 1, 1024, m_gxf);
		if (gx_trace) { u8 b[8] = { 11, 0, 0, 0, 0, 0, 0, 0 }; u32 c = m_maincpu->total_cycles(); b[4] = c; b[5] = c >> 8; b[6] = c >> 16; b[7] = c >> 24; fwrite(b, 1, 8, gx_trace); }
	}
	else for (int y = 16; y < 256; y++) fwrite(&bitmap->pix(y, 0), 2, 232, m_gxf);
}

"""
i=s.index('u32 quasar_state::screen_update'); s=s[:i]+dump+s[i:]
a='	for (int offs = 0; offs < 0x0400; offs++)'
i=s.index('u32 quasar_state::screen_update'); s=s[:i]+s[i:].replace('{\n','{\n	gx_dump(nullptr);\n',1)
i=s.index('u32 quasar_state::screen_update'); s=s[:i]+s[i:].replace('	return 0;\n}','	gx_dump(&bitmap);\n	return 0;\n}',1)
# sound: every write to the latch and to the DAC with its time in ns
s=s.replace('set("dac", FUNC(dac_byte_interface::data_w));','set([this](u8 d) { gx_s(1, d); subdevice<dac_byte_interface>("dac")->data_w(d); });')
s=s.replace('	void gx_dump(bitmap_ind16 *bitmap);','	void gx_dump(bitmap_ind16 *bitmap);\n	void gx_s(u8 t, u8 d) { static bool in = false; if (!in) { in = true; const char *n = getenv("GXSOUND"); if (n) gx_snd = fopen(n, "w"); } if (gx_snd) fprintf(gx_snd, "%lld %d %02x\\n", (long long)(machine().time().as_double() * 1e9), t, d); }',1)
s=s.replace('	// lower nibble = command to I8035','	gx_s(0, data);\n	// lower nibble = command to I8035',1)
open(p,'w').write(s)
# GXBOARD=1: the rules of the circuit diagram instead of MAME's. All characters collide, a shell is one
# dot and hides behind characters, the free bits of the collision port read 1.
# GXVBL: length of the vertical blanking in us.
s=open(p).read()
s=s.replace('static FILE *gx_snd = nullptr;','static FILE *gx_snd = nullptr;\nstatic bool gx_board() { static bool const b = getenv("GXBOARD") != nullptr; return b; }',1)
s=s.replace('		if ((m_color_ram[offs] & 7) == 0)','		if (gx_board() || (m_color_ram[offs] & 7) == 0)',1)
s=s.replace('			for (int ct = 0; ct < 4; ct++)','			for (int ct = 0; ct < (gx_board() ? 1 : 4); ct++)',1)
s=s.replace('					bitmap.pix(by, bx) = 7;','					if (!gx_board() || bitmap.pix(by, bx) >= 0x208) bitmap.pix(by, bx) = 7;',1)
s=s.replace('	return m_collision;\n','	return m_collision | (gx_board() ? 0xf0 : 0);\n',1)
s=s.replace('		m_collision = 0;\n\n	return 0;','		m_collision = 0;\n\n	return gx_board() ? 0x88 : 0;',1)
s=s.replace('ATTOSECONDS_IN_USEC(3500)','ATTOSECONDS_IN_USEC(getenv("GXVBL") ? atoi(getenv("GXVBL")) : 3500)',1)
open(p,'w').write(s)
s=open(p).read()
s=s.replace('		// background for Collision Detection (it can only hit certain items)','''		// The PROM lets the effects through where its bit 3 is set
		if (gx_board())
			for (int oy = 0; oy < 8; oy++)
				for (int ox = 0; ox < 8; ox++)
				{
					int const pen = (m_color_ram[offs] & 7) * 8 + m_gfxdecode->gfx(0)->get_data(code)[oy * m_gfxdecode->gfx(0)->rowbytes() + ox];
					if (BIT(memregion("proms")->base()[pen], 3)) bitmap.pix(y + oy, x + ox) = forecolor;
				}

		// background for Collision Detection (it can only hit certain items)''',1)
open(p,'w').write(s)
# GXPOKE="screen:address:value,...": writes to memory at a screen, to reach the later parts of the game
s=open(p).read()
s=s.replace('	gx_dump(nullptr);\n','''	{
		static int gx_n = 0; gx_n++;
		for (const char *q = getenv("GXPOKE"); q && *q; q = strchr(q, ',') ? strchr(q, ',') + 1 : nullptr)
		{
			int f, a, v;
			if (sscanf(q, "%d:%x:%x", &f, &a, &v) == 3 && f == gx_n)
			{
				m_maincpu->space(AS_PROGRAM).write_byte(a, v);
				u8 b[8] = { 12, u8(v), u8(a), u8(a >> 8), 0, 0, 0, 0 }; if (gx_trace) fwrite(b, 1, 8, gx_trace);
			}
		}
	}
	gx_dump(nullptr);
''',1).replace('#include <cstdlib>\n','#include <cstdlib>\n#include <cstring>\n',1)
open(p,'w').write(s)
