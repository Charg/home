{
  pkgs,
  inputs,
}:

[
  # CLI Tools
  pkgs.acli # Atlassian Command Line Interface
  pkgs.age
  pkgs.bitwarden-cli # Bitwarden CLI (bw)
  pkgs.bottom
  pkgs.codex # OpenAI Codex
  pkgs.crane # Tools for interacting with remote images and registries including crane and gcrane
  pkgs.dig
  pkgs.dive # Tool for exploring each layer in a docker image
  pkgs.file
  pkgs.gh # Github CLI tools
  pkgs.git-crypt
  pkgs.glow # Render markdown on the CLI, with pizzazz! - https://github.com/charmbracelet/glow
  pkgs.grype # Vulnerability scanner for container images and filesystems
  pkgs.gws # Google Workspace CLI
  pkgs.htop
  pkgs.jq
  pkgs.just # Handy way to save and run project-specific commands
  pkgs.kube-prompt
  pkgs.lsof
  pkgs.mermaid-cli # Renders mermaid diagrams to PNG/SVG (mmdc)
  # Low priority: since 26.11 minikube ships its own bin/kubectl (a link to
  # itself), which clashes with the real kubectl where both are installed.
  (pkgs.lib.lowPrio pkgs.minikube)
  pkgs.nh # Yet another Nix CLI helper - https://github.com/nix-community/nh
  pkgs.nixd # Nix LSP
  pkgs.nixfmt
  pkgs.nnn
  pkgs.nodejs
  pkgs.openssl
  pkgs.python313
  pkgs.rbw # Unofficial Bitwarden CLI, written in Rust
  pkgs.sops
  pkgs.sqlite-interactive # compiled with quality of additions like readline support
  pkgs.ssh-to-age
  pkgs.trivy # Simple and comprehensive vulnerability scanner for containers, suitable for CI
  pkgs.unzip
  pkgs.uv
  pkgs.whois
  pkgs.yubikey-manager

  # Network Tools
  pkgs.ipcalc
  pkgs.nmap
  pkgs.wireguard-tools
  pkgs.wireshark

  # Desktop Apps
  pkgs.bitwarden-desktop
  pkgs.dbeaver-bin

  # Unstable Packages: each moves to stable once stable has it at the same or a newer version.
  inputs.colmena.packages.${pkgs.stdenv.hostPlatform.system}.colmena # NixOS multi-machine deployment tool
  pkgs.unstable.datadog-pup # CLI for Datadog's observability platform
  pkgs.unstable.mise # A tool to manage multiple versions of a CLI tool, written in Rust
  pkgs.unstable.prek # Better `pre-commit`, re-engineered in Rust - https://github.com/j178/prek
  pkgs.unstable.wtp # Git worktree CLI with automated setup, branch tracking, and navigation.
]
# GNU userland on macOS (shadows BSD defaults)
++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
  pkgs.coreutils
  pkgs.diffutils
  pkgs.findutils
  pkgs.gawk
  pkgs.gnugrep
  pkgs.gnumake
  pkgs.gnused
  pkgs.gnutar
]
# Linux-only personal apps
++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
  # DJ software. Qt's GTK3 platform theme (picked under GNOME) aborts unless
  # gtk3's GSettings schemas (org.gtk.Settings.FileChooser) are on XDG_DATA_DIRS.
  (pkgs.symlinkJoin {
    name = "mixxx-wrapped";
    paths = [ pkgs.mixxx ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/mixxx \
        --prefix XDG_DATA_DIRS : ${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}
    '';
  })
  pkgs.anki
  pkgs.nicotine-plus
  pkgs.gimp
]
