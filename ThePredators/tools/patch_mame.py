# Test copy of the driver: PRED_RAW=1 gives the picture timing of the core, PRED_LOG=<file> logs what the 68000 writes
import sys
p=sys.argv[1]; s=open(p).read()
s=s.replace('#include <array>','#include <array>\n#include <cstdio>\n#include <cstdlib>',1)
s=s.replace('namespace {\n\nclass predators_state','namespace {\n\nstatic FILE *plog() { static FILE *f = getenv("PRED_LOG") ? fopen(getenv("PRED_LOG"), "w") : nullptr; return f; }\n\nclass predators_state',1)
a='	screen_state &s_state = m_screen_state[screen];\n\n	int const byte_offset'
assert a in s
s=s.replace(a,'	if (plog()) fprintf(plog(), "%.6f %d %02x %04x %04x\\n", machine().time().as_double(), screen, (offset & 0xf8) << 1, data, mem_mask);\n'+a,1)
a='	m_predsnd[offset]->sound_w(data);'
assert a in s
s=s.replace(a,'	if (plog()) fprintf(plog(), "%.6f S%d %02x\\n", machine().time().as_double(), int(offset), data);\n'+a,1)
a='		screen->set_visarea(48, 436 - 1, 20, 252 - 1);'
assert a in s
s=s.replace(a,a+'\n		if (getenv("PRED_RAW")) screen->set_raw(XTAL(8\'000\'000), 512, 48, 436, 260, 20, 252);',1)
open(p,'w').write(s)
