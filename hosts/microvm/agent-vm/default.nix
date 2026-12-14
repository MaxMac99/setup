# Sandbox VM for coding agents, run on the Mac by vfkit (Apple's
# Virtualization.framework) through microvm.nix. T3 Code connects to it over
# SSH and runs its agents inside; the VM is the isolation boundary, not the
# agent's own sandbox.
#
# Host-specific parts (state directory, the share carrying the SSH key) are
# added by the Mac side with extendModules - see modules/apps/agent-vm.
#
# Layout:
#   - root and /nix/store: rebuilt from this config on every start (erofs
#     store disk, tmpfs root). Anything installed by hand is gone on restart.
#   - /persist (persist.img): the agent user's home - repos, logins, caches.
#   - /nix/.rw-store (nix-store.img): writable overlay so `nix develop` and
#     direnv work inside.
#
# ⚠️ Egress is still open NAT. The host-side secret proxy is the next step;
# until then, do not put real credentials into this VM.
{
  inputs,
  pkgs,
  ...
}: let
  user = "agent";
in {
  imports = [inputs.microvm.nixosModules.microvm];

  nixpkgs = {
    hostPlatform = "aarch64-linux";
    config.allowUnfree = true; # claude-code
  };

  system.stateVersion = "27.05";
  networking.hostName = "agent-vm";

  microvm = {
    hypervisor = "vfkit";
    vmHostPackages = inputs.nixpkgs.legacyPackages.aarch64-darwin;
    vcpu = 4;
    mem = 4096;
    # vfkit's REST endpoint; relative to the runner's working directory.
    socket = "control.sock";
    # vfkit only does NAT. The Mac reaches the guest on its vmnet address
    # (DHCP, looked up by this MAC in /var/db/dhcpd_leases).
    interfaces = [
      {
        type = "user";
        id = "agent-vm";
        mac = "02:00:00:a6:e0:01";
      }
    ];
    writableStoreOverlay = "/nix/.rw-store";
    volumes = [
      {
        image = "persist.img";
        label = "persist";
        mountPoint = "/persist";
        size = 40 * 1024;
      }
      {
        image = "nix-store.img";
        # ⚠️ Not "nix-store": that is the label of microvm.nix's own erofs
        # store disk, and the initrd mounts /nix/.ro-store by it. With both
        # labelled the same, it mounted this volume there and dropped into
        # emergency mode.
        label = "nix-rw-store";
        mountPoint = "/nix/.rw-store";
        size = 40 * 1024;
      }
    ];
  };

  fileSystems."/persist".neededForBoot = true;

  networking.useNetworkd = true;
  systemd.network.networks."10-uplink" = {
    matchConfig.Type = "ether";
    networkConfig.DHCP = "yes";
    # networkd sends a DUID by default, and macOS then records that instead
    # of the MAC in /var/db/dhcpd_leases, where `agent-vm ip` looks it up.
    dhcpV4Config.ClientIdentifier = "mac";
  };

  users = {
    mutableUsers = false;
    # No password and not in wheel: the agent cannot become root. Changes to
    # the VM come from this file, not from inside - a lost VM is rebuilt, so
    # being locked out of root is the point, not a risk.
    allowNoPasswordLogin = true;
    users.${user} = {
      isNormalUser = true;
      uid = 1000;
      home = "/persist/home";
      createHome = true;
      shell = pkgs.bash;
    };
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [user];
    };
    # Persisted, so the host key survives restarts and known_hosts stays valid.
    hostKeys = [
      {
        path = "/persist/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
    # The Mac generates a dedicated key pair and hands the public half in via
    # a virtiofs share at /mnt/host (modules/apps/agent-vm), so no key is
    # baked into this config. Copied rather than read in place: the share
    # shows the Mac's uid, which sshd's StrictModes rejects.
    authorizedKeysFiles = ["/run/sshd-keys/%u"];
  };

  systemd.services.agent-vm-authorized-keys = {
    description = "Install the host-provided SSH key for ${user}";
    wantedBy = ["sshd.service"];
    before = ["sshd.service"];
    unitConfig.RequiresMountsFor = "/mnt/host";
    serviceConfig.Type = "oneshot";
    script = ''
      install -d -m 0755 /run/sshd-keys
      install -m 0644 /mnt/host/authorized_keys /run/sshd-keys/${user}
    '';
  };

  # T3 Code installs its server over SSH as a prebuilt Node bundle, which
  # expects a regular Linux loader and libatomic.
  programs.nix-ld = {
    enable = true;
    libraries = [pkgs.stdenv.cc.cc.lib];
  };

  nix.settings.experimental-features = ["nix-command" "flakes"];

  environment.systemPackages = with pkgs; [
    claude-code
    codex
    direnv
    gh
    git
    jq
    nix-direnv
    nodejs_24
    ripgrep
  ];
}
