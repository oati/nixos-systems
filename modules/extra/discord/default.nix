{
  user,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./appearance.nix
  ];

  home-manager.users.${user} =
    { config, ... }:
    {
      programs.vesktop = {
        enable = true;

        package =
          let
            # see https://github.com/NixOS/nixpkgs/pull/591162
            vesktop-unpatched =
              lib.warnIf (lib.versionAtLeast pkgs.vesktop.version "1.7.0")
                "nixpkgs vesktop is now ${pkgs.vesktop.version}"
                (
                  pkgs.callPackage (builtins.fetchurl {
                    url = "https://raw.githubusercontent.com/NixOS/nixpkgs/bc0a78f3ea29a3c4c895bff51724d43da71105a0/pkgs/by-name/ve/vesktop/package.nix";
                    sha256 = "sha256-h/qxEl50yI7N/3NFlRL1QxfPMNx09lZwbE5dnfs1SM8=";
                  }) { }
                );

            vesktop = vesktop-unpatched.overrideAttrs (prevAttrs: {
              postPatch = (prevAttrs.postPatch or "") + ''
                # signal to the systemd service when the main window exists
                # see ExecStartPost below
                substituteInPlace src/main/mainWindow.ts --replace-fail \
                'mainWin = createMainWindow();' \
                'mainWin = createMainWindow();
                if (process.env.VESKTOP_READY_FIFO)
                    require("fs").writeFileSync(process.env.VESKTOP_READY_FIFO, "");'

                # let the systemd service restart vesktop instead of relaunching outside of it
                # see RestartForceExitStatus below
                substituteInPlace src/main/utils/relaunch.ts --replace-fail \
                'export async function relaunch() {' \
                'export async function relaunch() {
                    if (process.env.VESKTOP_READY_FIFO) return app.exit(75);'
              '';
            });

          in
          vesktop.override {
            withMiddleClickScroll = true;
            withSystemVencord = false;
          };

        # https://github.com/Vencord/Vesktop/blob/main/src/shared/settings.d.ts
        settings = {
          discordBranch = "stable";
          arRPC = true;
          enableSplashScreen = false;
          hardwareAcceleration = true;
          hardwareVideoAcceleration = true;
          clickTrayToShowHide = true;
          disableMinSize = true;
          customTitleBar = true;
        };

        vencord = {
          settings = {
            autoUpdate = true;
            autoUpdateNotifications = false;
            useQuickCss = true;
            disableMinSize = true;

            plugins = {
              # discord features
              FakeNitro.enabled = true;
              Experiments.enabled = true;
              BetterSessions.enabled = true;

              # quality of life
              CustomIdle = {
                enabled = true;
                idleTimeout = 10;
                remainInIdle = false;
              };

              AlwaysTrust.enabled = true;
              CleanURLs.enabled = true;
              FixImagesQuality.enabled = true;

              BlurNSFW.enabled = true;
              HideMedia.enabled = true;
              NoUnblockToJump.enabled = true;

              PinDMs.enabled = true;
              CallTimer.enabled = true;
              MessageLinkEmbeds.enabled = true;
              ImageFilename.enabled = true;
              ImageLink.enabled = true;
              CopyFileContents.enabled = true;

              PictureInPicture = {
                enabled = true;
                loop = false;
              };
              YoutubeAdblock.enabled = true;
              FixYoutubeEmbeds.enabled = true;

              FullUserInChatbox.enabled = true;
              FullSearchContext.enabled = true;
              ValidReply.enabled = true;
              ValidUser.enabled = true;

              VoiceChatDoubleClick.enabled = true;

              # sending messages
              PreviewMessage.enabled = true;
              SendTimestamps.enabled = true;
              VoiceMessages.enabled = true;

              GifPaste.enabled = true;
              StickerPaste.enabled = true;
              GreetStickerPicker.enabled = true;

              # message info
              ReplyTimestamp.enabled = true;
              ViewRaw.enabled = true;
              VoiceDownload.enabled = true;

              # user info
              FixOwnerCrown.enabled = true;
              FriendsSince.enabled = true;
              MutualGroupDMs.enabled = true;
              PlatformIndicators.enabled = true;
              ViewIcons = {
                enabled = true;
                format = "png";
                imgSize = "4096";
              };
              TypingIndicator.enabled = true;
              TypingTweaks.enabled = true;
              UserVoiceShow.enabled = true;
              MentionAvatars.enabled = true;
              RelationshipNotifier.enabled = true;

              # server info
              ServerInfo.enabled = true;
              MemberCount.enabled = true;
              ShowHiddenChannels.enabled = true;
              ShowHiddenThings.enabled = true;
              PermissionsViewer.enabled = true;

              # moderating servers
              ExpressionCloner.enabled = true;
              PauseInvitesForever.enabled = true;
            };
          };
        };
      };

      home.packages = [
        # override binary in PATH
        # start the service, then run normally
        (lib.hiPrio (
          pkgs.writers.writeDashBin "vesktop" ''
            systemctl --user start vesktop.service &&
            exec ${lib.getExe config.programs.vesktop.package} "$@"
          ''
        ))
      ];

      # autostart
      systemd.user.services.vesktop = {
        Unit = {
          Description = "Discord Client";
          PartOf = [ "graphical-session.target" ];
          After = [
            "graphical-session.target"
            "dbus.service"
          ];
          Wants = [ "dbus.service" ];
        };
        Service = {
          Type = "exec";
          RuntimeDirectory = "vesktop";
          Environment = "VESKTOP_READY_FIFO=%t/vesktop/ready";
          ExecStartPre = [
            # wait for system tray dbus
            "${lib.getExe' pkgs.glib "gdbus"} wait --session org.kde.StatusNotifierWatcher"
            # create ready signal fifo
            "${lib.getExe' pkgs.coreutils "mkfifo"} $VESKTOP_READY_FIFO"
          ];
          ExecStart = "${lib.getExe config.programs.vesktop.package} --start-minimized";
          # start job completes when fifo is closed
          ExecStartPost = "${lib.getExe' pkgs.coreutils "cat"} $VESKTOP_READY_FIFO";
          Restart = "on-failure";
          # exit status of patched relaunch
          RestartForceExitStatus = "75";
          SuccessExitStatus = "75";
          # chromium moves its main process into its own scope but leaves helpers behind
          # SIGTERM only the main process, which shuts its helpers down itself
          KillMode = "mixed";
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };

  intransience.datastores.home.users.${user}.dirs = [
    ".config/vesktop"
  ];
}
