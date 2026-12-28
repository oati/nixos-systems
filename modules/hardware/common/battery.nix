{ ... }:
{
  # battery status daemon
  services.upower.enable = true;

  intransience.datastores.system.dirs = [
    # charge history
    "/var/lib/upower"
  ];
}
