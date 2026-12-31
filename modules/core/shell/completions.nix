{
  config,
  user,
  pkgs,
  ...
}:
let
  manPages = pkgs.buildEnv {
    name = "man-pages";
    paths = config.environment.systemPackages ++ config.home-manager.users.${user}.home.packages;
    pathsToLink = [ "/share/man" ];
    extraOutputsToInstall = [ "man" ];
  };

  fishCompletions =
    pkgs.runCommand "fish-completions"
      {
        nativeBuildInputs = [
          pkgs.fish
          pkgs.writableTmpDirAsHomeHook
        ];
        env.MANPATH = "${manPages}/share/man";
      }
      ''
        fish -c fish_update_completions

        mkdir -p $out
        cp $HOME/.cache/fish/generated_completions/*.fish $out
        cp ${pkgs.fish.src}/share/completions/*.fish $out
      '';
in
{
  home-manager.users.${user} = { config, ... }: {
    programs.carapace = {
      enable = true;

      extraPackages = [
        pkgs.zsh
        pkgs.fish
      ];

      environment = {
        # bridges
        CARAPACE_BRIDGES = "zsh,fish";
        # fish completions location
        fish_complete_path = "${config.xdg.dataHome}/fish-completions";

        # allow unknown flags for completions
        CARAPACE_LENIENT = true;
        # case insensitive
        CARAPACE_MATCH = 1;
      };
    };

    xdg.dataFile."fish-completions".source = fishCompletions;
  };
}
