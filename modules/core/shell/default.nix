{
  user,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./completions.nix
    ./aliases.nix
    ./nixos-utils.nix
    ./utils.nix
  ];

  users.defaultUserShell = pkgs.bash;
  programs.bash.interactiveShellInit = "exec ${lib.getExe pkgs.nushell}";

  home-manager.users.${user} = { config, ... }: {
    programs.nushell = {
      enable = true;

      # ~> config nu --doc
      settings = {
        show_banner = false;
        history.file_format = "sqlite";

        # default "if (term size).columns >= 100 { table -e } else { table }"
        hooks.display_output = "table";

        # number of rows required to show footer
        footer_mode = 25;

        # truncate last column instead of wrapping
        table.trim = {
          methodology = "truncating";
          truncating_suffix = "...";
        };
      };
    };

    home.shell.enableNushellIntegration = true;

    programs.helix.settings.editor.shell = [
      "nu"
      "-c"
    ];

    # validate config.nu
    home.checks =
      let
        configNu = config.home.file."${config.programs.nushell.configDir}/config.nu".source;
      in
      [
        (pkgs.runCommand "nushell-config-check"
          {
            nativeBuildInputs = [ config.programs.nushell.package ];
          }
          ''
            nu -c 'nu-check --debug ${configNu}'
            touch $out
          ''
        )
      ];
  };

  # needed to override default PAGER
  # https://github.com/NixOS/nixpkgs/blob/master/nixos/modules/programs/environment.nix
  environment.variables = {
    PAGER = "moor";
    MOOR = "-terminal-fg";
    # allows systemd commands to use moor
    SYSTEMD_PAGERSECURE = "true";

    NIXPKGS_ALLOW_UNFREE = 1;
  };

  environment.systemPackages = [
    pkgs.moor
  ];
}
