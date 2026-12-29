{ ... }:
{
  imports = [
    ../common/utils.nix
    ../common/battery.nix
    ../common/power-button.nix
  ];

  nixpkgs.hostPlatform = {
    system = "x86_64-linux";
  };

  hardware.enableAllHardware = true;
}
