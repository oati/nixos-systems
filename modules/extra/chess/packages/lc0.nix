{
  stdenv,
  fetchFromGitHub,
  symlinkJoin,
  meson,
  ninja,
  pkg-config,
  python3,
  abseil-cpp,
  zlib,
  eigen,
  onednn,
  ispc,
  onnxruntime,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "lc0";
  version = "0.33.0-rc0";

  src = fetchFromGitHub {
    owner = "LeelaChessZero";
    repo = "lc0";
    tag = "v${finalAttrs.version}";
    hash = "sha256-S/PfTUuEjQo1wr9t/TBa8NmAYkAA6FEEtgjz275cDGg=";
    fetchSubmodules = true;
  };

  __structuredAttrs = true;
  strictDeps = true;

  postPatch = ''
    patchShebangs .

    # see https://github.com/LeelaChessZero/lc0/issues/2414
    substituteInPlace src/neural/backends/onnx/network_onnx.cc --replace-fail \
     'CommandLine::BinaryDirectory()' \
     'std::string(std::getenv("HOME")) + "/.cache/lc0"'
  '';

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    python3
  ];

  buildInputs = [
    abseil-cpp
    zlib

    # BLAS backend
    eigen
    onednn
    ispc

    # ONNX backend
    onnxruntime
  ];

  mesonFlags = [
    # disable tests
    "-Dgtest=false"

    # disable metal backend
    "-Dmetal=disabled"

    # BLAS backend
    "-Ddnnl=true"
    (
      let
        onednn-combined = symlinkJoin {
          name = "onednn-combined";
          paths = [
            onednn
            onednn.dev
          ];
        };
      in
      "-Ddnnl_dir=${onednn-combined}"
    )

    # ONNX backend
    "-Donnx=true"
    "-Donnx_libdir=${onnxruntime}/lib"
    "-Donnx_include=${onnxruntime.dev}/include"
  ];

  enableParallelBuilding = true;

  meta.mainProgram = "lc0";
})
