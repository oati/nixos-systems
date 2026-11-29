{ user, pkgs, ... }:
let
  package = pkgs.symlinkJoin {
    name = "nautilus-custom";
    inherit (pkgs.nautilus) version meta;
    paths = [ pkgs.nautilus ];

    # make desktop entry open in new window
    # by removing DBusActivatable=true since it ignores Exec
    postBuild = ''
      pushd $out/share/applications
      rm org.gnome.Nautilus.desktop
      substitute ${pkgs.nautilus}/share/applications/org.gnome.Nautilus.desktop \
        org.gnome.Nautilus.desktop \
        --replace-fail $'DBusActivatable=true\n' ""
      popd
    '';
  };
in
{
  home-manager.users.${user} = {
    home.packages = [ package ];

    xdg.mimeApps.defaultApplicationPackages = [ package ];
  };
}
