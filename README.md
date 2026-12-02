# Build Kernel for Xiaomi POCO F3 GT / Redmi K40GE (ares) with SukiSU 
# Only for Android 12/13

### Building Toolchain is from [Mandi-Sa/clang](https://github.com/Mandi-Sa/clang)
### magiskboot binary from [magisk_bins_ndk](https://github.com/xiaoxindada/magisk_bins_ndk)
### kernel source code from [android_kernel_aresin](https://github.com/MerCuJerry/android_kernel_aresin)
### susfs upgrade Patch from [JackA1ltman/NonGKI_Kernel_Build_2nd](https://github.com/JackA1ltman/NonGKI_Kernel_Build_2nd)
### raw kernel is extract from Chinese version OS1.0.4.0.TKJCNXM OTA pack

## Experimental SukiSU-Nova build for Android 13

This recipe targets Redmi K40 Gaming (`ares`) on China HyperOS `OS1.0.4.0.TKJCNXM`, kernel `4.14.186AbzRaider-S-OSS-v1.0`. It builds Nova into the kernel with SUSFS and KPM disabled. The boot image requires an unlocked bootloader. Its modified kernel does not match the stock AVB hash descriptor.

On x86-64 Linux, install the kernel build dependencies (Ubuntu packages: `build-essential bc bison flex libelf-dev libssl-dev libncurses-dev liblz4-tool cpio xz-utils git patch curl p7zip-full`). Run these commands from this repository. Choose a new build directory on a Linux filesystem whose absolute path contains only ASCII letters, digits, underscores, periods, slashes, plus signs and hyphens.

```bash
mkdir -p inputs
curl -fL --retry 3 https://codeload.github.com/MerCuJerry/android_kernel_aresin/tar.gz/119324ec6a6fb551720a606c57d566e89aa306b5 -o inputs/ares-kernel-T.tar.gz
curl -fL --retry 3 https://codeload.github.com/SukiSU-Nova/SukiSU-Nova/tar.gz/4bec532dd447e2852aa8932afa768255350c103a -o inputs/nova.tar.gz
curl -fL --retry 3 https://github.com/Mandi-Sa/clang/releases/download/amd64-kernel-arm_static-22/llvm22.0.0-binutils2.44_amd64-kernel-arm_static-20251116.7z -o inputs/llvm22.7z
bash build-nova-a13.sh inputs build-nova-a13
(cd build-nova-a13 && sha256sum -c SHA256SUMS.txt)
```

The script checks all three downloads, applies the patches in `Patches/nova-a13/`, and repacks the repository's stock boot template. The output is `build-nova-a13/boot-ares-a13-nova.img`.

An earlier image built from these sources booted on one device with KernelSU shell access and SELinux enforcing across three warm reboots. The repacked image produced by this recipe still needs a device test. ARM32 `fstatat64`, module startup on a fresh installation and end-to-end peripheral operation remain unverified.
