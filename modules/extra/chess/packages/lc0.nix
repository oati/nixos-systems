{
  config,
  lib,
  stdenv,
  fetchFromGitHub,
  symlinkJoin,
  meson,
  ninja,
  pkg-config,
  python3,
  abseil-cpp,
  zlib,
  gtest,

  # BLAS and Eigen backends (CPU)
  blasSupport ? true,
  # "dnnl" (oneDNN's sgemm) or "eigen"
  blasProvider ? "dnnl",
  eigen,
  ispc,
  onednn,

  # ONNX backends
  # available execution providers follow onnxruntime's own cudaSupport / rocmSupport (MIGraphX)
  # on by default only with ROCm, where MIGraphX is the GPU backend that needs no target
  # without a GPU, onnx-cpu would outrank the faster BLAS backend; CUDA has lc0's native backend
  onnxSupport ? config.rocmSupport,
  onnxruntime,

  # HIP backends
  # opt-in rather than config.rocmSupport, since it needs rocmGpuTargets set to one architecture
  rocmSupport ? false,
  rocmPackages,
  # lc0 compiles its HIP kernels for exactly one architecture, so this must be a single-element list
  rocmGpuTargets ? rocmPackages.clr.localGpuTargets or rocmPackages.clr.gpuTargets,

  # CUDA backends
  cudaSupport ? config.cudaSupport,
  cudaPackages ? { },
  # lc0 compiles its CUDA kernels for one architecture
  # or for all major architectures if given several
  cudaCapabilities ? cudaPackages.backendStdenv.cudaCapabilities,

  # SYCL backends for Intel GPUs
  syclSupport ? false,
  intel-oneapi-toolkit,
  mkl,
}:
let
  useDnnl = blasSupport && blasProvider == "dnnl";
  # lc0 looks for lib/ and include/
  dnnlDir = symlinkJoin {
    name = "onednn-combined";
    paths = [
      onednn
      onednn.dev
    ];
  };

  hipComponents = with rocmPackages; [
    clr
    hipblas
    hipblas-common
  ];
  cudaComponents = with cudaPackages; [
    cuda_cudart
    libcublas
  ];

  # meson array options are comma-separated
  mesonList = name: values: lib.mesonOption name (lib.concatStringsSep "," values);
  includeDirs = map (p: "${lib.getDev p}/include");
  libDirs = map (p: "${lib.getLib p}/lib");

  effectiveStdenv =
    if syclSupport then
      intel-oneapi-toolkit.stdenv
    else if cudaSupport then
      cudaPackages.backendStdenv
    else if rocmSupport then
      # HIP backend's host sources include HIP headers that only clang parses
      rocmPackages.stdenv
    else
      stdenv;
in
assert lib.assertOneOf "blasProvider" blasProvider [
  "dnnl"
  "eigen"
];
assert lib.assertMsg (
  rocmSupport -> lib.length rocmGpuTargets == 1
) "lc0: rocmSupport requires rocmGpuTargets to be a single architecture";
effectiveStdenv.mkDerivation (finalAttrs: {
  pname = "lc0";
  version = "0.34.0-unstable-2026-12-31";

  src = fetchFromGitHub {
    owner = "LeelaChessZero";
    repo = "lc0";
    rev = "ee70687b9e3182b38944523d75a2e156df55b498";
    hash = "sha256-F8jDnNMFxipeqWfF25eJuw2YE0NGp6LHB8gRU1r+srI=";
    fetchSubmodules = true;
  };

  __structuredAttrs = true;
  strictDeps = true;

  # ONNX backend writes its TensorRT/MIGraphX caches next to the binary
  # use lc0's user cache directory instead
  # see https://github.com/LeelaChessZero/lc0/issues/2414
  # utils/filesystem.h is self-contained and include-guarded
  # so it can go first regardless of how the includes change
  postPatch = ''
    patchShebangs scripts

    sed -i '1i #include "utils/filesystem.h"' src/neural/backends/onnx/network_onnx.cc
    substituteInPlace src/neural/backends/onnx/network_onnx.cc --replace-fail \
      'CommandLine::BinaryDirectory()' '(GetUserCacheDirectory() + "lc0")'
  '';

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    python3
  ]
  ++ lib.optional blasSupport ispc
  ++ lib.optional rocmSupport rocmPackages.clr
  ++ lib.optional cudaSupport cudaPackages.cuda_nvcc;

  buildInputs = [
    abseil-cpp
    zlib
  ]
  ++ lib.optional blasSupport eigen
  ++ lib.optional useDnnl onednn
  ++ lib.optional onnxSupport onnxruntime
  ++ lib.optionals rocmSupport hipComponents
  ++ lib.optionals cudaSupport cudaComponents
  ++ lib.optionals syclSupport [
    intel-oneapi-toolkit
    mkl
  ];

  checkInputs = [ gtest ];

  # SYCL device code has no glibc for fortify's __*_chk calls
  hardeningDisable = lib.optional syclSupport "fortify";

  mesonFlags = [
    (lib.mesonBool "gtest" finalAttrs.doCheck)

    # don't tune for the build machine
    (lib.mesonBool "native_arch" false)
    (lib.mesonBool "ispc_native_only" false)

    # Apple-only backends
    (lib.mesonBool "accelerate" false)
    (lib.mesonEnable "metal" false)
  ]
  # these backends only support pre-transformer nets
  ++ map (option: lib.mesonBool option false) [
    "onednn"
    "opencl"
    "cudnn"
    "openblas"
    "mkl"
  ]

  # BLAS
  ++ [
    (lib.mesonBool "blas" blasSupport)
    (lib.mesonBool "dnnl" useDnnl)
  ]
  ++ lib.optional useDnnl (lib.mesonOption "dnnl_dir" "${dnnlDir}")

  # ONNX
  ++ [ (lib.mesonBool "onnx" onnxSupport) ]
  ++ lib.optionals onnxSupport [
    (lib.mesonOption "onnx_libdir" "${lib.getLib onnxruntime}/lib")
    (lib.mesonOption "onnx_include" "${lib.getDev onnxruntime}/include")
  ]

  # ROCm / HIP
  ++ [ (lib.mesonBool "hip" rocmSupport) ]
  ++ lib.optionals rocmSupport [
    (mesonList "hip_include" (includeDirs hipComponents))
    (mesonList "hip_libdirs" (libDirs hipComponents))
    (lib.mesonOption "amd_gfx" (lib.head rocmGpuTargets))
    # the HIP kernel objects are linked into a non-LTO host build
    (lib.mesonBool "b_lto" false)
  ]

  # CUDA
  ++ [
    (lib.mesonBool "nvcc" cudaSupport)
    (lib.mesonBool "plain_cuda" cudaSupport)
  ]
  ++ lib.optionals cudaSupport [
    (lib.mesonBool "native_cuda" false)
    (lib.mesonBool "cutlass" false)
    (mesonList "cudnn_include" (includeDirs cudaComponents))
    (mesonList "cudnn_libdirs" (libDirs cudaComponents))
  ]
  # without cc_cuda, lc0 builds for all major architectures
  ++ lib.optional (cudaSupport && lib.length cudaCapabilities == 1) (
    lib.mesonOption "cc_cuda" (cudaPackages.flags.dropDots (lib.head cudaCapabilities))
  )

  # SYCL
  ++ [ (lib.mesonOption "sycl" (if syclSupport then "l0" else "off")) ]
  ++ lib.optional syclSupport (lib.mesonOption "mkl_include" "${lib.getDev mkl}/include");

  enableParallelBuilding = true;

  doCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;

  # onnxruntime unloads its MIGraphX provider while the process exits,
  # but MIGraphX leaves an exit handler behind that then runs unmapped code and segfaults
  # linking MIGraphX directly keeps it loaded until the end
  # onnxruntime builds MIGraphX when config.rocmSupport is set, independently of lc0's rocmSupport
  # onnxruntime doesn't expose this, so an onnxruntime with rocmSupport overridden won't be detected
  postFixup = lib.optionalString (onnxSupport && config.rocmSupport) ''
    # fail the build if the soname changes
    test -e ${lib.getLib rocmPackages.migraphx}/lib/libmigraphx_c.so.3
    patchelf $out/bin/lc0 \
      --add-needed libmigraphx_c.so.3 \
      --add-rpath ${lib.getLib rocmPackages.migraphx}/lib
  '';

  meta = {
    mainProgram = "lc0";
    # HIP, CUDA and SYCL backends each need their own compiler
    broken =
      lib.count lib.id [
        cudaSupport
        rocmSupport
        syclSupport
      ] > 1;
  };
})
