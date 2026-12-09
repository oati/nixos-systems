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

            def get-score-style [input: path]: nothing -> list<record> {
              match (($input | path parse).extension | str lowercase) {
                mscz => (
                  ${lib.getExe' pkgs.p7zip "7z"} x -so $input score_style.mss
                  | from xml
                  | get content
                  | where tag == Style
                  | get 0?.content?
                  | default []
                )
                mscx => (
                  open --raw $input
                  | from xml
                  | get content
                  | where tag == Score
                  | get 0?.content?
                  | default []
                  | where tag == Style
                  | get 0?.content?
                  | default []
                )
                _ => {
                  error make { msg: "--filter-font is only supported for .mscz and .mscx inputs" }
                }
              }
            }

            def filter-style [
              style_path: path
              input: path
              filter_font: string
            ]: nothing -> string {
              let matching_tags: list<string> = (
                get-score-style $input
                | where { ($in.content.0?.content? | default "") == $filter_font }
                | get tag
              )

              let filtered_xml: string = (
                open --raw $style_path
                | from xml
                | update content.0.content { where tag in $matching_tags }
                | to xml --indent 2
              )

              [
                '<?xml version="1.0" encoding="UTF-8"?>'
                $filtered_xml
                ""
              ]
              | str join (char newline)
            }

            def run-mscore [
              input: path
              output: path
              parts: bool
              extra_args: list<string>
            ]: nothing -> nothing {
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

            def main [
              input: path
              output: path
              --style: string
              --filter-font: string
              --parts (-P)
              --dpi (-r): int
              --bitrate (-b): int
              ...mscore_args: string
            ]: nothing -> nothing {
              if $filter_font != null and $style == null {
                error make { msg: "--filter-font requires --style" }
              }

              let base_args: list<string> = [
                (if $dpi != null { [-r ($dpi | into string)] })
                (if $bitrate != null { [-b ($bitrate | into string)] })
                $mscore_args
              ] | compact | flatten

              if $style == null {
                run-mscore $input $output $parts $base_args
                return
              }

              let styles: list<string> = (
                glob ($style_dir | path join '*.mss') | path parse | get stem
              )

              if $style not-in $styles {
                error make { msg: $"invalid --style value '($style)': expected one of ($styles | str join ', ')" }
              }

              let style_path: path = ($style_dir | path join $"($style).mss")

              if $filter_font == null {
                run-mscore $input $output $parts [-S $style_path ...$base_args]
                return
              }

              let tmp_style: path = (mktemp --suffix .mss)

              try {
                filter-style $style_path $input $filter_font | save --force $tmp_style
                run-mscore $input $output $parts [-S $tmp_style ...$base_args]
              } catch {|err|
                rm --force $tmp_style
                error make $err.raw
              }

              rm --force $tmp_style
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
              --filter-font: string           # only replace style tags currently set to this font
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
