# On-demand aarch64-linux builder for the Mac, run by vfkit like the agent VM.
# Replaces nix-darwin's `nix.linux-builder`, whose qemu VM is a root
# LaunchDaemon that runs all the time. This one runs only for the length of a
# build: `linux-builder run <cmd>` starts it, points Nix at it, and stops it
# again (modules/apps/linux-builder-vm).
#
# Trusted, unlike the agent VM: the Mac imports whatever it builds. Nothing
# but the Mac's nix-daemon logs in.
{
  inputs,
  pkgs,
  ...
}: let
  user = "builder";
in {
  imports = [inputs.microvm.nixosModules.microvm];

  nixpkgs.hostPlatform = "aarch64-linux";
  system.stateVersion = "27.05";
  networking.hostName = "linux-builder-vm";

  microvm = {
    hypervisor = "vfkit";
    vmHostPackages = inputs.nixpkgs.legacyPackages.aarch64-darwin;
    # Only held while a build runs.
    vcpu = 8;
    mem = 8192;
    socket = "control.sock";
    interfaces = [
      {
        type = "user";
        id = "builder";
        mac = "02:00:00:a6:e0:02";
      }
    ];
    # Build results and fetched inputs persist between runs, so a rebuild
    # only builds what changed. Kept in check by min-free/max-free below.
    writableStoreOverlay = "/nix/.rw-store";
    volumes = [
      {
        image = "nix-store.img";
        # Not "nix-store": microvm.nix's erofs store disk carries that label
        # and the initrd mounts /nix/.ro-store by it.
        label = "nix-rw-store";
        mountPoint = "/nix/.rw-store";
        size = 80 * 1024;
      }
    ];
  };

  networking.useNetworkd = true;
  systemd.network.networks."10-uplink" = {
    matchConfig.Type = "ether";
    networkConfig.DHCP = "yes";
    # Lease recorded by MAC, where `linux-builder ip` looks it up.
    dhcpV4Config.ClientIdentifier = "mac";
  };

  users = {
    mutableUsers = false;
    allowNoPasswordLogin = true;
    users.${user} = {
      isNormalUser = true;
      uid = 1000;
      shell = pkgs.bash;
    };
  };

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    # The Mac's nix-daemon copies unsigned build inputs in as this user.
    trusted-users = [user];
    max-jobs = "auto";
    cores = 0;
    system-features = ["benchmark" "big-parallel" "nixos-test"];
    # Collect garbage during builds instead of on a timer: the VM is never
    # up long enough for one to fire.
    min-free = 10 * 1024 * 1024 * 1024;
    max-free = 30 * 1024 * 1024 * 1024;
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [user];
    };
    # Both keys come from the Mac (virtiofs share at /mnt/host): the client
    # key's public half, and the host key, so nix-daemon can pin it without a
    # known_hosts prompt. Copied out of the share because it shows the Mac's
    # uid, which sshd's StrictModes rejects.
    hostKeys = [
      {
        path = "/run/sshd-keys/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
    authorizedKeysFiles = ["/run/sshd-keys/%u"];
  };

  systemd.services.linux-builder-keys = {
    description = "Install the host-provided SSH keys";
    wantedBy = ["sshd.service"];
    before = ["sshd.service" "sshd-keygen.service"];
    unitConfig.RequiresMountsFor = "/mnt/host";
    serviceConfig.Type = "oneshot";
    script = ''
      install -d -m 0755 /run/sshd-keys
      install -m 0644 /mnt/host/authorized_keys /run/sshd-keys/${user}
      install -m 0600 /mnt/host/ssh_host_ed25519_key /run/sshd-keys/ssh_host_ed25519_key
      install -m 0644 /mnt/host/ssh_host_ed25519_key.pub /run/sshd-keys/ssh_host_ed25519_key.pub
    '';
  };
}
