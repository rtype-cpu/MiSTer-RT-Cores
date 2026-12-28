#!/usr/bin/env python3
"""make_ref2650.py s2650.cpp out.h : MAME's processor without the rest of MAME, for tb_cpu.cpp"""
import sys
s = open(sys.argv[1]).read()
a = s.index('// condition code changes for a byte'); b = s.index('#if INLINE_EA', a)
c = s.index('void s2650_device::execute_run()')
m = s[a:b].replace('inline ', '').replace('s2650_device::', '').replace('util::sext', 'sext')
t = m.index('static const uint8_t ccc'); 
run = s[c:].replace('s2650_device::', '').replace('debugger_instruction_hook(m_page + m_iar);', '').replace('logerror("%s: illegal opcode $%02X @ $%04X\\n", tag(), m_ppc, m_ir);', '')
open(sys.argv[2], 'w').write(m.replace('static const uint8_t ccc', 'const uint8_t ccc') .replace('LOG("S2650', '//LOG("S2650') +
 '#define REL_EA(page) _REL_EA(page)\n#define REL_ZERO(page) _REL_ZERO(page)\n#define ABS_EA() _ABS_EA()\n#define BRA_EA() _BRA_EA()\n' + run)
