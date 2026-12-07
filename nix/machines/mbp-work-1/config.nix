{ ... }:

{
  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = true;
      cleanup = "none";
      upgrade = true;
    };
    brews = [
      "awscli"
      "jfrog-cli"
      "python@3.12"
      "python@3.13"
      "terraform-docs"
    ];
    caskArgs = {
      appdir = "~/Applications";
      require_sha = true;
    };
    casks = [
      "amethyst"
      "firefox"
      "ghostty"
      "google-chrome"
      # herdr-core on macOS is installed by the app as a signed bundle
      # (stable privacy grants), so it isn't nix-packaged here.
      "herdr-app"
      "intellij-idea"
      "podman-desktop"
      "session-manager-plugin"
      "slack"
      "vagrant"
      "virtualbox"
      {
        name = "zulu@21";
        args = {
          require_sha = false;
        };
      }
      "zoom"
    ];
  };
}
