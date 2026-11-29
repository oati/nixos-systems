{
  user,
  lib,
  pkgs,
  ...
}:
let
  package = pkgs.signal-desktop.overrideAttrs (prevAttrs: {
    # signal to the systemd service when the main window exists
    # see ExecStartPost below
    postPatch = (prevAttrs.postPatch or "") + ''
      substituteInPlace app/main.main.ts --replace-fail \
      'mainWindow = new BrowserWindow(windowOptions);' \
      'mainWindow = new BrowserWindow(windowOptions);
      if (process.env.SIGNAL_READY_FIFO)
        fsExtra.writeFileSync(process.env.SIGNAL_READY_FIFO, "");'
    '';
  });
in
{
  imports = [
    ./packages
  ];

  home-manager.users.${user} = {
    home.packages = [
      package

      # override binary in PATH
      # start the service, then run normally
      (lib.hiPrio (
        pkgs.writers.writeDashBin "signal-desktop" ''
          systemctl --user start signal-desktop.service &&
          exec ${lib.getExe package} "$@"
        ''
      ))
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
        Type = "exec";
        RuntimeDirectory = "signal";
        Environment = "SIGNAL_READY_FIFO=%t/signal/ready";
        ExecStartPre = [
          # wait for system tray dbus
          "${lib.getExe' pkgs.glib "gdbus"} wait --session org.kde.StatusNotifierWatcher"
          # create ready signal fifo
          "${lib.getExe' pkgs.coreutils "mkfifo"} $SIGNAL_READY_FIFO"
        ];
        ExecStart = "${lib.getExe package} --start-in-tray";
        # start job completes when fifo is closed
        ExecStartPost = "${lib.getExe' pkgs.coreutils "cat"} $SIGNAL_READY_FIFO";
        Restart = "on-failure";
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
