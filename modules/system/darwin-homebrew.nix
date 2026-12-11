# Homebrew infrastructure + shared hardware casks - included on every darwin host via flake.nix
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  # Byte-for-byte nix-homebrew's own `taps-env` (modules/default.nix,
  # setupTaps with mutableTaps = false), so both activations point Taps at
  # the same store path. nix-homebrew keeps it in a let; it is not exposed.
  inherit (config.nix-homebrew) taps;
  tapsEnv = pkgs.runCommandLocal "taps-env" {} (''
      mkdir -p "$out"
    ''
    + lib.concatMapStrings (path: let
      namespace = builtins.head (lib.splitString "/" path);
      target = taps.${path};
    in ''
      mkdir -p "$out/${namespace}"
      cp -RH "${target}" "$out/${path}"
    '') (builtins.attrNames taps));

  libraries = lib.mapAttrsToList (_: p: p.library) (lib.filterAttrs (_: p: p.enable) config.nix-homebrew.prefixes);
in {
  # Re-point the store-pinned taps from Home-Manager, so a tap bump (Renovate)
  # lands with the sudoless `hm-switch` instead of waiting for darwin-rebuild.
  # Works because nix-homebrew leaves each <prefix>/Library owned by the user;
  # root's activation replaces the link again on the next rebuild, which is
  # fine - it points at the same path. Sets `brewTapsChanged` for the upgrade
  # step in darwin-brew-update.nix (all HM entries run in one shell).
  # ⚠️ Only the taps move. brew itself (Library/Homebrew, bin/brew) is still
  # re-pointed by the rebuild alone, so a tap that needs a newer brew than
  # the installed one fails until then.
  home-manager.users.${config.hostSpec.username} = {lib, ...}: {
    home.activation.brewTaps = lib.hm.dag.entryAfter ["writeBoundary"] ''
      brewTapsChanged=
      for library in ${lib.escapeShellArgs libraries}; do
        if [ ! -w "$library" ] || [ ! -L "$library/Taps" ]; then
          warnEcho "brewTaps: $library/Taps not a user-writable symlink, skipping (needs darwin-rebuild)"
          continue
        fi
        if [ "$(readlink "$library/Taps")" != ${tapsEnv} ]; then
          run /bin/ln -shf ${tapsEnv} "$library/Taps"
          brewTapsChanged=1
        fi
      done
    '';
  };

  nix-homebrew = {
    user = config.hostSpec.username;
    enable = true;
    enableRosetta = true;
    taps = {
      "homebrew/homebrew-core" = inputs.homebrew-core;
      "homebrew/homebrew-cask" = inputs.homebrew-cask;
      "homebrew/homebrew-bundle" = inputs.homebrew-bundle;
    };
    mutableTaps = false;
    autoMigrate = false;
  };

  homebrew = {
    enable = true;
    taps = builtins.attrNames config.nix-homebrew.taps;
    onActivation = {
      # Taps are store-pinned (mutableTaps = false), so `brew update` has
      # nothing to move - new versions arrive via Renovate bumping the tap
      # inputs, then land with the next darwin-rebuild.
      autoUpdate = false;
      cleanup = "uninstall";
      # ⚠️ Deliberately NOT upgrade = true: activation runs `brew upgrade`
      # during darwin-rebuild, and .pkg casks (macfuse, displaylink) then
      # demand a sudo prompt mid-rebuild. Upgrades run from the user-owned
      # LaunchAgent instead (modules/system/darwin-brew-update.nix), which
      # skips casks with auto_updates - the pkg casks among them wait for
      # their bundle reinstall at the next rebuild, as before.
      upgrade = false;
    };
    casks = [
      # Tracks brew, not nixpkgs: updates via the brew-autoupdate LaunchAgent
      # rather than flake bumps. ⚠️ A cask, not a formula - homebrew-core has
      # no `claude-code`, so `brews` fails the whole brew bundle. The cask
      # links the binary to /opt/homebrew/bin/claude.
      "claude-code"

      # Shared hardware/driver casks that every Mac needs
      "displaylink"
      "elgato-stream-deck"
      "focusrite-control"
      "macfuse"
      "logi-options+"
      "logitune"
    ];
  };
}
