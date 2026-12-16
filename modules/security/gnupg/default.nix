{ user, pkgs, ... }:
{
  imports = [
    ./pam.nix
  ];

  home-manager.users.${user} = {
    programs.gpg.enable = true;

    services.gpg-agent = {
      enable = true;
      pinentry.package = pkgs.pinentry-gnome3;

      # inactivity timeout
      defaultCacheTtl = 2 * 24 * 60 * 60; # 2 days
      # required entry
      maxCacheTtl = 365 * 24 * 60 * 60; # 1 year
    };

    # needed for pinentry-gnome3
    home.packages = [ pkgs.gcr_3 ];
  };

  intransience.datastores.home.users.${user}.dirs = [
    {
      path = ".gnupg";
      mode = "0700";
    }
  ];
}
