#!/bin/sh
# Compiles geodesic_mex for all platforms, on a Mac with the Xcode tools and Docker.
# Only the headers of MATLAB are needed. Usage: build.sh /Applications/MATLAB_R20XXx.app
set -e
cd "$(dirname "$0")"
# A copy, since Docker cannot access the applications
include=$(mktemp -d)
trap 'rm -r "$include"' EXIT
cp "$1/extern/include/"*.h "$include"
cp "$1/extern/version/c_mexapi_version.c" "$include/version.cpp"
output="$PWD/../toolbox/+ni/+space/+surface/private"
options="-std=c++11 -O2 -ffp-contract=off -DNDEBUG -w -DMATLAB_MEX_FILE -DUSE_MEX_CMD -DMATLAB_MEXCMD_RELEASE=R2018a -DMX_COMPAT_64 -Igeodesic"

for arch in arm64:maca64 x86_64:maci64; do
	clang++ -arch ${arch%:*} -mmacosx-version-min=11 $options -bundle -undefined dynamic_lookup \
		-Wl,-exported_symbol,_mexFunction -Wl,-exported_symbol,_mexfilerequiredapiversion \
		-I"$include" -o "$output/geodesic_mex.mex${arch#*:}" geodesic_mex.cpp "$include/version.cpp"
done

# The libraries of MATLAB are replaced by empty ones, with the same names and functions.
docker run --rm -i --platform linux/amd64 -v "$PWD:/source:ro" -v "$include:/include:ro" -v "$output:/output" \
	-w /source -e OPTIONS="$options -I/include" ubuntu:24.04 sh -e <<'END'
apt-get update -qq
apt-get install -qq -y --no-install-recommends g++ g++-mingw-w64-x86-64 > /dev/null 2>&1
sources="geodesic_mex.cpp /include/version.cpp"
for name in mx mex; do
	gcc -shared -nostdlib -Wl,-soname,lib$name.so -o /tmp/lib$name.so -x c /dev/null
done
echo '{ global: mexFunction; mexfilerequiredapiversion; local: *; };' > /tmp/exported
g++ -shared -s -fPIC $OPTIONS -static-libstdc++ -static-libgcc -Wl,--version-script=/tmp/exported -Wl,--no-as-needed \
	-o /output/geodesic_mex.mexa64 $sources -L/tmp -lmx -lmex

x86_64-w64-mingw32-g++ -c $OPTIONS -o /tmp/geodesic_mex.o geodesic_mex.cpp
functions=$(x86_64-w64-mingw32-nm -u /tmp/geodesic_mex.o | awk '{print $2}' | sed 's/^__imp_//' | grep '^me\?x[A-Z]' | sort -u)
for name in mx mex; do
	{ echo "LIBRARY lib$name.dll"; echo EXPORTS; echo "$functions" | grep "^$name[A-Z]"; } > /tmp/$name.def
	(cd /tmp; x86_64-w64-mingw32-dlltool -d $name.def -l lib$name.a)
done
printf 'EXPORTS\nmexFunction\nmexfilerequiredapiversion\n' > /tmp/exported.def
x86_64-w64-mingw32-g++ -shared -static $OPTIONS -o /output/geodesic_mex.mexw64 $sources /tmp/exported.def -L/tmp -lmx -lmex
x86_64-w64-mingw32-strip /output/geodesic_mex.mexw64
END
