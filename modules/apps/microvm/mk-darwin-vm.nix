# Wires a microvm.nix guest (vfkit) into a Mac as a Home-Manager LaunchAgent
# plus a small CLI. Shared by agent-vm and linux-builder-vm. vfkit needs no
# root: Virtualization.framework VMs belong to the user, so everything here
# changes with the sudoless `hm-switch`.
#
# Returns { cli, runner, stateDir, guest, hm }, where `hm` is a Home-Manager
# module.
{
  inputs,
  lib,
  pkgs,
}: {
  # Name of the VM: nixosConfiguration, LaunchAgent, CLI and state directory.
  name,
  username,
  # Guest user `<name> ssh` logs in as.
  guestUser,
  # Also generate the guest's SSH host key on the Mac and hand it in with the
  # client key, so the Mac knows it up front (needed where nothing may prompt,
  # like nix-daemon's builder connection).
  hostKeyFromMac ? false,
  # Extra shell for the CLI's `case`, before the usage fallback.
  extraCommands ? "",
  # Offer "Start" in the menu bar. Off for VMs that only run on demand.
  startable ? true,
}: let
  home = "/Users/${username}";
  stateDir = "${home}/.local/share/${name}";
  label = "org.nix-community.home.${name}";

  # The host-specific half of the guest: the share carrying the SSH keys.
  guest =
    (inputs.self.nixosConfigurations.${name}.extendModules {
      modules = [
        {
          microvm.shares = [
            {
              proto = "virtiofs";
              tag = "host";
              source = "${stateDir}/host";
              # Not /run/host: systemd reserves that for container managers,
              # and the share was silently never mounted there.
              mountPoint = "/mnt/host";
            }
          ];
        }
      ];
    }).config;
  runner = guest.microvm.declaredRunner;
  mac = (builtins.head guest.microvm.interfaces).mac;

  # /var/db/dhcpd_leases writes the MAC without leading zeros per octet.
  leaseMac = lib.concatMapStringsSep ":" (o: let
    s = lib.removePrefix "0" o;
  in
    if s == ""
    then "0"
    else s) (lib.splitString ":" mac);

  cli = pkgs.writeShellApplication {
    inherit name;
    runtimeInputs = [pkgs.curl pkgs.gawk pkgs.coreutils];
    text = ''
      state_dir=${lib.escapeShellArg stateDir}
      sock="$state_dir/control.sock"
      key="$state_dir/id_ed25519"

      # Newest lease first; stale ones for the same MAC follow it.
      vm_ip() {
        awk -v mac=${lib.escapeShellArg leaseMac} '
          /ip_address=/ { ip = substr($0, index($0, "=") + 1) }
          /hw_address=/ { hw = substr($0, index($0, ",") + 1); if (hw == mac && found == "") found = ip }
          END { if (found != "") print found; else exit 1 }
        ' /var/db/dhcpd_leases 2>/dev/null
      }

      vm_state() {
        curl -fsS --unix-socket "$sock" http://localhost/vm/state 2>/dev/null
      }

      vm_ssh() {
        ip="$(vm_ip)" || { echo "${name}: no DHCP lease for ${mac} yet" >&2; return 1; }
        ssh -i "$key" -o IdentitiesOnly=yes -o HostKeyAlias=${name} \
          ${guestUser}@"$ip" "$@"
      }

      vm_start() {
        launchctl kickstart "gui/$(id -u)/${label}"
      }

      vm_stop() {
        curl -fsS --unix-socket "$sock" -X POST -d '{"state": "Stop"}' http://localhost/vm/state >/dev/null
      }

      # Until sshd answers; a fresh boot takes 10-20 s.
      vm_wait() {
        for _ in $(seq 1 60); do
          if vm_ssh -o BatchMode=yes -o ConnectTimeout=2 \
              -o StrictHostKeyChecking=accept-new true 2>/dev/null; then
            return 0
          fi
          sleep 2
        done
        echo "${name}: no SSH after 120 s - see $state_dir/console.log" >&2
        return 1
      }

      case "''${1:-status}" in
        start) vm_start ;;
        stop) vm_stop ;;
        status)
          vm_state || { echo "stopped"; exit 1; }
          echo
          ;;
        ip)
          vm_ip || { echo "${name}: no DHCP lease for ${mac} yet" >&2; exit 1; }
          ;;
        ssh)
          shift
          vm_ssh "$@"
          ;;
        log) exec tail -f "$state_dir/console.log" ;;
        ${extraCommands}
        *)
          echo "usage: ${name} start|stop|status|ip|ssh [cmd]|log" >&2
          exit 2
          ;;
      esac
    '';
  };

  hm = {lib, ...}: {
    imports = [./menubar.nix];
    home.packages = [cli];
    # Configured, not measured: the guest's memory is charged to a
    # Virtualization XPC process, so vfkit's own RSS says nothing.
    darwinVms.${name} = {
      inherit cli startable;
      info = "${toString guest.microvm.vcpu} CPU · ${toString (guest.microvm.mem / 1024)} GB";
    };

    # The dedicated client key pair. Only the public half enters the VM,
    # through the share above - plus, with hostKeyFromMac, the guest's host
    # key pair.
    home.activation."${name}Keys" = lib.hm.dag.entryAfter ["writeBoundary"] (''
        run mkdir -p ${lib.escapeShellArg "${stateDir}/host"}
        if [ ! -f ${lib.escapeShellArg "${stateDir}/id_ed25519"} ]; then
          run ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" -C ${name} \
            -f ${lib.escapeShellArg "${stateDir}/id_ed25519"}
        fi
        run cp ${lib.escapeShellArg "${stateDir}/id_ed25519.pub"} \
          ${lib.escapeShellArg "${stateDir}/host/authorized_keys"}
      ''
      + lib.optionalString hostKeyFromMac ''
        if [ ! -f ${lib.escapeShellArg "${stateDir}/host/ssh_host_ed25519_key"} ]; then
          run ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" -C ${name} \
            -f ${lib.escapeShellArg "${stateDir}/host/ssh_host_ed25519_key"}
        fi
      '');

    launchd.agents.${name} = {
      enable = true;
      config = {
        # vfkit puts the guest's serial console on stdio and switches stdin
        # to raw mode, which fails with "operation not supported by device"
        # on launchd's /dev/null. script(1) gives it a pty; the console still
        # lands in console.log.
        ProgramArguments = ["/usr/bin/script" "-q" "/dev/null" "${runner}/bin/microvm-run"];
        WorkingDirectory = stateDir;
        # Started only on demand, and never restarted by launchd: a VM that
        # fails to start would otherwise loop every 10 s.
        RunAtLoad = false;
        KeepAlive = false;
        StandardOutPath = "${stateDir}/console.log";
        StandardErrorPath = "${stateDir}/console.log";
      };
    };
  };
in {
  inherit cli runner stateDir guest hm;
}
