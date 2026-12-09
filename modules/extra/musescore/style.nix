{
  config,
  user,
  lib,
  pkgs,
  ...
}:
let
  musescore = pkgs.musescore;

  scoreTextFont = builtins.head config.fonts.fontconfig.defaultFonts.sansSerif;

  musescoreVersion = "${lib.versions.major musescore.version}.${lib.versions.minor musescore.version}0";

  customFontTags = [
    # page and title metadata
    "titleFontFace"
    "subTitleFontFace"
    "composerFontFace"
    "lyricistFontFace"
    "translatorFontFace"
    "partInstrumentFontFace"
    "frameFontFace"
    "headerFontFace"
    "footerFontFace"
    "copyrightFontFace"
    "pageNumberFontFace"

    # instrument names
    "longInstrumentFontFace"
    "shortInstrumentFontFace"

    # bar numbers
    "measureNumberFontFace"
    "measureNumberAlternateFontFace"
    "mmRestRangeFontFace"

    # rehearsal marks
    "rehearsalMarkFontFace"

    # chords
    "chordSymbolAFontFace"
    "chordSymbolBFontFace"
    "nashvilleNumberFontFace"

    # lyrics
    "lyricsOddFontFace"
    "lyricsEvenFontFace"

    # tab and fret diagrams
    "tabFretNumberFontFace"
    "fretDiagramFingeringFontFace"
    "fretDiagramFretNumberFontFace"
  ];

  genFontStyle =
    pkgs.writers.writeNu "generate-musescore-font-style"
      # nu
      ''
        use std/assert

        # extract default fonts from musescore styledef.cpp source file
        def get-fonts [
          styledef: path
        ]: nothing -> table<tag: string, font: string> {
          let default_fonts: table<tag: string, font: string> = (
            open --raw $styledef
            | lines
            | parse --regex '^\s*styleDef\((?<tag>\w+),\s*"(?<font>Edwin|FreeSans)"\)'
          )

          assert ("defaultFontFace" in $default_fonts.tag) "Failed to extract Edwin font tags from styledef.cpp"
          assert ("tabFretNumberFontFace" in $default_fonts.tag) "Failed to extract FreeSans font tags from styledef.cpp"

          $default_fonts
        }

        # generate musescore style from fonts
        def make-mss [
          musescore_version: string
        ]: table<tag: string, font: string> -> string {
          let content: table<tag: string, content: list<string>> = (
            $in
            | update font { [$in] }
            | rename --column { font: content }
          )

          let xml: string = (
            {
              tag: museScore
              attributes: { version: $musescore_version }
              content: [
                { tag: Style, content: $content }
              ]
            }
            | to xml --indent 2
          )

          [
            '<?xml version="1.0" encoding="UTF-8"?>'
            $xml
            ""
          ]
          | str join (char newline)
        }

        # generate mss file
        def main [
          styledef: path
          musescore_version: string
          --font: string
          ...tags: string
        ]: nothing -> string {
          let default_fonts: table<tag: string, font: string> = get-fonts $styledef

          let missing: list<string> = $tags | where { $in not-in $default_fonts.tag }
          assert ($missing | is-empty) $"Unknown font tags: ($missing | str join ', ')"

          $default_fonts
            | update font { |row|
              if $font != null and ($row.tag in $tags) {
                $font
              } else {
                $row.font
              }
            }
            | make-mss $musescore_version
        }
      '';

  upstreamStyle = pkgs.runCommand "musescore-upstream.mss" { } ''
    ${genFontStyle} \
      ${musescore.src}/src/engraving/style/styledef.cpp \
      ${lib.escapeShellArg musescoreVersion} \
      > $out
  '';

  defaultStyle = pkgs.runCommand "musescore-default.mss" { } ''
    ${genFontStyle} \
      ${musescore.src}/src/engraving/style/styledef.cpp \
      ${lib.escapeShellArg musescoreVersion} \
      --font ${lib.escapeShellArg scoreTextFont} \
      ${lib.escapeShellArgs customFontTags} \
      > $out
  '';
in
{
  home-manager.users.${user} = {
    xdg.configFile = {
      "MuseScore/styles/upstream.mss".source = upstreamStyle;
      "MuseScore/styles/default.mss".source = defaultStyle;
    };
  };
}
