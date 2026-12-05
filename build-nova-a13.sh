#!/usr/bin/env bash
set -euo pipefail

if (( $# != 2 )); then
    echo "Usage: bash build-nova-a13.sh INPUT_ARCHIVE_DIR NEW_BUILD_DIR" >&2
    exit 2
fi
repo=$(cd "$(dirname "$0")" && pwd -P)
inputs=$(cd "$1" && pwd -P)
export LC_ALL=C TZ=UTC

(cd "$inputs" && sha256sum -c - <<'SUMS'
a176ce2a33fddae94f37b12f5b3e7b843abcc6d4a55ec9bcd4afe29764bbc180  ares-kernel-T.tar.gz
afc4c9bc6217d22435530723a7c2650c206ed90021bff95b0d5489ce79cf4395  nova.tar.gz
cd4481ffdc3a9d13c0c84c69ec335259c450dd67541a3cc810a865833ca24a31  llvm22.7z
SUMS
)

work=$(realpath -m -- "$2")
if [[ ! "$work" =~ ^/[A-Za-z0-9_./+-]+$ ]]; then
    echo "The build path may contain only ASCII letters, digits, _, ., /, + and -." >&2
    exit 2
fi
mkdir -- "$work"
cd -- "$work"
mkdir kernel SukiSU-Nova toolchain pack
tar -xzf "$inputs/ares-kernel-T.tar.gz" -C kernel --strip-components=1
tar -xzf "$inputs/nova.tar.gz" -C SukiSU-Nova --strip-components=1
7za x -otoolchain "$inputs/llvm22.7z" >/dev/null
patch --batch --forward --fuzz=0 -d kernel -p1 < "$repo/Patches/nova-a13/ares-source.patch"
patch --batch --forward --fuzz=0 -d SukiSU-Nova -p1 < "$repo/Patches/nova-a13/nova-source.patch"
ln -s ../../SukiSU-Nova/kernel kernel/drivers/kernelsu

export PATH="$work/toolchain/bin:$PATH"
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=ares KBUILD_BUILD_VERSION=1
export KBUILD_BUILD_TIMESTAMP='Sun Nov 15 17:23:29 UTC 2026'
# Nova normally derives these fields from a live GitHub query.
args=(LLVM=1 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
      CROSS_COMPILE_ARM32=arm-linux-gnueabi- CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
      CC=clang LD=ld.lld HOSTLD=ld.lld O=out
      "KCFLAGS=-O2 -fdebug-prefix-map=$work=/usr/src/ares" KCFLAGS_PERF=-O3
      CURL_BIN=false KSU_VERSION=30007 KSU_VERSION_FULL=v3.0.0-4bec532d@builtin)

clang --version
ld.lld --version
gcc --version
make -C kernel "${args[@]}" ares_user_defconfig
for setting in 'CONFIG_KSU=y' '# CONFIG_KSU_SUSFS is not set' '# CONFIG_KPM is not set'; do
    grep -Fx -- "$setting" kernel/out/.config
done
make -C kernel -j"$(nproc)" "${args[@]}" all
awk '
    BEGIN {
        split("ksu_install_rc_hook ksu_handle_vfs_read ksu_handle_vfs_fstat _stext _etext __init_begin __init_end", symbols)
        for (idx in symbols) required[symbols[idx]] = 1
    }
    $3 in required {
        count[$3]++
        if (length($1) == 16 && $1 ~ /^[[:xdigit:]]+$/)
            addr[$3] = "x" tolower($1)
    }
    END {
        for (name in required) {
            if (count[name] != 1 || !(name in addr)) {
                print "System.map: expected one valid address for " name > "/dev/stderr"
                failed = 1
            }
        }
        if (failed) exit 1
        if (addr["_stext"] >= addr["_etext"] || addr["__init_begin"] >= addr["__init_end"]) {
            print "System.map: invalid text or init bounds" > "/dev/stderr"
            exit 1
        }
        for (idx = 1; idx <= 3; idx++) {
            name = symbols[idx]
            value = addr[name]
            if (value < addr["_stext"] || value >= addr["_etext"] ||
                (value >= addr["__init_begin"] && value < addr["__init_end"])) {
                print "System.map: " name " at " substr(value, 2) " is not in retained text" > "/dev/stderr"
                failed = 1
            }
        }
        exit failed
    }
' kernel/out/System.map
grep -Fx '4.14.186AbzRaider-S-OSS-v1.0' kernel/out/include/config/kernel.release

cd pack
tar -xzf "$repo/Magiskboot/boot.tar.gz" boot.img
echo '8185f4951f9ff4a22cd024530ccf135abdc0f2db44ae4bb416b6b1b01b88a130  boot.img' | sha256sum -c -
install -m 755 "$repo/Magiskboot/magiskboot" magiskboot
./magiskboot unpack boot.img
cp ../kernel/out/arch/arm64/boot/Image kernel
./magiskboot repack boot.img ../boot-ares-a13-nova.img
cd ..
sha256sum boot-ares-a13-nova.img kernel/out/arch/arm64/boot/Image > SHA256SUMS.txt
cat SHA256SUMS.txt
