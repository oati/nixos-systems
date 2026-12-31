{ user, pkgs, ... }:
let
  package = pkgs.symlinkJoin {
    name = "nautilus-custom";
    inherit (pkgs.nautilus) version meta;
    paths = [ pkgs.nautilus ];
    nativeBuildInputs = [ pkgs.desktop-file-utils ];

    # make desktop entry open in new window
    # by removing DBusActivatable=true since it ignores Exec
    postBuild = ''
      desktop-file-edit --remove-key=DBusActivatable \
        $out/share/applications/org.gnome.Nautilus.desktop
    '';
  };
in
{
  home-manager.users.${user} = {
    home.packages = [ package ];

    xdg.mimeApps.defaultApplicationPackages = [ package ];
  };
}
