{
  user,
  lib,
  pkgs,
  ...
}:
{
  home-manager.users.${user} =
    { config, ... }:
    let
      styleDir = "${config.xdg.configHome}/MuseScore/styles";

      mscore-export =
        pkgs.writers.writeNuBin "mscore-export" { }
          # nu
          ''
            const audio_extensions: list<string> = [mp3 wav flac ogg]
            const style_dir: path = '${styleDir}'

            def main [
              input: path
              output: path
              --style: string
              --parts (-P)
              --dpi (-r): int
              --bitrate (-b): int
              ...mscore_args: string
            ]: nothing -> nothing {
              let style_args: list<string> = if $style != null {
                let styles: list<string> = (
                  glob ($style_dir | path join '*.mss') | path parse | get stem
                )

                if $style not-in $styles {
                  error make { msg: $"invalid --style value '($style)': expected one of ($styles | str join ', ')" }
                }

                [-S ($style_dir | path join $"($style).mss")]
              } else []

              let extra_args: list<string> = [
                $style_args
                (if $dpi != null { [-r ($dpi | into string)] })
                (if $bitrate != null { [-b ($bitrate | into string)] })
                $mscore_args
              ] | compact | flatten

              let is_audio: bool = (($output | path parse).extension | str lowercase) in $audio_extensions

              with-env {
                # render headlessly without connecting to a display server
                QT_QPA_PLATFORM: offscreen
                # stop musescore from overwriting QT_QPA_PLATFORM
                MU_QT_QPA_PLATFORM: offscreen
                # avoid gtk3 platform theme trying to open a display when headless
                QT_QPA_PLATFORMTHEME: null
                # skip loading musesampler unless exporting audio
                XDG_DATA_HOME: (if $is_audio { $env.XDG_DATA_HOME? } else '${pkgs.emptyDirectory}')
              } {
                if $parts {
                  let output_parsed: record<parent: string, stem: string, extension: string> = (
                    $output | path expand | path parse
                  )
                  let part_prefix: path = (
                    $output_parsed.parent | path join $"($output_parsed.stem) - "
                  )

                  let job: path = (mktemp --suffix .json)

                  try {
                    [
                      {
                        in: ($input | path expand)
                        out: [
                          ($output | path expand)
                          [
                            $part_prefix
                            $".($output_parsed.extension)"
                          ]
                        ]
                      }
                    ]
                    | to json
                    | save --force $job

                    ${lib.getExe' pkgs.musescore "mscore"} ...$extra_args -j $job
                  } catch {|err|
                    rm --force $job
                    error make $err.raw
                  }

                  rm --force $job
                } else {
                  ${lib.getExe' pkgs.musescore "mscore"} ...$extra_args -o $output $input
                }
              }
            }
          '';
    in
    {
      home.packages = [ mscore-export ];

      # nushell completions
      programs.nushell.extraConfig =
        # nu
        ''
          module mscore-export {
            def complete-style []: nothing -> list<string> {
              glob ('${styleDir}' | path join '*.mss') | path parse | get stem
            }

            # export a musescore file headlessly
            export extern main [
              input: path                     # input score file
              output: path                    # output file (format inferred from extension)
              --style: string@complete-style  # override score style
              --parts (-P)                    # export score and individual parts
              --dpi (-r): int                 # output resolution in dpi (for images)
              --bitrate (-b): int             # output bitrate in kbps (for mp3)
              --help (-h)                     # display the help message for this command
              ...mscore_args: string          # additional arguments passed directly to mscore
            ]: nothing -> nothing
          }

          use mscore-export
        '';
    };
}
