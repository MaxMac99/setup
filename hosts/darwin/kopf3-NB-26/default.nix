{
  lib,
  pkgs,
  ...
}: {
  nixpkgs.hostPlatform = "aarch64-darwin";

  hostSpec = {
    username = "maxvissing";
    hostName = "kopf3-NB-26";
  };

  imports = map lib.custom.relativeToRoot [
    # User profiles
    "modules/profiles/core-user"
    "modules/profiles/development.nix"
    "modules/profiles/fonts.nix"
    "modules/profiles/gcloud.nix"
    "modules/profiles/full-nvim.nix"
    "modules/profiles/darwin-nvim.nix"
    "modules/profiles/work.nix"
    "modules/profiles/cloud-sessions"
    "modules/profiles/projects.nix"
    # Applications
    "modules/apps/google-chrome.nix"
    "modules/apps/intellij"
    "modules/apps/rust-rover.nix"
    "modules/apps/ghostty.nix"
    "modules/apps/affinity.nix"
    "modules/apps/tunnelblick.nix"
    "modules/apps/tailscale.nix"
    "modules/apps/1password.nix"
    "modules/apps/bambu-studio.nix"
    "modules/apps/autodesk-fusion.nix"
    "modules/apps/zen.nix"
    "modules/apps/docker-desktop.nix"
    "modules/apps/insomnia.nix"
    "modules/apps/k9s.nix"
    "modules/apps/opencode"
    "modules/apps/claude-code"
    "modules/apps/t3code.nix"
    "modules/apps/orca.nix"
    "modules/apps/agent-vm"
    "modules/apps/linux-builder-vm"
    "modules/apps/swiftbar.nix"
    "modules/apps/herdr"
    "modules/apps/xcode.nix"
  ];

  home-manager.users.maxvissing.home.packages = [pkgs.copier];

  # Casks install into ~/Applications here: the user is not in `admin` on this
  # Mac, and /Applications is root:admin 775, so every in-app updater that
  # swaps its bundle in place asked for an admin password. Casks that only run
  # from /Applications pin `args.appdir` back in their own module.
  homebrew.caskArgs.appdir = "~/Applications";
  # Same default for a manual `brew install --cask` between rebuilds
  # (docs/sudoless-workflow.md). The Brewfile run at rebuild is unaffected:
  # it does not inherit the user's session environment.
  home-manager.users.maxvissing.home.sessionVariables.HOMEBREW_CASK_OPTS = "--appdir=~/Applications";

  # Maven's forked test JVM (surefire's ForkedBooter) registers as a Dock app
  # and steals focus as soon as a test touches AWT, with no window to show.
  # UIElement keeps every JVM a background process while AWT still works.
  # launchd covers IntelliJ and other GUI-launched builds (after re-login);
  # the session variable covers shells that are already open.
  launchd.user.envVariables.JAVA_TOOL_OPTIONS = "-Dapple.awt.UIElement=true";
  home-manager.users.maxvissing.home.sessionVariables.JAVA_TOOL_OPTIONS = "-Dapple.awt.UIElement=true";

  # T3 Code is reached remotely over Tailscale, and a sleeping Mac takes both
  # down. Locking turns the display off, and the macOS default then sleeps the
  # machine within minutes. Keep it awake on the charger only (`-c`); battery
  # keeps its normal sleep. `power.sleep.computer` is not used because its
  # `systemsetup` call applies to every power source. A closed lid without an
  # external display still sleeps - that is hardware, not this setting.
  system.activationScripts.postActivation.text = lib.mkAfter ''
    echo "keeping kopf3 awake on AC power..." >&2
    /usr/bin/pmset -c sleep 0
  '';

  # Work Mac: fixed Homebrew update slots Tue + Thu 10:00 (launchd runs a
  # missed slot on next wake), plus a login catch-up guarded by the same
  # 3-day minimum interval as the private Mac - protects against double runs.
  brewAutoupdate = {
    enable = true;
    catchup = {
      enable = true;
      minDays = 3;
    };
    calendar = [
      {
        Weekday = 2; # Tuesday
        Hour = 10;
        Minute = 0;
      }
      {
        Weekday = 4; # Thursday
        Hour = 10;
        Minute = 0;
      }
    ];
  };

  # ~/.ssh/config is managed outside nix here, so home-manager must not generate
  # it (this also drops the blocks from projects.nix). The username is spelled
  # out because a `config.hostSpec.username` attr name would recurse into the
  # hostSpec defined above.
  home-manager.users.maxvissing.programs.ssh.enable = lib.mkForce false;
}
