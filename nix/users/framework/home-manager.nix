{
  config,
  lib,
  pkgs,
  inputs,
  host,
  ...
}:

let
  commonPkgs = import ../../common/hm-common-pkgs.nix { inherit pkgs inputs; };
in

{

  imports = [
    ../../common/hm-common.nix
    ../../common/scripts/hm.nix
    ../../programs/agent-orchestrator/hm.nix
    ../../programs/atuin/hm.nix
    ../../programs/claude-code/hm.nix
    ../../programs/delta/hm.nix
    ../../programs/direnv/hm.nix
    ../../programs/eza/hm.nix
    ../../programs/firefox/hm.nix
    ../../programs/fzf/hm.nix
    ../../programs/ghostty/hm.nix
    ../../programs/git/hm.nix
    ../../programs/gpg/hm.nix
    ../../programs/herdr/hm.nix
    ../../programs/neovim/hm.nix
    ../../programs/opencode/hm.nix
    ../../programs/orca/hm.nix
    ../../programs/ripgrep/hm.nix
    ../../programs/rotor/hm.nix
    ../../programs/ssh/hm.nix
    ../../programs/starship/hm.nix
    ../../programs/tmux/hm.nix
    ../../programs/vicinae/hm.nix
    ../../programs/vscode/hm.nix
    ../../programs/zoxide/hm.nix
    ../../programs/zsh/hm.nix
  ];

  #
  # Packages
  #
  home.packages =
    commonPkgs

    # Linux Packages
    ++ (lib.optionals host.isLinux [
      # Browsers
      pkgs.chromium

      # Desktop Apps
      pkgs.aseprite # pixel art editor
      pkgs.caffeine-ng
      pkgs.calibre
      pkgs.darktable # image editing
      pkgs.feh # image viewer
      pkgs.kooha # screen recorder
      pkgs.libreoffice-fresh # office suite (Calc, Writer, Impress)
      pkgs.satty
      pkgs.synology-drive-client
      pkgs.vlc
      pkgs.zathura # PDF Reader

      # Electron Apps
      pkgs.discord
      pkgs.signal-desktop
      pkgs.slack
      pkgs.spotify
      pkgs.zoom-us
      pkgs.antigravity
      pkgs.antigravity-cli

      # Kube
      pkgs.kubectl
      pkgs.kubernetes-helm
      pkgs.argocd
      pkgs.local.fleetctl

      # Network Tools
      # pkgs.cloudflare-warp # FIX: Flooding journal logs with weird GUI error

      # Misc
      pkgs.dockle # Container Image Linter for Security, Helping build the Best-Practice Docker Image, Easy to start
      pkgs.wl-clipboard
      pkgs.popsicle
      pkgs.nixos-anywhere
      pkgs.sysstat
      pkgs.libnotify # Provide notify-send which can be used to CLI tools to create notifications
    ])

    # WSL Packages
    ++ (lib.optionals host.isWSL [
      pkgs.xclip
    ]);

  #
  # Program config
  #
  programs.bat.enable = true;

  #
  # Services
  #
  services.flameshot = {
    enable = true;
    package = pkgs.flameshot.override { enableWlrSupport = true; };
  };

  #
  # Home config
  #

  home.sessionVariables = {
    EDITOR = "vim";
    VISUAL = "vim";
    LANG = "en_US.UTF-8";
    LC_ALL = "en_US.UTF-8";
    LC_CTYPE = "en_US.UTF-8";
    PAGER = "less -FirSwX";

    # Lets `nh os switch` / `nh home switch` run without a flake path argument
    NH_FLAKE = "${config.home.homeDirectory}/code/home";

    # Needs to be set before antidote installs the magic-enter plugin
    MAGIC_ENTER_GIT_COMMAND = "git status -u";

    # nix pins the agy version, so its self-updater can only fail or drift
    AGY_CLI_DISABLE_AUTO_UPDATE = "true";
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = [ "firefox.desktop" ];
      "text/xml" = [ "firefox.desktop" ];
      "application/xhtml+xml" = [ "firefox.desktop" ];
      "application/vnd.mozilla.xul+xml" = [ "firefox.desktop" ];
      "x-scheme-handler/http" = [ "firefox.desktop" ];
      "x-scheme-handler/https" = [ "firefox.desktop" ];
      "x-scheme-handler/ftp" = [ "firefox.desktop" ];
    };
  };
}
