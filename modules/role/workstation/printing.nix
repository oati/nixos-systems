{ user, pkgs, ... }:
{
  # GUI for CUPS administration
  programs.system-config-printer.enable = true;

  # printing
  services.printing = {
    enable = true;
    # redundant since CUPS creates temporary queues for printers discovered over mDNS
    browsed.enable = false;
  };

  # scanning
  hardware.sane = {
    enable = true;
    # driverless network scanning over eSCL and WSD
    extraBackends = [ pkgs.sane-airscan ];
    # built-in eSCL backend duplicates every device sane-airscan finds
    disabledDefaultBackends = [ "escl" ];
  };

  users.users.${user}.extraGroups = [
    "lp"
    "scanner"
  ];

  intransience.datastores.system.dirs = [
    "/var/lib/cups"
  ];
}
