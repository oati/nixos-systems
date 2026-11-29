{ user, pkgs, ... }:
let
  anytype = pkgs.anytype;
in
{
  imports = [
    ./appearance.nix
  ];

  home-manager.users.${user} = {
    home.packages = [ anytype ];

    # prevent anytype from automatically creating bad desktop entry
    xdg.dataFile."applications/anytype.desktop" = {
      source = "${anytype}/share/applications/anytype.desktop";
      force = true;
    };
  };

  intransience.datastores.home.users.${user}.dirs = [
    ".config/anytype"
  ];
}
