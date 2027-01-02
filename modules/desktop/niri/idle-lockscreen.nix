{
  user,
  lib,
  pkgs,
  config,
  ...
}:
{
  programs.gtklock = {
    enable = true;

    modules = [
      pkgs.gtklock-powerbar-module
    ];
  };

  # run suspend-on-battery while power is disconnected (see below)
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ATTR{online}=="0", TAG+="systemd", ENV{SYSTEMD_USER_WANTS}+="suspend-on-battery.service"
  '';

  home-manager.users.${user} = {
    services.swayidle = {
      enable = true;

      # wait for command to finish
      extraArgs = [ "-w" ];

      events = rec {
        # daemonize so swayidle doesn't block until unlock
        lock = "${lib.getExe pkgs.gtklock} -d";
        before-sleep = lock;
      };

      timeouts = [
        {
          # lock
          timeout = 5 * 60;
          command = "${lib.getExe' config.systemd.package "loginctl"} lock-session";
        }
        {
          # turn off screens
          timeout = 6 * 60;
          command = "${lib.getExe config.programs.niri.package} msg action power-off-monitors";
        }
      ];
    };

    # separate swayidle that only runs on battery
    systemd.user.services.suspend-on-battery = {
      Unit = {
        Description = "Suspend when idle on battery";
        # stop when udev no longer wants this
        StopWhenUnneeded = true;
        # keep udev's start job when default.target is isolated at login
        IgnoreOnIsolate = true;
        # keep retrying until the compositor is up
        StartLimitIntervalSec = 0;
      };
      Service = {
        # swayidle runs commands with sh
        Environment = [ "PATH=${lib.makeBinPath [ pkgs.bash ]}" ];
        ExecStart =
          let
            # suspend on battery
            timeout = 15 * 60;
          in
          lib.concatStringsSep " " [
            (lib.getExe pkgs.swayidle)
            "-w"
            # needed to respect idle inhibitors
            "idlehint ${toString timeout}"
            "timeout ${toString timeout} '${lib.getExe' config.systemd.package "systemctl"} suspend'"
          ];
        Restart = "always";
        RestartSec = 5;
      };
    };

    programs.nushell.extraConfig =
      # nu
      ''
        # keep the system from sleeping or triggering idle timeouts
        # while a command runs or until Ctrl+C
        def --wrapped insomnia [...command: string] {
          let command = if ($command | is-empty) { [sleep infinity] } else { $command }
          (
            systemd-inhibit
            --what=sleep:idle
            --who=insomnia
            $"--why=($command | str join (char space))"
            ...$command
          )
        }
      '';
  };
}
