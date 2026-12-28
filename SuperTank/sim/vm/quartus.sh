#!/bin/sh
# quartus.sh dir : clean copy, then full build
cd ~/supertank; rm -rf $1; cp -r core $1; cd $1
[ -n "$2" ] && sed -i "s/NUM_PARALLEL_PROCESSORS ALL/NUM_PARALLEL_PROCESSORS $2/" SuperTank.qsf
docker run --rm -u $(id -u) -e HOME=/tmp -v $PWD:/b -w /b --entrypoint quartus_sh theypsilon/quartus-lite-c5:17.0.2 --flow compile SuperTank > build.log 2>&1
echo "exit $?"; grep -E "^Error|Critical Warning" build.log | head -20; grep -h "Slack" -A1 output_files/*.sta.summary | head -40; ls -la output_files/*.rbf
