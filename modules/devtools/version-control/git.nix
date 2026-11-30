{ user, ... }:
{
  home-manager.users.${user} = {
    programs.git = {
      enable = true;

      settings = {
        user = {
          name = "Erin";
          email = "79354991+oati@users.noreply.github.com";
        };
        init.defaultBranch = "main";
      };

      ignores = [
        "result"
      ];
    };

    programs.git-credential-oauth.enable = true;
  };
}
