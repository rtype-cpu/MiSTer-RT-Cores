#!/bin/sh
# Builds a clean copy in a new folder next to this one: build.sh <folder>. Needs Docker with Quartus 17.0.2
set -e
cd "$(dirname "$0")"; d=$1; [ -n "$d" ] && [ ! -e "$d" ]; mkdir -p "$d"
tar cf - --exclude=sim/obj --exclude=output_files --exclude=db --exclude=incremental_db . | tar xf - -C "$d"
cd "$d"; sed -i 's/NUM_PARALLEL_PROCESSORS ALL/NUM_PARALLEL_PROCESSORS 1/' Arcade-TimeAttacker.qsf
docker run --rm --cpus ${CPUS:-1} -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/project" -w /project theypsilon/quartus-lite-c5:17.0.2 sh -c 'quartus_sh --flow compile Arcade-TimeAttacker > build.log 2>&1'
