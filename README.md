# :house: Home

Nix configs (nixos, nix-darwin, home manager) for my machines, plus
Kubernetes manifests for my home lab.

## Layout
| Path | What |
|---|---|
| `flake.nix` | Host table: each host's `role`, `home` and state versions |
| `nix/roles/` | What a machine is for: `base`, `server`, `k3s-node`, `workstation`, `wsl`, `darwin` |
| `nix/machines/<host>/` | Hardware, disks and per-host differences |
| `nix/users/<home>/` | User account and Home Manager config |
| `nix/common/`, `nix/programs/` | Features. A feature with a Home Manager half imports it itself, so enabling one is a single import |
| `nix/packages/` | Local packages, available as `pkgs.local.<name>` |
| `nix/lib/` | Builders, overlays, flake checks |
| `kube/` | Argo CD apps, one directory per cluster (see `kube/README.md`) |

## Usage
```
nix develop                    # tool shell
nix flake check                # fmt, lint, eval every config
just config-identity [base]    # which configs a change alters
just deploy <host|@tag> [goal] # Colmena deploy
just                           # all recipes
```

## WSL image
```
sudo nix run .#nixosConfigurations.wsl.config.system.build.tarballBuilder
wsl --import NixOS <dir> nixos-wsl.tar.gz
```

## Inspired by
Mitchell Hashimoto's [nixos-config](https://github.com/mitchellh/nixos-config).
