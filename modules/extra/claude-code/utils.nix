{ user, ... }:
{
  home-manager.users.${user} = {
    programs.nushell = {
      shellAliases = {
        "clonv list" = "claude-conversations list";
        "clonv resume" = "claude-conversations resume";
        "clonv delete" = "claude-conversations delete";
      };

      extraConfig =
        # nu
        ''
          module claude-conversations {
            # find the closest parent directory that is a claude project
            def get-project []: nothing -> path {
              let cwd_parts: list<string> = pwd -P | path split
              let project = ($cwd_parts | length)..1
              | each { |n|
                $cwd_parts | first $n | path join | str replace --all --regex '[^a-zA-Z0-9]' '-'
              }
              | each { |name| $env.HOME | path join .config/claude/projects $name }
              | where { path exists }
              | get 0?

              if $project == null {
                error make --unspanned { msg: "no claude code project found" }
              }

              $project
            }

            # list claude code conversations in the current project
            export def list [
              --long (-l) # include session ids
            ]: nothing -> table {
              let conversations: table = glob (get-project | path join '*.jsonl')
              | each { |file|
                let entries: list<string> = open --raw $file | lines

                # latest conversation titles
                let titles: record = $entries
                | where $it =~ '^\{"type":"(ai|custom)-title"'
                | each { from json }
                | into record

                {
                  title: ($titles.customTitle? | default $titles.aiTitle?)
                  length: ($entries | where { str contains '"origin":{"kind":"human"}' } | length)
                  modified: (ls $file | get 0.modified)
                  session: ($file | path parse | get stem)
                }
              } | sort-by modified --reverse

              if $long { $conversations } else { $conversations | reject session }
            }

            # resume a conversation by index from `claude-conversations list`
            export def resume [index: int] {
              claude --resume (list -l | get $index | get session)
            }

            # delete conversations by indices from `claude-conversations list`
            export def delete [
              ...indices: int
              --force (-f) # skip confirmation
            ] {
              let project: path = get-project
              let conversations: table = list -l
              let selected = $indices
              | each { |index| $conversations | get $index | insert index $index }

              if ($selected | is-empty) {
                print "nothing to delete"
                return
              }

              if not $force {
                $selected | print
                if (input "delete these conversations? [y/N] ") != "y" { return }
              }

              for session in $selected.session {
                let file: record = {
                  parent: $project
                  stem: $session
                  extension: 'jsonl'
                }
                # subagent data is stored in a directory next to the conversation
                rm -rf ($file | path join) ($file | reject extension | path join)
              }
            }
          }

          use claude-conversations
        '';
    };
  };
}
