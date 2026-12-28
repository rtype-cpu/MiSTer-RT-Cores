#!/bin/bash
# searches GitHub for another core of this game
J() { curl -s "$1"; }
for q in predators+fpga predators+mister predtors williams+predators; do echo "== $q"; J "https://api.github.com/search/repositories?q=$q&per_page=50" | grep -E '"(full_name|total_count|message)"' | cut -c1-120 | head -30; done
for r in Gehstock/New-FPGA-Stuff Gehstock/Mist_FPGA gyurco/Mist_FPGA MiSTer-devel/Distribution_MiSTer jotego/jtcores; do echo "== $r"; J "https://api.github.com/repos/$r/git/trees/HEAD?recursive=1" | grep -iE '"path".*(predat|predtor)|"message"|"truncated"' | head -5; done
for p in 1 2 3 4; do J "https://api.github.com/orgs/MiSTer-devel/repos?per_page=100&page=$p" | grep -iE '"full_name".*pred|"message"'; done; echo end
