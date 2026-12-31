{ pkgs, ... }:
{
  services.printing.drivers = [ pkgs.cups-phomemo ];
}
