{ ... }:
{
  # load thunderbolt driver in stage 1
  boot.initrd.kernelModules = [ "thunderbolt" ];

  # userspace thunderbolt security daemon
  services.hardware.bolt.enable = true;

  intransience.datastores.system.dirs = [
    # enrolled devices
    "/var/lib/boltd"
  ];
}
