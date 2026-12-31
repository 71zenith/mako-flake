{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  qt6,
  libglvnd,
  vulkan-loader,
  python3,
  coreutils,
  gawk,
  gnugrep,
  gnused,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "mako-renderer";
  version = "5.9.0";

  src = fetchurl {
    url = "https://github.com/eugeniosegala/MAKO/releases/download/render-v${finalAttrs.version}/MAKO-Renderer-v${finalAttrs.version}-linux.tar.xz";
    hash = "sha256-Ne0HYrM4HsQ4715uE2byfmcGAo63xQ4w5lN8F3pHDcM=";
  };

  unpackPhase = ''
    runHook preUnpack
    tar -xJf "$src"
    runHook postUnpack
  '';
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    python3
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtwayland
    qt6.qtsvg
    qt6.qtshadertools
    libglvnd
    vulkan-loader
  ];

  # The archive contains prebuilt x86_64 binaries and 32-bit Vulkan layers for
  # Steam/Proton. Patch only the 64-bit payload; the lib32 layers are loaded by
  # Steam's FHS runtime, which already provides their 32-bit libraries.
  dontAutoPatchelf = true;
  dontWrapQtApps = true;
  dontConfigure = true;
  dontBuild = true;

  qtModules = with qt6; [
    qtbase
    qtdeclarative
    qtwayland
    qtsvg
    qtshadertools
  ];

  runtimePath = lib.makeBinPath [
    python3
    coreutils
    gawk
    gnugrep
    gnused
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -a bin lib lib32 share "$out/"
    install -Dm644 MAKO-Renderer-version.txt "$out/share/mako-render/version.txt"
    install -Dm644 README.txt "$out/share/doc/mako-render/README.txt"

    # These install into $HOME/.local and would conflict with the store.
    rm -f "$out/bin/mako-installer"
    rm -f "$out/share/applications/io.github.eugeniosegala.mako.uninstaller.desktop"

    runHook postInstall
  '';

  postFixup = ''
    # The distribution's scripts use /usr/bin/python3 and /usr/bin/env, and
    # mako-launch calls python3 and awk at runtime. Rewrite the shebangs and
    # give the scripts a PATH that provides those tools on NixOS.
    patchShebangs "$out/bin" "$out/share/mako-render"

    # Patch all 64-bit ELF payloads, including the Remote Play helper library
    # under share/. The 32-bit layers stay untouched for Steam's FHS runtime.
    autoPatchelf "$out/bin" "$out/lib" "$out/share"

    for script in mako-launch mako-diagnostics; do
      wrapProgram "$out/bin/$script" \
        --prefix PATH : "${finalAttrs.runtimePath}"
    done

    # mako-ui needs Qt Quick/QML modules and their plugins at runtime. The
    # binary uses its own argv[0]/install-prefix layout to find mako-cli,
    # mako-fg-host and the bundled shaders, so keep it in $out/bin.
    wrapProgram "$out/bin/mako-ui" \
      --prefix PATH : "${finalAttrs.runtimePath}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath finalAttrs.qtModules}" \
      --prefix QT_PLUGIN_PATH : "${lib.makeSearchPath "lib/qt-6/plugins" finalAttrs.qtModules}" \
      --prefix QML2_IMPORT_PATH : "${lib.makeSearchPath "lib/qt-6/qml" finalAttrs.qtModules}" \
      --prefix QML_IMPORT_PATH : "${lib.makeSearchPath "lib/qt-6/qml" finalAttrs.qtModules}"
  '';

  passthru.qtModules = finalAttrs.qtModules;

  meta = {
    description = "MAKO Renderer frame generation, scaling, and shaders for Vulkan games";
    longDescription = ''
      MAKO Renderer is a Vulkan layer for frame generation, spatial scaling and
      optional shader effects, with a Qt configuration UI and CLI. The release
      archive includes 64-bit and 32-bit x86 layers, the MAKO FG runtime and
      model, bundled vkBasalt, and shader presets.

      The MAKO Renderer is GPL-3.0-or-later, but the bundled MAKO FG model and
      host runtime are distributed under non-commercial terms (CC BY-NC 4.0).
    '';
    homepage = "https://github.com/eugeniosegala/MAKO";
    license = with lib.licenses; [
      gpl3Plus
      cc-by-nc-40
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "mako-ui";
  };
})
