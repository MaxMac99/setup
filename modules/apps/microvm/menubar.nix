# Menu bar entry for the vfkit VMs, as a SwiftBar plugin (Home-Manager
# module). mk-darwin-vm.nix registers each VM in `darwinVms`; this file is
# imported once per VM, which the module system dedupes.
#
# SwiftBar itself is a cask (modules/apps/swiftbar.nix). Without it the
# plugin just sits unused in ~/.config/swiftbar.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.darwinVms;

  vmSection = name: vm: let
    cli = lib.getExe vm.cli;
  in ''
    state="$(${cli} status 2>/dev/null | ${pkgs.jq}/bin/jq -r .state 2>/dev/null || true)"
    if [ "$state" = "VirtualMachineStateRunning" ]; then
      running=$((running + 1))
      ip="$(${cli} ip 2>/dev/null || echo "no lease yet")"
      menu+="${name} | sfimage=circle.fill sfcolor=#30d158"$'\n'
      menu+="--$ip · ${vm.info} | font=Menlo"$'\n'
      menu+="--SSH | bash=${cli} param1=ssh terminal=true"$'\n'
      menu+="--Konsole | bash=${cli} param1=log terminal=true"$'\n'
      menu+="--Stoppen | bash=${cli} param1=stop terminal=false refresh=true"$'\n'
    else
      menu+="${name} | sfimage=circle sfcolor=#8e8e93"$'\n'
      ${lib.optionalString vm.startable ''
      menu+="--Starten | bash=${cli} param1=start terminal=false refresh=true"$'\n'
    ''}
      ${lib.optionalString (!vm.startable) ''
      menu+="--startet nur für Builds | color=#8e8e93"$'\n'
    ''}
    fi
  '';

  plugin = pkgs.writeShellScript "vms.10s.sh" ''
    running=0
    menu=""
    ${lib.concatStrings (lib.mapAttrsToList vmSection cfg)}
    if [ "$running" -gt 0 ]; then
      echo "$running | sfimage=shippingbox.fill"
    else
      echo " | sfimage=shippingbox"
    fi
    echo "---"
    printf '%s' "$menu"
  '';
in {
  options.darwinVms = lib.mkOption {
    description = "vfkit VMs shown in the SwiftBar menu (set by mk-darwin-vm.nix).";
    default = {};
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        cli = lib.mkOption {
          type = lib.types.package;
          description = "The VM's CLI (start|stop|status|ip|ssh|log).";
        };
        info = lib.mkOption {
          type = lib.types.str;
          default = "";
          description = "Shown next to the IP, e.g. the configured CPUs and memory.";
        };
        startable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Offer a Start entry. Off for VMs that only run on demand.";
        };
      };
    });
  };

  config = lib.mkIf (cfg != {}) {
    # SwiftBar reads every executable in this directory as a plugin; the
    # 10s in the name is its refresh interval.
    xdg.configFile."swiftbar/vms.10s.sh".source = plugin;
    targets.darwin.defaults."com.ameba.SwiftBar".PluginDirectory = "${config.xdg.configHome}/swiftbar";
  };
}
