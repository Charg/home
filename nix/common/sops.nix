{ ... }:

# sops-nix decrypts with a per-host post-quantum age identity rather than one
# derived from the SSH host key. Bootstrap a host once with:
#   sudo install -d -m 700 /var/lib/sops-nix
#   sudo age-keygen -pq -o /var/lib/sops-nix/key.txt
# then add `age-keygen -y` of it as the host's recipient in .sops.yaml.
{
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";
  sops.age.sshKeyPaths = [ ];
  sops.gnupg.sshKeyPaths = [ ];
}
