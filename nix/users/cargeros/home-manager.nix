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
    ../../programs/atuin/hm.nix
    ../../programs/claude-code/hm.nix
    ../../programs/delta/hm.nix
    ../../programs/direnv/hm.nix
    ../../programs/eza/hm.nix
    ../../programs/fzf/hm.nix
    ../../programs/ghostty/hm.nix
    ../../programs/git/hm.nix
    ../../programs/gpg/hm.nix
    ../../programs/herdr/hm.nix
    ../../programs/neovim/hm.nix
    ../../programs/opencode/hm.nix
    ../../programs/ripgrep/hm.nix
    ../../programs/rotor/hm.nix
    ../../programs/ssh/hm.nix
    ../../programs/starship/hm.nix
    ../../programs/tmux/hm.nix
    ../../programs/vscode/hm.nix
    ../../programs/zoxide/hm.nix
    ../../programs/zsh/hm.nix
  ];

  #
  # Packages
  #
  home.packages = commonPkgs;

  #
  # Program config
  #
  programs.bat.enable = true;

  # Installs nixpkgs Firefox to ~/Applications/Home Manager Apps and manages
  # its config
  programs.firefox.enable = true;

  # Copy (not symlink) HM apps so Spotlight/Finder/Launchpad index them.
  targets.darwin.copyApps.enable = true;
  targets.darwin.linkApps.enable = false;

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

    # Lets `nh darwin switch` / `nh home switch` run without a flake path argument
    NH_FLAKE = "${config.home.homeDirectory}/code/home";

    # Needs to be set before antidote installs the magic-enter plugin
    MAGIC_ENTER_GIT_COMMAND = "git status -u";
  };
}
