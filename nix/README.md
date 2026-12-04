# `nix/`

Every machine's config, built from one host table in `flake.nix`.

## How a host is built

```mermaid
flowchart TD
    table["flake.nix<br/>host table"] --> hostnix["lib/host.nix<br/><code>host</code> arg"]
    table --> mksystem["lib/mksystem.nix"]
    table --> mkhome["lib/mkhome.nix"]
    hostnix --> mksystem
    hostnix --> mkhome

    mksystem --> machine["machines/&lt;host&gt;/config.nix"]
    mksystem --> role["roles/&lt;role&gt;.nix"]
    mksystem --> account["users/&lt;home&gt;/nixos.nix"]
    mksystem --> hm["users/&lt;home&gt;/home-manager.nix"]
    mkhome --> hm

    role --> common["common/*.nix"]
    machine --> common
    hm --> programs["programs/*/hm.nix"]

    mksystem --> nixos[nixosConfigurations]
    mksystem --> darwin[darwinConfigurations]
    nixos --> colmena[colmenaHive]
    mkhome --> homecfg[homeConfigurations]
```

Each entry in `hosts` (in `flake.nix`) says:

| Field | Meaning |
|---|---|
| `system` | Platform; `*-darwin` builds with nix-darwin, `*-linux` with NixOS |
| `user` | Primary account name |
| `role` | `nix/roles/<role>.nix` |
| `home` | `nix/users/<home>/`; brings in Home Manager for `user` |
| `homeManager` | Home Manager without a `home`, for a user the machine config declares |
| `standaloneHome` | Also export `homeConfigurations."<user>@<host>"` |
| `colmena` | Add to the Colmena hive; its attrs merge into `deployment` |
| `wsl` | Add the NixOS-WSL module |
| `stateVersion` | `{ system; home; }`; never bump casually |

One `home` can serve several hosts and account names, e.g. `framework` is
used by `framework`, `tortuga` and `wsl`.

## The `host` argument

`lib/host.nix` turns a table entry into the `host` special arg every module
gets (NixOS, darwin, embedded and standalone Home Manager alike):

- `name`, `system`, `user`
- `isDarwin`, `isWSL`, `isLinux` (native Linux only; false on WSL)
- `secretsFile "<name>"` → `machines/<host>/secrets/<name>.enc.yaml`, or an
  eval error if it is missing

Modules branch on `host` rather than on hostnames.

## Layers

```mermaid
flowchart LR
    subgraph roles
        base
        server --> base
        k3s["k3s-node"] --> server
        workstation --> base
        wsl --> base
        darwin
    end
    common["common/ features"]
    k3s -.-> common
    workstation -.-> common
    wsl -.-> common
    server -.-> common
    base -.-> common
```

- **`roles/`**: what a machine is for. A host has exactly one role; roles
  compose by importing each other. Import order inside a role is deliberate
  (it sets list-merge order), so append rather than re-sort.
- **`machines/<host>/`**: hardware, disks, firewall and anything only this
  host does. Keep it thin; if two hosts need it, it belongs in a role or
  feature.
- **`common/`**: system-level features, one concern per file.
- **`programs/<name>/hm.nix`**: Home Manager features, one program per
  directory with its config files beside it.
- **`users/<home>/`**: an account (`nixos.nix`, optional) and the list of
  `programs/` it wants (`home-manager.nix`).

### Features with a Home Manager half

A system feature that also needs user config imports it itself, so enabling
it is still one import:

```nix
# common/<feature>.nix
{ host, ... }:
{
  # system side ...
  home-manager.users.${host.user}.imports = [ (hm: { /* user side */ }) ];
}
```

`common/rbw.nix` is the example: sops renders the config system-side and the
HM half links it into `~/.config`.

## Packages and overlays

`lib/overlays.nix` applies to every host and to the flake's own package sets:

- `pkgs.unstable`: nixpkgs-unstable, for one-off newer packages
- `pkgs.local.<name>`: everything in `packages/` (`<name>.nix` or
  `<name>/package.nix`), also exported as the flake's `packages`
- Targeted pins (currently `claude-code`); each says how to refresh and when
  to drop it

Prefer `pkgs.unstable.<name>` at the use site; a global overlay is only for
packages other modules reach for implicitly.

## Secrets

sops-nix, one file per host and purpose under `machines/<host>/secrets/`.
Recipients are set in the root `.sops.yaml`: the host's age key (derived from
its SSH host key) plus the personal key. Modules reference files via
`host.secretsFile`, never by path.

## Deploying

```mermaid
flowchart LR
    repo[(main)] -->|"nixos-rebuild / nh os"| ws["workstations"]
    repo -->|"home-manager / nh home"| hmonly["standalone homes"]
    repo -->|"darwin-rebuild"| mac["darwin"]
    repo -->|"just deploy"| servers["Colmena hosts"]
```

- Colmena reuses each host's exact `nixosConfigurations` modules and special
  args, builds on the target, and tags every node with its name plus
  `colmena.tags`.
- Some servers also update themselves from `main`; see their
  `machines/<host>/README.md`.

## Checks

`nix flake check` (also CI on any `nix/` change) runs:

- `formatting`: `nixfmt --check`
- `lint`: `statix` and `deadnix`
- Eval of every NixOS, darwin, Home Manager and Colmena config (x86_64-linux
  only; forces derivations without building)

Before merging a refactor, `just config-identity` shows which configs
actually changed; a pure refactor should change none.

## Adding things

**A host**: add a `hosts` entry, create `machines/<host>/config.nix` (plus
`hardware-configuration.nix`), add a `.sops.yaml` rule if it has secrets, and
a short `README.md` for anything non-obvious about running it.

**A system feature**: `common/<feature>.nix`, imported from a role (all hosts
of that kind) or a machine (one host).

**A user program**: `programs/<name>/hm.nix`, imported from each
`users/<home>/home-manager.nix` that wants it.

**A package**: `packages/<name>.nix`, then use `pkgs.local.<name>`.
