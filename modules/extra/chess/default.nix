{
  user,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./packages
  ];

  home-manager.users.${user} = { config, ... }: {
    home.packages = with pkgs; [
      nibbler
      lc0
    ];

    # https://lczero.org/dev/wiki/networks/
    xdg.configFile."lc0/network".source = pkgs.fetchurl {
      url = "https://storage.lczero.org/files/networks-contrib/big-transformers/BT4-1740.pb.gz";
      hash = "sha256-SpfZHJHnun0nuxLP1tOZdaeBk3I5ZHmGlDHLtHmpf8s=";
    };

    xdg.configFile."Nibbler/engines.json".text = builtins.toJSON {
      ${builtins.unsafeDiscardStringContext (lib.getExe pkgs.lc0)} = {
        args = [ ];
        options = {
          WeightsFile = "${config.xdg.configHome}/lc0/network";
          Backend = "onnx-migraphx";
        };
        search_nodes = null;
        search_nodes_special = 10000;
        limit_by_time = false;
      };
    };
  };

  intransience.datastores.cache.users.${user}.dirs = [
    # compiled networks
    ".cache/lc0"
  ];
}
