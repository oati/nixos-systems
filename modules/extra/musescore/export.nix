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
      stylesDir = "${config.xdg.configHome}/MuseScore/styles";

      mscore-export =
        pkgs.writers.writeNuBin "mscore-export" { }
          # nu
          ''
            const audio_extensions: list<string> = [mp3 wav flac ogg aac]
            const styles_dir: path = '${stylesDir}'

            # build xmlstarlet edit arguments from a .mss style file
            def build-xmlstarlet-args [
              style_file: path
              --filter: string
            ]: nothing -> list<string> {
              let xpath_filter: string = if $filter != null {
                # handle single quotes in $filter
                let concat_args: string = (
                  $filter
                  | split row "'"
                  | each { $"'($in)'" }
                  | str join r#', "'", '#
                )
                $"[. = concat\(($concat_args), \"\"\)]"
              } else ""

              open --raw $style_file
              | from xml
              | get content
              | where tag == Style
              | get 0?.content
              | default []
              | each { |row|
                let value: string = $row.content.0?.content | default ""
                [-u $"//Style/($row.tag)($xpath_filter)" -v $value]
              }
              | flatten
            }

            # patch styles in the main score and all parts of a .mscz archive in-place
            def patch-mscz-styles [
              mscz_file: path
              style_file: path
              --filter: string
            ]: nothing -> nothing {
              let xmlstarlet_args: list<string> = build-xmlstarlet-args $style_file --filter $filter
              if ($xmlstarlet_args | is-empty) {
                return
              }

              let mscz_file: path = $mscz_file | path expand
              let extract_dir: path = mktemp -d

              try {
                do {
                  cd $extract_dir

                  # extract .mscz file
                  ${lib.getExe pkgs.p7zip} x -y $mscz_file '*.mss' '*.mscx' -r | ignore

                  let files: list<path> = glob '**/*.{mss,mscx}'
                  if ($files | is-empty) {
                    return
                  }

                  ${lib.getExe pkgs.xmlstarlet} ed -P --inplace ...$xmlstarlet_args ...$files
                  ${lib.getExe pkgs.zip} -qrD $mscz_file .
                }
              } finally {
                rm -rf $extract_dir
              }
            }

            # run mscore headlessly to export
            def run-mscore [
              source: path
              target: path
              args: list<string>
              --parts
            ]: nothing -> nothing {
              let is_audio: bool = (
                ($target | path parse).extension | str lowercase
              ) in $audio_extensions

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
                  let job_file: path = mktemp --suffix .json

                  try {
                    let target: record = $target | path expand | path parse

                    [
                      {
                        in: ($source | path expand)
                        out: [
                          ($target | path join)
                          [
                            # part prefix
                            ($target.parent | path join $"($target.stem) - ")
                            # extension
                            $".($target.extension)"
                          ]
                        ]
                      }
                    ]
                    | to json
                    | save --force $job_file

                    ${lib.getExe pkgs.musescore} ...$args -j $job_file
                  } finally {
                    rm -f $job_file
                  }
                } else {
                  ${lib.getExe pkgs.musescore} ...$args -o $target $source
                }
              }
            }

            # export a musescore file
            def main [
              source: path
              target: path
              --style: string
              --filter-style: string
              --parts (-P)
              --dpi (-r): int
              --bitrate (-b): int
              ...mscore_args: string
            ]: nothing -> nothing {
              if $filter_style != null and $style == null {
                error make { msg: "--filter-style requires --style" }
              }

              let args: list<string> = [
                (if $dpi != null { [-r ($dpi | into string)] })
                (if $bitrate != null { [-b ($bitrate | into string)] })
                $mscore_args
              ] | compact | flatten

              if $style == null {
                run-mscore $source $target $args --parts=$parts
                return
              }

              let styles: list<string> = glob ($styles_dir | path join '*.mss')
              | path parse | get stem

              if $style not-in $styles {
                error make {
                  msg: $"invalid --style value '($style)': expected one of ($styles | str join ', ')"
                }
              }

              let style_file: path = {
                parent: $styles_dir
                stem: $style
                extension: 'mss'
              } | path join

              let source_ext: string = ($source | path parse).extension | str lowercase

              if $source_ext not-in [mscz mscx] {
                if $filter_style != null {
                  error make { msg: "--filter-style is only supported for .mscz and .mscx inputs" }
                }
                run-mscore $source $target [-S $style_file ...$args] --parts=$parts
                return
              }

              let temp_dir: path = mktemp -d

              try {
                let temp_source: path = $temp_dir | path join $"score.($source_ext)"
                cp $source $temp_source

                match $source_ext {
                  mscz => {
                    patch-mscz-styles $temp_source $style_file --filter $filter_style
                  }
                  mscx => {
                    let xmlstarlet_args: list<string> = (
                      build-xmlstarlet-args $style_file --filter $filter_style
                    )
                    if ($xmlstarlet_args | is-not-empty) {
                      ${lib.getExe pkgs.xmlstarlet} ed -P --inplace ...$xmlstarlet_args $temp_source
                    }
                  }
                }

                run-mscore $temp_source $target $args --parts=$parts
              } finally {
                rm -rf $temp_dir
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
            # list available styles
            def complete-style []: nothing -> list<string> {
              glob ('${stylesDir}' | path join '*.mss') | path parse | get stem
            }

            # export a musescore file
            export extern main [
              source: path                    # source score file
              target: path                    # target file (format inferred from extension)
              --style: string@complete-style  # override score style
              --filter-style: string          # only replace style tags currently set to this value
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
