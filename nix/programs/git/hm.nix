{ lib, pkgs, ... }:

let
  ghHelper = [
    ""
    "!${lib.getExe pkgs.gh} auth git-credential"
  ];
in
{
  programs.git = {
    enable = true;
    lfs.enable = true;

    settings = {
      alias = {
        a = "add -p";
        ch = "diff --cached";
        fixup = "commit --amend -C HEAD";
        fpush = "push --force-with-lease";
        lg = "log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
        pr = "!f(){ gh pr view --web; }; f";
        pushb = "!f(){ BRANCH=$(git symbolic-ref --short HEAD); git push --set-upstream origin $BRANCH;}; f";
        root = "rev-parse --show-toplevel";
      };
      user = {
        email = "chris@syn.sh";
        name = "chris";
      };

      color.ui = "auto";
      init.defaultBranch = "main";
      push.autoSetupRemote = true;

      # gh as the HTTPS credential helper (what programs.gh.gitCredentialHelper
      # does, without home-manager owning ~/.config/gh/config.yml).
      credential."https://github.com".helper = ghHelper;
      credential."https://gist.github.com".helper = ghHelper;
    };

    ignores = [
      "**/modules/*/.terraform.lock.hcl"
      ".DS_Store"
      ".venv"
      "venv"
      "mp-cli.log"
    ];

    includes = [
      {
        condition = "gitdir:/Users/";
        path = "~/.gitconfig.work";
      }
    ];
  };
}
