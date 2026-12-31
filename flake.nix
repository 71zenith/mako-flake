{
  description = "MAKO Renderer packaged for NixOS/Linux, tracking upstream releases";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    {
      self,
      nixpkgs,
      ...
    }:
    let
      system = "x86_64-linux";
      # The release archive contains the non-commercial MAKO FG model/runtime.
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      mako-renderer = pkgs.callPackage ./package.nix { };

      checkPkgs = import nixpkgs { inherit system; };
    in
    {
      packages.${system} = {
        mako-renderer = mako-renderer;
        default = self.packages.${system}.mako-renderer;
      };

      apps.${system} = {
        mako-ui = {
          type = "app";
          program = "${self.packages.${system}.mako-renderer}/bin/mako-ui";
          meta.description = "MAKO Renderer configuration UI";
        };
        mako-cli = {
          type = "app";
          program = "${self.packages.${system}.mako-renderer}/bin/mako-cli";
          meta.description = "Validate, benchmark and debug MAKO Renderer";
        };
        mako-launch = {
          type = "app";
          program = "${self.packages.${system}.mako-renderer}/bin/mako-launch";
          meta.description = "Launch a game with the MAKO Renderer Vulkan layer enabled";
        };
        default = self.apps.${system}.mako-ui;
      };

      checks.${system} = {
        package = self.packages.${system}.mako-renderer;

        smoke =
          checkPkgs.runCommand "mako-renderer-smoke"
            {
              nativeBuildInputs = [
                checkPkgs.file
                checkPkgs.jq
              ];
            }
            ''
              test -x ${mako-renderer}/bin/mako-ui
              test -x ${mako-renderer}/bin/mako-cli
              test -x ${mako-renderer}/bin/mako-launch
              test -x ${mako-renderer}/bin/mako-shader-tool
              test -x ${mako-renderer}/lib/mako-fg/mako-fg-host
              ${mako-renderer}/bin/mako-cli --help >/dev/null 2>&1
              ${mako-renderer}/bin/mako-launch --help >/dev/null 2>&1
              ${mako-renderer}/bin/mako-diagnostics --help >/dev/null 2>&1
              ${mako-renderer}/bin/mako-remote-play --help >/dev/null 2>&1

              # Every layer manifest must resolve its relative library path inside
              # the package, for both the private MAKO directories and the public
              # implicit-layer directory.
              for manifest in \
                ${mako-renderer}/share/mako-render/vulkan/*/*.json \
                ${mako-renderer}/share/vulkan/implicit_layer.d/*.json; do
                library=$(jq -er .layer.library_path "$manifest")
                test -e "$(dirname "$manifest")/$library"
              done

              file --brief --dereference ${mako-renderer}/lib/libmako-render.so | grep -q "ELF 64-bit"
              file --brief --dereference ${mako-renderer}/lib32/libmako-render.so | grep -q "ELF 32-bit"
              test -f ${mako-renderer}/lib/mako-fg/model/weights.bin
              test -f ${mako-renderer}/share/mako-render/vkbasalt-shaders/ReShade.fxh

              touch "$out"
            '';
      };

      overlays.default = final: _prev: {
        mako-renderer = final.callPackage ./package.nix { };
      };

      formatter.${system} = checkPkgs.nixfmt;
    };
}
