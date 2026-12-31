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
            const styles_dir: directory = ${builtins.toJSON stylesDir}

            # build xmlstarlet edit arguments from a .mss style file
            def build-xmlstarlet-args [
              style_file: path
              --undo-file: path
            ]: nothing -> list<string> {
              # read a .mss style file into a table of tags and values
              def read-style []: path -> table<tag: string, value: string> {
                open --raw
                | from xml
                | get content
                | where tag == Style
                | get 0?.content
                | default []
                | each { {tag: $in.tag, value: ($in.content.0?.content | default "")} }
              }

              let style_values: table = $style_file | read-style

              if $undo_file == null {
                $style_values | each { [-u $'//Style/($in.tag)' -v $in.value] } | flatten
              } else {
                # only update tags set to the undo value
                $style_values
                | join --prefix undo_ ($undo_file | read-style) tag
                | each { |row|
                  # handle single quotes in the undo value
                  let concat_args: string = $row.undo_value
                  | str replace --all "'" `', "'", '`
                  | $"'($in)'"

                  [-u $"//Style/($row.tag)[. = concat\(($concat_args), \"\"\)]" -v $row.value]
                }
                | flatten
              }
            }

            # patch styles in the main score and all parts of a .mscz archive in-place
            def patch-mscz-styles [
              mscz_file: path
              style_file: path
              --undo-file: path
            ]: nothing -> nothing {
              let xmlstarlet_args: list<string> = (
                build-xmlstarlet-args $style_file --undo-file $undo_file
              )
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
                XDG_DATA_HOME: (
                  if $is_audio { $env.XDG_DATA_HOME? } else ${builtins.toJSON pkgs.emptyDirectory}
                )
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
                            ($target.parent | path join $'($target.stem) - ')
                            # extension
                            $'.($target.extension)'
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
              --undo: string
              --parts (-P)
              --dpi (-r): int
              --bitrate (-b): int
              ...mscore_args: string
            ]: nothing -> nothing {
              # validate a style name and resolve it to its .mss file
              def resolve-style [
                flag_span: record  # span of the flag and its value, for error labels
              ]: string -> path {
                let name: string = $in
                let style_names: list<string> = glob ($styles_dir | path join '*.mss')
                | path parse | get stem

                if $name not-in $style_names {
                  error make {
                    msg: $"invalid style '($name)'"
                    label: {
                      text: $'expected one of ($style_names | str join ', ')'
                      span: $flag_span
                    }
                  }
                }

                {
                  parent: $styles_dir
                  stem: $name
                  extension: mss
                } | path join
              }

              if $undo != null and $style == null {
                error make {
                  msg: '--undo requires --style'
                  label: { text: 'used without --style', span: (metadata $undo).span }
                }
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

              let style_file: path = $style | resolve-style (metadata $style).span
              let undo_file: oneof<path, nothing> = if $undo != null {
                $undo | resolve-style (metadata $undo).span
              }

              let source_ext: string = ($source | path parse).extension | str lowercase

              if $source_ext not-in [mscz mscx] {
                if $undo != null {
                  error make {
                    msg: '--undo is only supported for .mscz and .mscx inputs'
                    label: { text: $'used with a .($source_ext) input', span: (metadata $undo).span }
                  }
                }
                run-mscore $source $target [-S $style_file ...$args] --parts=$parts
                return
              }

              let temp_dir: directory = mktemp -d

              try {
                let temp_source: path = $temp_dir | path join $'score.($source_ext)'
                cp $source $temp_source

                match $source_ext {
                  mscz => {
                    patch-mscz-styles $temp_source $style_file --undo-file $undo_file
                  }
                  mscx => {
                    let xmlstarlet_args: list<string> = (
                      build-xmlstarlet-args $style_file --undo-file $undo_file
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
              glob (${builtins.toJSON stylesDir} | path join '*.mss') | path parse | get stem
            }

            # export a musescore file
            export extern main [
              source: path                    # source score file
              target: path                    # target file (format inferred from extension)
              --style: string@complete-style  # override score style
              --undo: string@complete-style   # only replace style tags set to this style's values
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
