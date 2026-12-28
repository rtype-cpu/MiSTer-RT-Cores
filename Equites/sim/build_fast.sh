#!/bin/bash
# The same as "build.sh mametime", compiled with a profile: result in obj_pg/tb. usage: build_fast.sh <image>
cd "$(dirname "$0")"; P=$(mktemp -d)
for F in "-fprofile-generate=$P -fprofile-update=single" "-fprofile-use=$P -fprofile-partial-training -Wno-missing-profile"; do
  rm -rf obj_pg; sed "s#-march=native\" -o tb#-march=native $F\" -LDFLAGS \"${F%% *}\" -o tb#; s/N=obj_mt/N=obj_pg/" build.sh > build_tmp.sh; bash build_tmp.sh mametime
  mkdir -p $P/out; ./obj_pg/tb "$1" $P/out 20 in1=0C > /dev/null
done; rm -rf $P build_tmp.sh
