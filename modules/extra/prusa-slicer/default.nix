{ user, pkgs, ... }:
let
  prusa-slicer = pkgs.prusa-slicer;
in
{
  home-manager.users.${user} = {
    home.packages = [ prusa-slicer ];
  };

  intransience.datastores.home.users.${user}.dirs = [
    ".config/PrusaSlicer"
    # ".local/share/prusa-slicer"
  ];
}
