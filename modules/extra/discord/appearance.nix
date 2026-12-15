{ flakes, user, ... }:
{
  home-manager.users.${user} = {
    programs.vesktop.vencord = {
      settings.enabledThemes = [
        "system-fonts.css"
        "amoled-cord.css"
        "hide-bloat.css"
      ];

      themes = {
        system-fonts =
          # css
          ''
            :root {
              --font-primary: "sans-serif";
              --font-display: "sans-serif";
              --font-code: "monospace";
            }
          '';

        amoled-cord = "${flakes.amoled-cord}/clients/amoled-cord.theme.css";

        hide-bloat =
          # css
          ''
            :is(
              /* message box buttons */
              [class*="container"]:has(> [aria-label="Send a gift"]),
              [class*="buttonContainer"]:has(> [aria-label="Open sticker picker"]),
              [class*="buttonContainer"]:has(> [aria-label="Open GIF picker"]),
              [class*="app-launcher-entrypoint"],
              /* nitro nag box */
              [class*=upsell],
              /* DMs list */
              [href="/activities"],
              [href="/library"],
              [href="/store"],
              [href="/shop"],
              [href="/quest-home"],
            ) {
              display: none;
              pointer-events: none;
            }
          '';
      };
    };
  };
}
