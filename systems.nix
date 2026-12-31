# definitions of systems
{
  iso = {
    minimal-x86_64-iso = [
      ./modules/hardware/live-usb-x86_64

      ./modules/core
      ./modules/identity/iso-image
      ./modules/role/installer
      ./modules/role/workstation

      ./modules/desktop/niri
      ./modules/devtools
    ];
  };

  machines = rec {
    erin-pc-small = [
      ./modules/hardware/framework-13-ryzen-ai-300
      ./modules/filesystems/tmpfs-zfs-workstation

      ./modules/hardware/peripherals/portable-monitor
      ./modules/hardware/peripherals/drawing-tablet
      ./modules/hardware/peripherals/gamepad
      ./modules/hardware/peripherals/printers/phomemo-m832

      ./modules/core
      ./modules/identity/erin-pc
      ./modules/role/workstation

      ./modules/desktop/niri
      ./modules/devtools

      ./modules/security/gnupg
      ./modules/security/password-store

      ./modules/extra/discord
      ./modules/extra/signal
    ];

    erin-pc = erin-pc-small ++ [
      ./modules/extra/anytype
      ./modules/extra/claude-code
      ./modules/extra/antigravity
      ./modules/extra/steam
      ./modules/extra/osu-lazer
      ./modules/extra/switch
      ./modules/extra/iloader
      ./modules/extra/chirp
      ./modules/extra/kicad
      ./modules/extra/prusa-slicer
      ./modules/extra/musescore
      ./modules/extra/chess
      ./modules/extra/baduk
      # ./modules/extra/vmware
    ];
  };
}
