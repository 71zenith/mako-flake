# mako-flake

Nix flake packaging [MAKO Renderer](https://github.com/eugeniosegala/MAKO), a
Vulkan frame-generation, scaling, and shader layer for Linux games.

The package installs the official x86_64 Linux release archive, including:

- `mako-ui`, `mako-cli`, `mako-launch`, `mako-shader-tool`,
  `mako-diagnostics`, `mako-remote-play`, and `mako-vrr-lease`
- 64-bit and 32-bit Vulkan layers and manifests
- the bundled MAKO FG host/runtime and model
- bundled vkBasalt and shader presets
- icons and the `.desktop` entry

## License

MAKO Renderer is GPL-3.0-or-later. The bundled MAKO FG model and host runtime
are distributed under non-commercial terms (CC BY-NC 4.0), so the package is
marked unfree. The flake enables `allowUnfree` for its own package output; if
you use this flake as a NixOS/Home Manager input and consume the package there,
make sure `nixpkgs.config.allowUnfree` is enabled in your configuration.

## Usage

### Run directly from the flake

```sh
nix run /home/zen/code/mako-flake
nix run /home/zen/code/mako-flake#mako-cli -- --help
nix run /home/zen/code/mako-flake#mako-launch -- vkcube
```

### Install into a profile

```sh
nix profile install /home/zen/code/mako-flake
```

### NixOS

```nix
{
  inputs.mako-flake.url = "path:/home/zen/code/mako-flake";

  outputs = { nixpkgs, mako-flake, ... }: {
    nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        {
          nixpkgs.config.allowUnfree = true;
          environment.systemPackages = [
            mako-flake.packages.x86_64-linux.mako-renderer
          ];
        }
      ];
    };
  };
}
```

### Home Manager

```nix
{
  inputs.mako-flake.url = "path:/home/zen/code/mako-flake";

  # inside home-manager configuration, with unfree packages allowed:
  home.packages = [
    inputs.mako-flake.packages.x86_64-linux.mako-renderer
  ];
}
```

### Overlay

```nix
{
  nixpkgs.overlays = [ inputs.mako-flake.overlays.default ];
  environment.systemPackages = [ pkgs.mako-renderer ];
}
```

### Launching a game

Use `mako-launch`, which points the Vulkan loader at the package's private
layer directory and configures the supported presentation boundary:

```sh
mako-launch vkcube
mako-launch -- %command%
ENABLE_VKBASALT=1 mako-launch vkcube
```

The launcher resolves its layer manifests relative to its own store path, so
no writable `~/.local` installation is needed. User configuration and runtime
data still live under the standard XDG locations (`~/.config/mako-render`,
`~/.local/share/mako-render`, etc.).

The 32-bit Vulkan layers in `lib32/` are intentionally left unpatched; they are
loaded by Steam's FHS runtime, which supplies the required 32-bit libraries.
All 64-bit binaries and shared libraries are patched for NixOS.

### Notes

- `mako-installer` is omitted because it installs into `$HOME/.local/bin` and
  `$HOME/.local/share` and would conflict with the immutable store package.
- If an older manual MAKO installation exists in `~/.local/bin/mako-*`, remove
  it or make sure the Nix profile's `bin` comes first in `PATH` to avoid mixing
  binaries and data from two installations.
- The package keeps MAKO's upstream `bin/`, `lib/`, `lib32/`, and `share/`
  layout because the binaries and manifests locate MAKO FG, shaders, and
  Vulkan layers relative to the installation prefix.

## Automatic updates

`scripts/update.sh` queries GitHub releases for `eugeniosegala/MAKO`, picks the
newest stable `render-vX.Y.Z` release, downloads
`MAKO-Renderer-vX.Y.Z-linux.tar.xz`, updates `version` and `hash` in
`package.nix`, and runs `nix flake check`. If the check fails, `package.nix` is
restored.

Run it manually:

```sh
./scripts/update.sh
```

`.github/workflows/update.yml` runs the script daily at 06:00 UTC and on manual
`workflow_dispatch`. When `package.nix` changes, the workflow commits it to
`main` as `mako-renderer: update to <version>` and pushes. Pushing requires the
repository's `GITHUB_TOKEN` to have write access (configured by the workflow's
`permissions: contents: write`). If branch protection blocks direct pushes,
switch the workflow to open a pull request instead.

`.github/workflows/ci.yml` runs `nix flake check` and `nix build .#mako-renderer`
on pushes and pull requests.

## Development

```sh
nix flake check
nix build .#mako-renderer
nix fmt
```
