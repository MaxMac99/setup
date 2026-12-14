# Runs the agent sandbox VM (hosts/microvm/agent-vm) on this Mac; the wiring
# is ../microvm/mk-darwin-vm.nix.
#
#   agent-vm start | stop | status | ip | ssh [cmd] | log
#
# The VM is not started at login: it holds up to 4 GB. `agent-vm start`
# brings it up; it stays down after a stop or a crash.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  vm = import ../microvm/mk-darwin-vm.nix {inherit inputs lib pkgs;} {
    name = "agent-vm";
    inherit (config.hostSpec) username;
    guestUser = "agent";
  };
in {
  home-manager.users.${config.hostSpec.username} = vm.hm;
}
