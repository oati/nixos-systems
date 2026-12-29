{ user, ... }:
{
  home-manager.users.${user} = {
    programs.niri.settings.window-rules = [
      # steam notifications
      {
        matches = [
          { app-id = "steam"; }
          { title = "^notificationtoasts_\\d+_desktop$"; }
        ];

        default-floating-position = {
          relative-to = "bottom-right";
          x = 10;
          y = 10;
        };
      }
      # steam games
      {
        matches = [
          { app-id = "^steam_app_[0-9]+$"; }
        ];

        variable-refresh-rate = true;
        open-fullscreen = true;
      }
    ];
  };
}
