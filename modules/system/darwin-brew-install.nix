# Install declared but missing Homebrew casks/formulae from Home-Manager, so a
# new app lands with the sudoless `hm-switch` instead of waiting for
# darwin-rebuild. Only ever adds: upgrades stay with brew-autoupdate, and
# removing undeclared packages stays with the rebuild's `cleanup`.
#
# Each package gets its own Brewfile cut from nix-darwin's `homebrew` options,
# so appdir, args and tap trust match what the rebuild would do.
#
# Never prompts for a password. Casks with a `pkg` or `installer` artifact and
# casks whose appdir is not writable are left to darwin-rebuild, with a
# warning. Anything else that still calls sudo fails on SUDO_ASKPASS.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.homebrew;

  brewfile = name: lines:
    pkgs.writeText "Brewfile-${lib.strings.sanitizeDerivationName name}"
    (lib.concatLines (lib.filter (l: l != null) lines));

  # kind, name, appdir, Brewfile - one package per line, tab-separated.
  entry = fields: lib.concatStringsSep "\t" fields;
  packages = pkgs.writeText "brew-declared-packages" (lib.concatLines (
    map (b: entry ["formula" b.name "-" "${brewfile b.name [b.brewfileLine]}"]) cfg.brews
    ++ map (c: let
      argAppdir =
        if c.args == null
        then null
        else c.args.appdir;
      appdir = lib.findFirst (d: d != null) "/Applications" [argAppdir cfg.caskArgs.appdir];
    in
      entry ["cask" c.name appdir "${brewfile c.name [cfg.caskArgs.brewfileLine c.brewfileLine]}"])
    cfg.casks
  ));

  script = pkgs.writeShellApplication {
    name = "brew-install-missing";
    runtimeInputs = with pkgs; [jq];
    text = ''
      dry_run=0
      [ "''${1:-}" = "--dry-run" ] && dry_run=1

      prefix=/opt/homebrew
      # brew needs the system git/curl; jq comes from runtimeInputs.
      export PATH="$PATH:$prefix/bin:/usr/bin:/bin:/usr/sbin:/sbin"
      export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
      # brew passes `sudo -A` when this is set, so sudo fails, never prompts.
      export SUDO_ASKPASS=/usr/bin/false

      warn() { echo "brewInstall: $*" >&2; }

      failed=0
      # fd 3, so brew cannot swallow the list through stdin.
      while IFS=$'\t' read -r kind name appdir file <&3; do
        # Plain directory checks: no brew start-up when nothing is missing.
        token="''${name##*/}"
        case "$kind" in
          cask) [ -d "$prefix/Caskroom/$token" ] && continue ;;
          formula) [ -d "$prefix/opt/$token" ] && continue ;;
        esac

        # Taps have not moved in a dry run, so brew may not know the name yet.
        if [ "$dry_run" -eq 1 ]; then
          echo "brewInstall: $kind $name is missing, would install it"
          continue
        fi

        if [ "$kind" = cask ]; then
          appdir="''${appdir/#\~/$HOME}"
          if [ -e "$appdir" ] && [ ! -w "$appdir" ]; then
            warn "$name goes to $appdir, which needs admin rights - run darwin-rebuild"
            continue
          fi
          # brew refuses to even read a third-party cask before it is trusted.
          # Same rule as `brew bundle`: full name, declared `trusted: true`.
          if [[ "$name" == */*/* ]] && grep -qF "trusted: true" "$file"; then
            brew trust --cask "$name" </dev/null || true
          fi
          if ! info="$(brew info --json=v2 --cask "$name" </dev/null)"; then
            warn "cannot read cask $name, skipping"
            failed=1
            continue
          fi
          if jq -e '[.casks[].artifacts[] | keys[]] | any(. == "pkg" or . == "installer")' <<< "$info" >/dev/null; then
            warn "$name ships an installer that needs admin rights - run darwin-rebuild"
            continue
          fi
        fi

        echo "brewInstall: installing $kind $name"
        if ! brew bundle install --no-upgrade --file="$file" </dev/null; then
          warn "installing $name failed"
          failed=1
        fi
      done 3< ${packages}

      exit "$failed"
    '';
  };
in {
  # Before unlinkBrewOpencode (modules/apps/opencode), which undoes the PATH
  # link a fresh opencode install creates. During darwin-rebuild `brew bundle`
  # has already run, so this finds nothing to do.
  # Non-fatal: a failed download must not abort the rest of the activation.
  home-manager.users.${config.hostSpec.username} = {lib, ...}: {
    home.activation.brewInstall = lib.hm.dag.entryBetween ["unlinkBrewOpencode"] ["brewTaps"] ''
      ${script}/bin/brew-install-missing ''${DRY_RUN:+--dry-run} \
        || warnEcho "brewInstall: not everything could be installed, see above"
    '';
  };
}
