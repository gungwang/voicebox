

For an Arc A770 on Windows 11 you are on the `strata-inkling` Windows native path. The Linux-only `strata` Qwen engine is not tested natively on Windows, `engine/src/inkling2` is.

### Prerequisites

* Windows 11 Pro Insider Preview 26H2 – discrete GPU is supported
* Intel oneAPI 2026.1 or newer – DPC++ compiler `icx` / `icpx`
* Visual Studio 2022 Build Tools with C++ workload, Ninja
* `ONEAPI_DEVICE_SELECTOR=level_zero:gpu` will be required at run time

Install oneAPI, then open a Developer Command Prompt for VS2022 and run `setvars.bat` so `icx` is on PATH.

### Build `strata-inkling` for Alchemist / A770

A770 is Alchemist DG2. On Windows the build uses SYCL targets. Battlemage uses `intel_gpu_bmg_g21` / `intel_gpu_bmg_g31`. For Alchemist the target is `intel_gpu_alchemist` – on some toolchains it appears as `intel_gpu_dg2`. Use one of them and keep `spir64` for generic SPIR-V.

```bat
git clone https://github.com/Niko1221/Strata.git
cd Strata
```

Developer Command Prompt after `setvars.bat`:

```bat
cmake -S engine\src\inkling2 -B build-sycl-win -G Ninja ^
  -DCMAKE_BUILD_TYPE=Release ^
  -DCMAKE_C_COMPILER=icx -DCMAKE_CXX_COMPILER=icx ^
  -DSTRATA_ENABLE_SYCL=ON -DSTRATA_SYCL_NO_ONEMKL=ON ^
  "-DSTRATA_SYCL_TARGETS=spir64,intel_gpu_alchemist"
cmake --build build-sycl-win --target strata-inkling
```

If your oneAPI installation names the device `intel_gpu_dg2`, use that instead:

```bat
"-DSTRATA_SYCL_TARGETS=spir64,intel_gpu_dg2"
```

No AOT is required for Alchemist – the engine will JIT compile at first start, ~47 s first run.

### Run

```bat
set ONEAPI_DEVICE_SELECTOR=level_zero:gpu
set SYCL_CACHE_PERSISTENT=0
build-sycl-win\strata-inkling.exe --model <path> --max-context 32768
```

Notes for your hardware:

* A770 16 GB is Alchemist/i915 class. The small-card config is used automatically. Leave ~1.5 GB free VRAM.
* Ryzen 7 3700X is Zen2 AVX2 only. That is fine for models with `native_experts.txt` – IQ3_XXS, IQ3_S, NVFP4, Unsloth. An old Q2_0 folder needs AVX-512 and will abort with “this CPU cannot run the expert kernel”.
* 64 GB RAM is enough for mirroring experts when the model does not fit completely in VRAM.
* Draft layer MTP is not built for Intel cards, so latency is a little higher than NVIDIA/AMD.
* Windows 11 Insider Preview 26H2 should still expose Level Zero. Run `sycl-ls` after `ONEAPI_DEVICE_SELECTOR=level_zero:gpu` to confirm the Arc A770 is visible.

If you want the Linux Terminal route you need Linux – the Terminal and `strata launch --backend intel` are Linux only. On Windows you must build `strata-inkling` as above.

Want the exact CMake line for your installed oneAPI version? Tell me the output of `sycl-ls` and `icx --version`.