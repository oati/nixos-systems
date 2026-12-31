{ user, pkgs, ... }:
let
  package = pkgs.loupe;
in
{
  home-manager.users.${user} = {
    home.packages = [ package ];

    xdg.mimeApps.defaultApplicationPackages = [ package ];
  };
}
