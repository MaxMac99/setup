# Local aarch64-linux builder: a small NixOS VM that nix-darwin runs as a
# launchd daemon and registers as a remote builder. It builds the agent-vm
# (hosts/microvm/agent-vm), which aarch64-darwin can neither compile nor
# cross-compile.
#
# ⚠️ Deliberately the stock image. `nix.linux-builder.package` is only cached
# while `config` is left alone; any change to it rebuilds the builder image,
# which needs an aarch64-linux builder - the one being configured. Tune it
# (cores, memory, disk) in a follow-up, once this one is running.
#
# The daemon is KeepAlive. Virtualization.framework only backs guest memory
# that is actually touched, so an idle builder costs far less than its 3 GB.
{...}: {
  nix.linux-builder = {
    enable = true;
    # Fresh disk on every start: nothing builds up in the builder's own store.
    ephemeral = true;
  };
}
