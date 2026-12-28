# gate.py obj: writes the code that tells whether a clock changed any register of the processor
import re,sys,glob
names=set()
for f in glob.glob('../rtl/spk286/*.sv')+['../rtl/cpu286.sv']:
    s=re.sub(r'//.*','',open(f).read())
    for m in re.finditer(r'(?:^|[;:)]|begin|else)\s*(\{[^{}]*\}|[A-Za-z_]\w*)\s*(?:\[[^=;]*?\]|\.\w+)*\s*<=',s,re.M): names|=set(re.findall(r'[A-Za-z_]\w*',m.group(1)))
h=open(sys.argv[1]+'/Vtop___024root.h').read(); L=[]; n=0; run=[]
for l in h.split('\n'):
    m=re.match(r'\s*(?:VL_\w+\([^;]*?\b|\S.*\b)(\w+)(?:,\d+,\d+(?:,\d+)?\))?;$',l)
    m2=re.search(r'(top__DOT__(?:emu__DOT__)?board__DOT__cpu__DOT__\w+)',l)
    if m2 and m2.group(1).split('__DOT__')[-1].split('__BRA__')[0] in names: run.append(m2.group(1)); n+=1
    elif run: L.append((run[0],run[-1])); run=[]
print('// %d registers in %d runs'%(n,len(L)))
print('#include <cstddef>\nstatic u8 g_b[16384];\n#define SPANS \\\n'+' \\\n'.join('S(%s, %s)'%x for x in L))
print("""static inline char *g_p(void *x) { return (char *)x; }
static void gate_save(Vtop___024root *r) { u8 *b = g_b;
#define S(x, y) { size_t n = g_p(&r->y) + sizeof(r->y) - g_p(&r->x); memcpy(b, &r->x, n); b += n; }
SPANS
#undef S
}
static bool gate_same(Vtop___024root *r) { u8 *b = g_b;
#define S(x, y) { size_t n = g_p(&r->y) + sizeof(r->y) - g_p(&r->x); if (memcmp(b, &r->x, n)) return false; b += n; }
SPANS
#undef S
return true; }""")
