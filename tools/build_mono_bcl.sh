#!/bin/sh
# Build the open-source Mono 4.8 (unity-5.6-mbe) BCL assemblies required by The Forest
# and copy them into build/mono-bcl/ and android/app/src/main/assets/mono_bcl/.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC=$ROOT/third_party/mono
DST=$ROOT/build/mono-bcl
ASSETS=$ROOT/android/app/src/main/assets/mono_bcl

if [ ! -f "$SRC/configure" ]; then
  (cd "$SRC" && NOCONFIGURE=1 ./autogen.sh)
fi

mkdir -p "$DST" "$ASSETS"

# In-tree mcs helpers needed by the BCL build:
#  - common/Consts.cs is generated from Consts.cs.in (corlib.sources includes it)
#  - build/deps must exist before gensources.sh runs for the *test* response
#    files (those rules do not depend on the deps/.stamp target)
mkdir -p "$SRC/mcs/build/deps"
make -C "$SRC/mcs/build" MONO_VERSION=4.8.0

# Build order follows Mono's mcs/class/Makefile net_4_x_dirs: Mono.Posix must
# exist before System.Core (its net_4_x build references Mono.Posix.dll) and
# System.XML depends on System.Configuration/System.Security.
# System.Xml.Linq (net_4_x) additionally references System.Runtime.Serialization,
# which needs System.Data, System.ServiceModel.Internals and SMDiagnostics.
ASSEMBLIES="corlib Mono.Security System System.XML Mono.Posix System.Core System.Security System.Configuration System.Transactions Mono.Data.Tds System.EnterpriseServices System.Numerics System.Data System.ServiceModel.Internals SMDiagnostics System.Runtime.Serialization System.Xml.Linq"
DLLS="mscorlib.dll System.dll System.Xml.dll Mono.Security.dll System.Configuration.dll System.Core.dll System.Security.dll System.Transactions.dll Mono.Data.Tds.dll System.EnterpriseServices.dll System.Numerics.dll System.Data.dll System.ServiceModel.Internals.dll SMDiagnostics.dll System.Runtime.Serialization.dll System.Xml.Linq.dll Mono.Posix.dll"

# The BCL is cross-built with the system Mono toolchain (mono-devel):
#  - MCS / BOOTSTRAP_MCS=mcs: use the installed C# compiler instead of the
#    in-tree compiler that only a full `make -C mcs` bootstrap would produce.
#  - SN="sn -q": sign with the installed `sn` tool instead of
#    class/lib/build/sn.exe (which does not exist in a clean checkout).
#  - STRING_REPLACER=true: skip the post-compile cil-stringreplacer.exe pass
#    (also not present in a clean checkout; keeps English resource strings).
if ! command -v sn >/dev/null 2>&1 || ! command -v mcs >/dev/null 2>&1; then
  echo "ERROR: 'sn' and 'mcs' are required (install mono-devel)" >&2
  exit 1
fi

for dir in $ASSEMBLIES; do
  make -C "$SRC/mcs/class/$dir" PROFILE=net_4_x RUNTIME=mono \
    MCS=mcs BOOTSTRAP_MCS=mcs SN="sn -q" RESGEN=true STRING_REPLACER=true
done

for dll in $DLLS; do
  cp "$SRC/mcs/class/lib/net_4_x/$dll" "$DST/$dll"
  cp "$SRC/mcs/class/lib/net_4_x/$dll" "$ASSETS/$dll"
done

ls -lh "$ASSETS"
