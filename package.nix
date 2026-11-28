{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  cmake,
  ninja,
  pkg-config,
  gitMinimal,
  alsa-lib,
  curl,
  fontconfig,
  freetype,
  gtk3,
  libGL,
  libjack2,
  pipewire,
  libx11,
  libxcursor,
  libxext,
  libxi,
  libxinerama,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libsysprof-capture,
  makeDesktopItem,
  copyDesktopItems,
}:
let
  juce = fetchFromGitHub {
    owner = "juce-framework";
    repo = "JUCE";
    tag = "9.0.3";
    hash = "sha256-eB5HvUiKXRAp53EApiX0jGNhXVtt83zD9TaNOhdQIjc=";
  };
  staticFreeTypeSrc = fetchFromGitHub {
    owner = "freetype";
    repo = "freetype";
    tag = "VER-2-13-3";
    hash = "sha256-4l90lDtpgm5xlh2m7ifrqNy373DTRTULRkAzicrM93c=";
  };
  clapExtensions = fetchFromGitHub {
    owner = "free-audio";
    repo = "clap-juce-extensions";
    rev = "c1a5ad025f95d01e03267857fa8276ebeed16500";
    fetchSubmodules = true;
    hash = "sha256-P8rLNI9fXGU8yxXXdOkRD/+T3AMd3zdRM8mHp62dEmA=";
  };
  cpm = fetchurl {
    url = "https://github.com/cpm-cmake/CPM.cmake/releases/download/v0.40.2/CPM.cmake";
    hash = "sha256-yM3DLAOBZTjOInge1ylk3IZLKjSjENO3EEgSpcotg10=";
  };

  x11Libs = [
    libx11
    libxcursor
    libxext
    libxi
    libxinerama
    libxrandr
    libxrender
    libxscrnsaver
  ];
  # JUCE opens these by soname, including when loaded inside a DAW.
  runtimeLibs = x11Libs ++ [
    curl
    pipewire.jack
  ];
in
stdenv.mkDerivation {
  pname = "tone3000";
  version = lib.trim (builtins.readFile ./VERSION);
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./CMakeLists.txt
      ./VERSION
      ./.env.example
      ./cmake
      ./plugin/CMakeLists.txt
      ./plugin/icon/icon.png
      ./plugin/include
      ./plugin/src
      (lib.fileset.difference ./plugin/ui (
        lib.fileset.unions [
          ./plugin/ui/testbed
          ./plugin/ui/README.md
        ]
      ))
      ./plugin/AudioDSPTools/dsp
      ./plugin/NeuralAmpModelerCore/NAM
      ./plugin/NeuralAmpModelerCore/Dependencies/eigen/Eigen
      ./plugin/NeuralAmpModelerCore/Dependencies/nlohmann
      ./resources/factory-presets
    ];
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    gitMinimal
    copyDesktopItems
  ];
  buildInputs = [
    alsa-lib
    curl
    fontconfig
    freetype
    gtk3
    libGL
    libjack2
    libsysprof-capture
  ]
  ++ x11Libs;

  postPatch = ''
    mkdir -p libs/cpm
    ln -s ${cpm} libs/cpm/CPM_0.40.2.cmake
    # The project patches JUCE during configuration.
    cp -R ${juce} libs/juce
    chmod -R u+w libs/juce
    ln -s ${staticFreeTypeSrc} libs/freetype
    ln -s ${clapExtensions} libs/clap-juce-extensions
    cp .env.example .env
    substituteInPlace plugin/src/PresetManager.cpp \
      --replace-fail /usr/share/TONE3000/Presets/Factory "$out/share/tone3000/factory-presets"
  '';

  cmakeFlags = [
    "-DBUILD_AAX=OFF"
    "-DT3K_BUILD_DEV_TARGETS=OFF"
    "-DFETCHCONTENT_FULLY_DISCONNECTED=ON"
    "-DCMAKE_TOOLCHAIN_FILE=../cmake/linux-toolchain.cmake"
  ];
  # JUCE also invokes Ninja recursively while configuring juceaide.
  preConfigure = ''
    export CMAKE_BUILD_PARALLEL_LEVEL="$NIX_BUILD_CORES"
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "tone3000";
      desktopName = "TONE3000";
      exec = "tone3000";
      icon = "tone3000";
      categories = [
        "AudioVideo"
        "Audio"
        "Music"
      ];
    })
  ];

  installPhase = ''
    runHook preInstall
    artefacts=plugin/TONE3000_artefacts/Release
    install -Dm755 "$artefacts/Standalone/TONE3000" "$out/bin/tone3000"
    install -Dm755 "$artefacts/CLAP/TONE3000.clap" "$out/lib/clap/TONE3000.clap"
    install -d "$out/lib/vst3" "$out/lib/lv2" "$out/share/tone3000"
    cp -R "$artefacts/VST3/TONE3000.vst3" "$out/lib/vst3/"
    cp -R "$artefacts/LV2/TONE3000.lv2" "$out/lib/lv2/"
    cp -R ../resources/factory-presets "$out/share/tone3000/"
    install -Dm644 ../plugin/icon/icon.png "$out/share/icons/hicolor/1024x1024/apps/tone3000.png"
    runHook postInstall
  '';

  postFixup = ''
    for binary in "$out/bin/tone3000" "$out"/lib/{clap/*.clap,lv2/*/*.so,vst3/*/Contents/*-linux/*.so}; do
      patchelf --add-rpath ${lib.makeLibraryPath runtimeLibs} "$binary"
    done
  '';

  meta = {
    description = "NAM and impulse-response loader integrated with TONE3000";
    homepage = "https://github.com/tone-3000/tone3000-plugin";
    license = lib.licenses.mit;
    mainProgram = "tone3000";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
