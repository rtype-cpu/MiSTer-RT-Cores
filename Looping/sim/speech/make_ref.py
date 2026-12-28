#!/usr/bin/env python3
"""Turns MAME's tms5220.cpp and tms5220.h into ref.h for tb.cpp.
Usage: make_ref.py <folder with tms5220.cpp, tms5220.h and tms5110r.hxx> > ref.h"""
import re, sys
w = sys.argv[1] + '/'
h, c = open(w + 'tms5220.h').read(), open(w + 'tms5220.cpp').read()
b = h.index('private:', h.index('class tms5220_device'))
body = re.sub(r'devcb_\w+', 'cb', h[b + 8:h.index('\n};', b)])
body = body.replace('const int m_variant;', 'int m_variant=9;').replace('sound_stream *m_stream;', '')
body = body.replace('emu_timer *m_timer_io_ready;', 'T0 *m_timer_io_ready=new T0;')
print('''#include <cstdint>
#include <cstdio>
#include <algorithm>
#include <iterator>
typedef uint8_t u8; typedef unsigned offs_t;
struct cb{bool isunset()const{return true;} template<class...A> int operator()(A...){return 0;}};
struct T0{template<class...A> void adjust(A...){}};
#define LOGMASKED(...) do{}while(0)
#define save_item(...)
class tms5220_device{public:
 int clocks_to_attotime(int a){return a;}
 void reset(){device_reset();} void device_reset(); void init();
''' + body + '\n};')
print(c[c.index('/* *****optional defines***** */'):c.index('// Pull in the ROM tables')].replace('#include "logmacro.h"', ''))
print('#include "tms5110r.hxx"\n#define NAME(x) x')
print(c[c.index('void tms5220_device::printbits'):c.index('void tms5220_device::device_start')].rsplit('//----', 2)[0])
print(c[c.index('void tms5220_device::device_reset'):c.index('TIMER_CALLBACK_MEMBER(tms5220_device::set_io_ready)')])
print('void tms5220_device::init(){m_coeff=&tms5220_coeff;m_io_ready=true;m_true_timing=false;m_rs_ws=3;'
      'm_write_latch=0;m_schedule_dummy_read=false;device_reset();m_pitch_zero=false;}')
