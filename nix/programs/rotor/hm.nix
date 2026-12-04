{ pkgs, ... }:
{
  # Needs herdr (programs/herdr), git and gh at run time. `rotor init`
  # installs its Claude skills per project.
  home.packages = [ pkgs.rotor ];
}
