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

  musescoreVersion = "${lib.versions.majorMinor musescore.version}0";

  upstreamFonts = lib.concatMapAttrs (font: tags: lib.genAttrs tags (_: font)) {
    Edwin = [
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
    ];

    FreeSans = [
      # tab and fret diagrams
      "tabFretNumberFontFace"
      "fretDiagramFingeringFontFace"
      "fretDiagramFretNumberFontFace"
    ];
  };

  defaultFonts = lib.mapAttrs (_: _: scoreTextFont) upstreamFonts;

  upstreamStyle = upstreamFonts // {
    lyricsMinDistance = 0.25;
    lyricsOddFontSize = 10;
    lyricsEvenFontSize = 10;
  };

  defaultStyle = defaultFonts // {
    # weird numbers to avoid false positives for `mscore-export --undo`
    lyricsMinDistance = 0.81;
    lyricsOddFontSize = 9.1;
    lyricsEvenFontSize = 9.1;
  };

  genStyle =
    pkgs.writers.writeNu "generate-musescore-style"
      # nu
      ''
        # generate musescore style from a { tag: value } json mapping
        def main [
          musescore_version: string
          style_json: string
        ]: nothing -> string {
          let content: table<tag: string, content: list<string>> = (
            $style_json
            | from json
            | transpose tag content
            | update content { [($in | into string)] }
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
      '';

  mkStyle =
    name: style:
    pkgs.runCommand "musescore-${name}.mss" { } ''
      ${genStyle} \
        ${lib.escapeShellArg musescoreVersion} \
        ${lib.escapeShellArg (builtins.toJSON style)} \
        > $out
    '';
in
{
  home-manager.users.${user} = {
    xdg.configFile = {
      "MuseScore/styles/upstream.mss".source = mkStyle "upstream" upstreamStyle;
      "MuseScore/styles/default.mss".source = mkStyle "default" defaultStyle;
    };
  };
}
