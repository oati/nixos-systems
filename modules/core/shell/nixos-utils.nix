{
  user,
  lib,
  pkgs,
  ...
}:
{
  programs.nh = {
    enable = true;
    flake = "/etc/nixos";
  };

  home-manager.users.${user} = {
    programs.nushell = {
      extraConfig =
        # nu
        ''
          module nixos-generations {
            # list nixos generations
            export def list []: nothing -> table {
              nixos-rebuild list-generations --json | from json
              | update date {into datetime}
              | rename --column {
                configurationRevision: revision
                nixosVersion: version
                kernelVersion: kernel
              }
              | move current --after generation
              | move revision --after date
            }

            # switch to a generation by index from `nixos-generations list`
            export def switch [index: int] {
              let generation: int = list | get $index | get generation

              run0 nix-env -p /nix/var/nix/profiles/system --switch-generation $generation
            }

            # delete generations by indices from `nixos-generations list`
            export def delete [...indices: oneof<int, range>] {
              let generations_list: table = list
              let generations: list<int> = $indices | each { |item|
                match ($item | describe) {
                  "int" => {
                    $generations_list | select $item
                  }
                  "range" => {
                    $generations_list | slice $item
                  }
                }
              } | flatten | where current == false | get generation

              if ($generations | is-not-empty) {
                run0 nix-env -p /nix/var/nix/profiles/system --delete-generations ...$generations
                # clean up boot entries
                run0 /nix/var/nix/profiles/system/bin/switch-to-configuration boot
              }
            }

            # delete all generations except current
            export def "delete all" [] {
              delete 0..
            }

            # show the closure diff of two generations by indices from `nixos-generations list`
            # second generation is the current system if not specified
            export def diff [index1: int, index2?: int] {
              let generations_list: table = list

              let path1: string = $'/nix/var/nix/profiles/system-(
                $generations_list | get generation | get $index1
              )-link'

              let path2: string = if $index2 != null {
                $'/nix/var/nix/profiles/system-(
                  $generations_list | get generation | get $index2
                )-link'
              } else {
                '/run/current-system'
              }

              ${lib.getExe pkgs.dix} diff $path1 $path2
            }
          }

          use nixos-generations


          # activate the boot default configuration
          def "nh os restore" [] {
            run0 /nix/var/nix/profiles/system/bin/switch-to-configuration test
          }

          # update nix flake to match system nixpkgs
          def --wrapped "nix flake update-follow" [...rest] {
            let system_nixpkgs = nix flake metadata --json /etc/nixos | from json
            | get locks.nodes
            | get ($in.root.inputs.nixpkgs)
            | get locked
            | $'github:($in.owner)/($in.repo)/($in.rev)'

            nix flake update --override-input nixpkgs $system_nixpkgs ...$rest
          }
        '';
    };
  };
}
