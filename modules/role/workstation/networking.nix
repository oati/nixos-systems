{ config, lib, ... }:
{
  # allows access to captive portals with strict DNS-over-TLS
  # see `modules/core/networking.nix`
  programs.captive-browser = lib.mkIf config.networking.wireless.iwd.enable {
    enable = true;
    # iwd interface name
    interface = lib.mkDefault "wlan0";
  };

  networking = {
    networkmanager = {
      enable = true;
    };
  };

  services = {
    # multicast DNS
    avahi = {
      enable = true;
      nssmdns4 = true;
    };

    # running two mDNS stacks makes them compete for port 5353
    resolved.settings.Resolve.MulticastDNS = false;
  };

  environment.etc = {
    "NetworkManager/system-connections" = {
      source = "/var/opt/NetworkManager/system-connections";
      mode = "symlink";
    };

    avahi = {
      source = "/var/opt/avahi";
      mode = "symlink";
    };
  };

  systemd = {
    tmpfiles.settings."91-var-opt" = {
      "/var/opt/NetworkManager/system-connections".d = {
        user = "root";
        group = "root";
        mode = "0700";
      };

      "/var/opt/avahi".d = {
        user = "root";
        group = "root";
        mode = "0755";
      };
    };

    # reduce startup delay
    services.NetworkManager-wait-online.enable = false;
    network.wait-online.enable = false;
  };

  intransience.datastores.system.dirs = [
    "/var/lib/NetworkManager"
  ];
}
