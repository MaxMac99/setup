# Runs the agent sandbox VM (hosts/microvm/agent-vm) on this Mac as a
# Home-Manager LaunchAgent, so it is changed with the sudoless `hm-switch`.
# vfkit needs no root: Virtualization.framework VMs belong to the user.
#
# Needs the aarch64-linux builder (modules/system/darwin-linux-builder.nix):
# the guest is built on every change to its config.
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
  inherit (config.hostSpec) username;
  home = "/Users/${username}";
  stateDir = "${home}/.local/share/agent-vm";
  label = "org.nix-community.home.agent-vm";

  # The host-specific half of the guest: the share that carries the SSH key.
  vm = inputs.self.nixosConfigurations.agent-vm.extendModules {
    modules = [
      {
        microvm.shares = [
          {
            proto = "virtiofs";
            tag = "host";
            source = "${stateDir}/host";
            # Not /run/host: systemd reserves that for container managers, and
            # the share was silently never mounted there.
            mountPoint = "/mnt/host";
          }
        ];
      }
    ];
  };
  guest = vm.config;
  runner = guest.microvm.declaredRunner;
  guestUser = "agent";
  mac = (builtins.head guest.microvm.interfaces).mac;

  # /var/db/dhcpd_leases writes the MAC without leading zeros per octet.
  leaseMac = lib.concatMapStringsSep ":" (o: let
    s = lib.removePrefix "0" o;
  in
    if s == ""
    then "0"
    else s) (lib.splitString ":" mac);

  cli = pkgs.writeShellApplication {
    name = "agent-vm";
    runtimeInputs = [pkgs.curl pkgs.gawk];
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

      case "''${1:-status}" in
        start)
          launchctl kickstart "gui/$(id -u)/${label}"
          ;;
        stop)
          curl -fsS --unix-socket "$sock" -X POST -d '{"state": "Stop"}' http://localhost/vm/state
          ;;
        status)
          vm_state || { echo "stopped"; exit 1; }
          echo
          ;;
        ip)
          vm_ip || { echo "no DHCP lease for ${mac} yet" >&2; exit 1; }
          ;;
        ssh)
          shift
          ip="$(vm_ip)" || { echo "no DHCP lease for ${mac} yet" >&2; exit 1; }
          exec ssh -i "$key" -o IdentitiesOnly=yes -o HostKeyAlias=agent-vm \
            ${guestUser}@"$ip" "$@"
          ;;
        log)
          exec tail -f "$state_dir/console.log"
          ;;
        *)
          echo "usage: agent-vm start|stop|status|ip|ssh [cmd]|log" >&2
          exit 2
          ;;
      esac
    '';
  };
in {
  home-manager.users.${username} = {lib, ...}: {
    home.packages = [cli];

    # The dedicated key pair T3 Code and `agent-vm ssh` use. Only the public
    # half enters the VM, through the share above.
    home.activation.agentVmKey = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run mkdir -p ${lib.escapeShellArg "${stateDir}/host"}
      if [ ! -f ${lib.escapeShellArg "${stateDir}/id_ed25519"} ]; then
        run ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" -C "agent-vm" \
          -f ${lib.escapeShellArg "${stateDir}/id_ed25519"}
      fi
      run cp ${lib.escapeShellArg "${stateDir}/id_ed25519.pub"} \
        ${lib.escapeShellArg "${stateDir}/host/authorized_keys"}
    '';

    launchd.agents.agent-vm = {
      enable = true;
      config = {
        # vfkit puts the guest's serial console on stdio and switches stdin
        # to raw mode, which fails with "operation not supported by device"
        # on launchd's /dev/null. script(1) gives it a pty; the console still
        # lands in console.log.
        ProgramArguments = ["/usr/bin/script" "-q" "/dev/null" "${runner}/bin/microvm-run"];
        WorkingDirectory = stateDir;
        # Started only by `agent-vm start`, and never restarted by launchd: a
        # VM that fails to start would otherwise loop every 10 s.
        RunAtLoad = false;
        KeepAlive = false;
        StandardOutPath = "${stateDir}/console.log";
        StandardErrorPath = "${stateDir}/console.log";
      };
    };
  };
}
