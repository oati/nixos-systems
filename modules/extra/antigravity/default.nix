{ user, ... }: {
  home-manager.users.${user} = {
    programs.antigravity-cli = {
      enable = true;
    };

    programs.git.ignores = [
      ".antigravitycli"
    ];
  };

  intransience.datastores.home.users.${user} = {
    files = [
      ".config/antigravity/credential-user-scope"
      ".gemini/antigravity-cli/cache/onboarding.json"
    ];

    dirs = [
      ".gemini/meow"
      ".gemini/antigravity-cli/conversations"
    ];
  };
}
