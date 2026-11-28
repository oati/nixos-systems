{
  user,
  lib,
  pkgs,
  ...
}:
let
  package = pkgs.signal-desktop;
in
{
  imports = [
    ./packages
  ];

  home-manager.users.${user} = {
    home.packages = [
      package

      # override binary in PATH
      # if the service is running, run normally
      # otherwise start the service
      (
        let
          systemctl = lib.getExe' pkgs.systemd "systemctl";
        in
        lib.hiPrio (
          pkgs.writers.writeDashBin "signal-desktop" ''
            if ${systemctl} --user is-active --quiet signal-desktop.service; then
              exec ${lib.getExe package} "$@"
            else
              exec ${systemctl} --user start signal-desktop.service
              exec ${lib.getExe package} "$@"
            fi
          ''
        )
      )
    ];

    # autostart
    systemd.user.services.signal-desktop = {
      Unit = {
        Description = "Signal Client";
        PartOf = [ "graphical-session.target" ];
        After = [
          "graphical-session.target"
          "dbus.service"
        ];
        Wants = [ "dbus.service" ];
      };
      Service = {
        ExecStartPre = "${lib.getExe' pkgs.glib "gdbus"} wait --session org.kde.StatusNotifierWatcher";
        ExecStart = "${lib.getExe package} --start-in-tray";
        Restart = "on-failure";
        RestartSec = "5s";
        # chromium moves its main process into its own scope but leaves helpers behind
        # SIGTERM only the main process, which shuts its helpers down itself
        KillMode = "mixed";
      };
      Install = {
        WantedBy = [ "graphical-session.target" ];
      };
    };
  };

  intransience.datastores.home.users.${user}.dirs = [
    ".config/Signal"
  ];
}
