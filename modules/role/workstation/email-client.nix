{ user, ... }:
{
  home-manager.users.${user} = { config, ... }: {
    programs.thunderbird = {
      enable = true;

      # https://thunderbird.github.io/policy-templates/
      policies = {
        # no usage data or health reports to mozilla
        DisableTelemetry = true;
        # donation appeals, surveys, announcements
        InAppNotification.Disabled = true;
        # open pdf attachments externally
        DisableBuiltinPDFViewer = true;
        # no add-ons unless explicitly allowed
        ExtensionSettings."*".installation_mode = "blocked";
      };

      settings = {
        # de-branding
        # hide "know your rights" bar on first run
        "mail.rights.override" = true;
        # don't ask to be the default mail client
        "mail.shell.checkDefaultClient" = false;
        # don't load mozilla's web start page into the message pane on launch
        "mailnews.start_page.enabled" = false;
        # disable thundermail promotion
        "mail.accounthub.thundermail.enabled" = false;
        # don't fetch add-on metadata from mozilla
        "extensions.getAddons.cache.enabled" = false;
        # don't ping mozilla to check connectivity
        "network.connectivity-service.enabled" = false;

        # features
        # disable chat
        "mail.chat.enabled" = false;
        # disable filelink (attachment cloud storage)
        "mail.cloud_files.enabled" = false;

        # mail privacy
        # never send read receipts
        "mail.mdn.report.enabled" = false;
        # omit User-Agent header (client and os version)
        "mailnews.headers.sendUserAgent" = false;
        # send Date header in utc, rounded to the minute (hides timezone)
        "mail.sanitize_date_header" = true;
        # omit Content-Language header (hides locale)
        "mail.suppress_content_language" = true;
        # send a placeholder instead of hostname in smtp greeting
        "mail.smtpserver.default.hello_argument" = "[127.0.0.1]";

        # displaying mail
        # render html mail as "simple html" (sanitized)
        "mailnews.display.html_as" = 3;
        # display fewest mime types inline (0 = all, 3 = strictest)
        "mailnews.display.disallow_mime_handlers" = 3;
        # always show full addresses, not just contact names
        "mail.showCondensedAddresses" = false;

        # network requests from mail content
        # block all cookies (see Cookies.AllowSession policy)
        "network.cookie.cookieBehavior" = 2;
        # don't resolve link hostnames ahead of time
        "network.dns.disablePrefetch" = true;
        # don't preload linked pages ahead of time
        "network.prefetch-next" = false;

        # interface
        # compact density
        "mail.uidensity" = 0;
        # message list card height (2 or 3)
        "mail.threadpane.cardsview.rowcount" = 2;
        # open messages in new windows instead of tabs
        "mail.openMessageBehavior" = 0;
        # load userChrome.css
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
      };

      profiles.default = {
        isDefault = true;

        # use system gpg keyring/agent for openpgp
        withExternalGnupg = true;

        # always hide tab bar
        userChrome =
          # css
          ''
            #tabs-toolbar { visibility: collapse !important; }
          '';
      };
    };

    xdg.mimeApps.defaultApplicationPackages = [
      config.programs.thunderbird.package
    ];
  };

  intransience.datastores.home.users.${user}.dirs = [
    ".thunderbird"
  ];

  intransience.datastores.cache.users.${user}.dirs = [
    ".cache/thunderbird"
  ];
}
