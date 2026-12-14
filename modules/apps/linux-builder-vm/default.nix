# On-demand aarch64-linux builder (hosts/microvm/linux-builder-vm). Nothing
# runs until a build needs it:
#
#   linux-builder-vm run <cmd...>     e.g. `linux-builder-vm run hm-switch`
#
# starts the VM (unless it is already up), runs <cmd> with Nix pointed at it
# through NIX_CONFIG, and stops it again - also on failure or Ctrl-C. Works
# without sudo: the user is a trusted Nix user, so nix-daemon accepts the
# `builders` setting from the client.
#
# Plus the usual start | stop | status | ip | ssh | log.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  name = "linux-builder-vm";
  vm = import ../microvm/mk-darwin-vm.nix {inherit inputs lib pkgs;} {
    inherit name;
    inherit (config.hostSpec) username;
    guestUser = "builder";
    hostKeyFromMac = true;
    startable = false;
    extraCommands = ''
      run)
        shift
        [ "$#" -gt 0 ] || { echo "usage: ${name} run <cmd...>" >&2; exit 2; }
        # Stop it afterwards only if this run started it.
        if ! vm_state >/dev/null; then
          vm_start
          trap 'vm_stop || true' EXIT
        fi
        vm_wait
        ip="$(vm_ip)"
        host_key="$(base64 < "$state_dir/host/ssh_host_ed25519_key.pub" | tr -d '\n')"
        # builder URI, systems, key, max-jobs, speed, features, mandatory, host key
        builders="ssh-ng://builder@$ip aarch64-linux $key ${toString vm.guest.microvm.vcpu} 1 benchmark,big-parallel,nixos-test - $host_key"
        export NIX_CONFIG="builders = $builders
      builders-use-substitutes = true''${NIX_CONFIG:+
      $NIX_CONFIG}"
        "$@"
        ;;
    '';
  };
in {
  home-manager.users.${config.hostSpec.username} = vm.hm;
}
