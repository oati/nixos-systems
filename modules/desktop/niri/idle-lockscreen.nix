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
        {
          # suspend on battery only
          timeout = 15 * 60;
          command = toString (
            pkgs.writers.writeNu "suspend-on-battery"
              # nu
              ''
                let on_battery: bool = (
                  ${lib.getExe' config.systemd.package "busctl"}
                  --json=short
                  get-property
                  org.freedesktop.UPower
                  /org/freedesktop/UPower
                  org.freedesktop.UPower
                  OnBattery
                  | from json | get data
                )

                if $on_battery {
                  ${lib.getExe' config.systemd.package "systemctl"} suspend
                }
              ''
          );
        }
      ];
    };

    programs.nushell.extraConfig =
      # nu
      ''
        # keep the system from sleeping while a command runs, or until Ctrl+C
        # the screen still locks when idle
        def --wrapped insomnia [...command: string] {
          let command = if ($command | is-empty) { [sleep infinity] } else { $command }
          (
            systemd-inhibit
            --what=sleep
            --who=insomnia
            $"--why=($command | str join (char space))"
            ...$command
          )
        }
      '';
  };
}
