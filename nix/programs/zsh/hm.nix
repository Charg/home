{
  config,
  pkgs,
  lib,
  host,
  ...
}:

{
  programs.zsh = {
    enable = true;

    autocd = true;
    autosuggestion.enable = true;
    enableCompletion = false;
    syntaxHighlighting.enable = true;

    dirHashes = {
      code = "$HOME/code";
      docs = "$HOME/Documents";
      down = "$HOME/Downloads";
      home = "$HOME/code/home";
    };

    history = {
      append = true;
      extended = true;
      ignoreSpace = true;
      size = 99999;
    };

    initContent = lib.mkBefore ''
      # https://scottspence.com/posts/speeding-up-my-zsh-shell
      DISABLE_AUTO_UPDATE="true"
      DISABLE_MAGIC_FUNCTIONS="true"
      DISABLE_COMPFIX="true"

      #
      # compinit caching
      # speeds up terminal loads on nix. only rebuild the compinit cache daily
      #

      local ZCDUMP="$HOME/.zcompdump"

      # Load compinit
      autoload -Uz compinit

      # Enable extendedglob to allow the (#q...) filter
      setopt EXTENDED_GLOB

      if [[ -n $ZCDUMP(#qN.m-1) ]]; then
        # Load
        compinit -C -d "$ZCDUMP"
      else
        # Rebuild
        compinit -d "$ZCDUMP"
      fi

      unsetopt EXTENDED_GLOB

      # Compile zcompdump in background if it's not compiled or older than the dump
      if [[ ! "$ZCDUMP.zwc" -nt "$ZCDUMP" ]]; then
        zcompile "$ZCDUMP" &!
      fi

      # Enable vim mode. This works better than the home manager setting.
      bindkey -v

      #
      # MacOs
      #
      if [[ $(uname) == 'Darwin' ]]; then
        export HOMEBREW_PREFIX="/opt/homebrew";
        export HOMEBREW_CELLAR="/opt/homebrew/Cellar";
        export HOMEBREW_REPOSITORY="/opt/homebrew/Library";
        export PATH="/opt/homebrew/bin:/opt/homebrew/sbin''${PATH+:$PATH}";
        export MANPATH="/opt/homebrew/share/man''${MANPATH+:$MANPATH}";
        export INFOPATH="/opt/homebrew/share/info''${INFOPATH+:$INFOPATH}";

        # Keychain stays locked over ssh; unlock so keychain-backed CLIs (pup, gh) work
        if [[ -n $SSH_CONNECTION && -t 0 ]] && ! security show-keychain-info &>/dev/null; then
          security unlock-keychain
        fi
      fi

      #
      # PATH
      #
      export PATH="$HOME/.local/bin:$PATH"

      # TODO: Use SOPS to import these
      if [[ -f $HOME/.zsh_functions_work ]]; then
        source $HOME/.zsh_functions_work
      fi

      source $HOME/.zsh_functions

      #
      # Plugins
      #

      # Source Plugins
      source $HOME/.local/share/zplugins/magic-enter/magic-enter.plugin.zsh
      source $HOME/.local/share/zplugins/fzf-tab/fzf-tab.plugin.zsh

      # Plugin Configuration
      zstyle ':zshzoo:magic-enter' command 'ls -alh'
      zstyle ':zshzoo:magic-enter' git-command 'git status'

      #
      # Mise
      #
      eval "$(mise activate zsh)"
    '';

    shellAliases = {
      #
      # MISC
      #
      _ = "sudo";
      a = "ansible";
      l = "ls";
      llr = "eza -lasnew";
      py = "python3";
      reboot = "sudo reboot";
      rga = "rg -uu --no-ignore-files";
      shut = "sudo shutdown -h now";
      weather = "curl https://wttr.in/sf";
      comp-refresh = "rm -f ~/.zcompdump*; compinit && zcompile ~/.zcompdump; echo 'Completion cache rebuilt!'";

      #
      # AWS
      #
      asl = "aws sso login";

      #
      # Git
      #
      ga = "git add";
      gap = "git add --patch";
      gbls = "git branch -l --sort=-committerdate --format='%(authordate:short) %(color:yellow)%(refname:short) %(color:blue)%(subject)%(color:reset)  (%(color:green)%(committerdate:relative)%(color:reset))'";
      gca = "git commit --ammend";
      gcb = "git checkout -b";
      gch = "git ch";
      gcm = "git commit --message";
      gcmm = "git commit";
      gco = "git checkout";
      gfm = "git pull";
      git_show_tag_by_date = "git log --tags --simplify-by-decoration --pretty='format:%ai %d'";
      gp = "git push";
      gpb = "git pushb";
      gs = "git stash";
      gtr = "cd $(git rev-parse --show-cdup)";

      #
      # Kubernetes
      #
      k = "kubectl";
      kc = "k get configmap -o go-template='{{ range \$key, \$value := .data }}{{ printf \"%s:\\n%s\\n\\n\" \$key \$value }}{{ end }}'";
      kga = "kubectl get all";
      kgcj = "kubectl get cronjob";
      kgj = "kubectl get job";
      kgn = "kubectl get nodes";
      kgp = "kubectl get pods";
      kgpvc = "kubectl get pvc";
      kgrs = "kubectl get replicaset";
      kgs = "kubectl get svc";
      kgss = "kubectl get statefulset";
      ks = "k get secrets -o go-template='{{ range \$key, \$value := .data }}{{ printf \"%s:\\n%s\\n\\n\" \$key (\$value | base64decode) }}{{ end }}'";

      #
      # Nix
      #
      # nh reads the flake path from $NH_FLAKE. The local hostname does not
      # match the flake attribute, so -H/-c must always be passed explicitly.
      # $NIXOS_EXTRA_ARGS, if a host sets it, is split into further arguments.
      #
      nixg = "nh clean all --keep 5 --keep-since 7d";
      nixrs =
        if host.isDarwin then
          "NIX_SSL_CERT_FILE=/etc/nix/macos-keychain.crt SSL_CERT_FILE=/etc/nix/macos-keychain.crt nh darwin switch -H ${host.name} && rm -f ~/.zcompdump*; compinit && zcompile ~/.zcompdump;"
        else
          "nh os switch -H ${host.name} --cores 6 --max-jobs 6 \${=NIXOS_EXTRA_ARGS}";
      nixrt = "nh os test -H ${host.name} \${=NIXOS_EXTRA_ARGS}";
      nixhm = "nh home switch -c ${host.user}@${host.name}";
      nixfc = "nix flake check ~/code/home";

      # Build only, then print the package diff against the running system
      nixrb =
        if host.isDarwin then
          "nh darwin build -H ${host.name} --diff always"
        else
          "nh os build -H ${host.name} --diff always \${=NIXOS_EXTRA_ARGS}";

      # Update every flake input and show what it actually changes
      nixup =
        if host.isDarwin then
          "nh darwin build -H ${host.name} --update --diff always"
        else
          "nh os build -H ${host.name} --update --diff always \${=NIXOS_EXTRA_ARGS}";
    };

    shellGlobalAliases = {
      # flags
      H = " --help";
      V = " --version";

      # misc
      B = "| base64 -d";
      C = "| ${
        if host.isDarwin then
          "pbcopy"
        else if host.isWSL then
          "xclip -selection clipboard"
        else
          "wl-copy"
      }";
      M = "| more";
      L = "| less";
      S = "| sort";
      U = "| uniq ";
      X = "| openssl x509 -noout -text";

      # kubernetes
      NA = " --all-namespaces";
      NS = " --namespace=kube-system";
      OJ = " --output=json";
      OY = " --output=yaml";
    };
  };

  home.file = {
    ".zsh_functions".source = ../../programs/zsh/functions;
    # Not in nixpkgs. To bump: set `rev`, build, and take `hash` from the
    # mismatch error (or `nix run nixpkgs#nix-prefetch-github -- zshzoo
    # magic-enter --rev <rev>`).
    ".local/share/zplugins/magic-enter".source = pkgs.fetchFromGitHub {
      owner = "zshzoo";
      repo = "magic-enter";
      rev = "b5a7d0a55abab268ebd94969e2df6ea867fa2cd5";
      hash = "sha256-3g9upBzGipbL5E2cjUG10rrahQdcmdvUx/ufmmdyzso=";
    };
    ".local/share/zplugins/fzf-tab".source = "${pkgs.zsh-fzf-tab}/share/fzf-tab";
  };
}
