#include <cstdlib>
extern "C" int seed_env() { const char *s = getenv("SEED"); return s ? atoi(s) : 0; }
