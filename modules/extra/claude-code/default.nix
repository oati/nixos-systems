{ user, pkgs, ... }:
{
  imports = [
    ./utils.nix
  ];

  home-manager.users.${user} = { lib, ... }: {
    programs.claude-code = {
      enable = true;
      # allow temporary settings
      mutableSettings = true;

      settings = {
        theme = "dark";
        cleanupPeriodDays = 36500;
        env.CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
      };
    };

    programs.git.ignores = [
      ".claude"
    ];

    home.activation = {
      setClaudeCodeJSON =
        let
          settings = {
            hasCompletedOnboarding = true;
            copyOnSelect = false;
          };
        in
        lib.hm.dag.entryAfter [ "writeBoundary" ]
          # sh
          ''
            run mkdir -p $VERBOSE_ARG ~/.config/claude
            run cp $VERBOSE_ARG \
              --remove-destination \
              --no-preserve=mode \
              ${(pkgs.formats.json { }).generate "claude-json" settings} \
              ~/.config/claude/.claude.json
          '';
    };
  };

  intransience.datastores.home.users.${user} = {
    files = [
      ".config/claude/.credentials.json"
    ];

    dirs = [
      ".config/claude/projects"
    ];
  };
}
