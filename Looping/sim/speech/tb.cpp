#include "ref.h"
#include "Vtms5220.h"
#include "verilated.h"
#include <vector>
#include <cstdlib>
int main(int c,char**v){ // tb bytesfile seed samples
 std::vector<int> B;int x;FILE*f=fopen(v[1],"r");while(fscanf(f,"%x",&x)==1)B.push_back(x);
 srand(atoi(v[2]));int N=atoi(v[3]);int mode=atoi(v[4]);
 auto*r=new tms5220_device;r->init();auto*t=new Vtms5220;
 auto tk=[&]{t->clk=1;t->eval();t->clk=0;t->eval();};
 t->reset=1;for(int i=0;i<5;i++)tk();t->reset=0;
 size_t p=0;long n=0,bad=0,talk=0,irqs=0;int ce=0;int cool=0;
 while(n<N){
  t->ce=(++ce%30)==0;tk();
  if(t->sample){int16_t s;bool tk0=r->m_TALKD;r->process(&s,1);int q=tk0?(s>>8):0;talk+=tk0;
   if((signed char)t->sound!=q){if(bad++<10)printf("sample %ld ref %d dut %d\n",n,q,(signed char)t->sound);}n++;cool=300+rand()%200;}
  t->wr_stb=0;t->rd_stb=0;
  if(cool&&--cool==0){ // between samples: maybe write or read
   if((t->irq_n==0)!=r->m_irq_pin||(!r->m_RDB_flag&&(t->dout>>5)!=(r->talk_status()<<2|r->m_buffer_low<<1|r->m_buffer_empty))){if(bad++<10)printf("flags at %ld ref irq%d ts%d bl%d be%d dut irq%d %02x\n",n,r->m_irq_pin,r->talk_status(),r->m_buffer_low,r->m_buffer_empty,!t->irq_n,t->dout);}
   int k=rand()%100;
   bool wr= r->m_command_register!=0xff ? false : mode? k<10 : (r->m_fifo_count<14&&k<40);
   if(wr&&p<B.size()){int b=B[p++]; if(p==B.size())p=0; if(mode==1&&rand()%50==0)b=(rand()%8)<<4;t->din=b;t->wr_stb=1;r->m_write_latch=b;r->m_data_latched=true;r->data_write(b);cool=0;}
   else if(k>95){t->rd_stb=1;r->status_read(true);irqs++;}
  }
 }
 printf("samples %ld talking %ld mismatches %ld reads %ld\n",n,talk,bad,irqs);return bad!=0;}
