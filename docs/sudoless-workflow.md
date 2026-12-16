# Arbeits-Mac ohne sudo – `hm-switch`

Wie man auf `kopf3-NB-26` (admin-by-request) Konfiguration ändert, Tools
hinzufügt und Updates holt, **ohne** `sudo darwin-rebuild`. Funktioniert
genauso auf dem privaten Mac. Hintergrund zu den Update-Spuren:
[update-runbook.md](update-runbook.md).

## Das Prinzip

Home-Manager (HM) ist in die `darwinConfigurations` eingebettet. Alles, was
unter `home-manager.users.maxvissing.*` steht, gehört dem User und lässt sich
als User aktivieren. `hm-switch` baut genau das HM-Aktivierungspaket, das auch
`darwin-rebuild` aktivieren würde, und startet es ohne sudo
(`modules/system/darwin-hm-switch.nix`).

```
Repo ändern ──► hm-switch ──► ~/.config, ~/Library/LaunchAgents, Nix-User-Profil
                 (kein sudo)
```

`hm-switch` und der echte Rebuild sind austauschbar und lassen sich in
beliebiger Reihenfolge abwechseln. Der Rebuild macht den HM-Teil einfach mit.

## Einmalig: ein Admin-Rebuild

`hm-switch` kommt selbst über die Konfiguration und existiert erst nach einem
Rebuild, der es enthält. Beim nächsten admin-by-request-Fenster also:

```bash
cd ~/projects/private/setup
git pull
sudo darwin-rebuild switch --flake .#kopf3-NB-26
```

Das zieht außerdem die `brew-autoupdate`-Agents von `/Library/LaunchAgents`
(root) nach `~/Library/LaunchAgents` um. Bis dahin können beide Versionen
existieren; der gemeinsame Lock verhindert parallele Läufe.

Bis zu diesem Rebuild geht derselbe Ablauf von Hand:

```bash
$(nix build --no-link --print-out-paths \
  .#darwinConfigurations.kopf3-NB-26.config.home-manager.users.maxvissing.home.activationPackage)/activate \
  --driver-version 1
```

## Der Grundablauf

```bash
cd ~/projects/private/setup     # oder ein Worktree, dann: hm-switch --flake .
# … Datei ändern …
hm-switch --dry-run             # optional: zeigt, was passieren würde
hm-switch
```

- Baut `kopf3-NB-26` aus `~/projects/private/setup`. Anderen Pfad mit
  `--flake <pfad>` oder `HM_SWITCH_FLAKE`, anderen Host mit `--host`.
- Ohne neue Pakete dauert es etwa 15–20 Sekunden, fast nur Auswertung.
- ⚠️ **Flakes sehen nur Dateien, die Git kennt.** Eine neue Datei vorher mit
  `git add -N <datei>` anmelden, sonst meldet `nix` sie als fehlend.
- Committen ist für `hm-switch` nicht nötig, ein dirty tree reicht. Damit die
  Änderung beim nächsten Rebuild nicht verschwindet, gehört sie trotzdem
  irgendwann committet.
- `--dry-run` ist nicht vollständig nebenwirkungsfrei: Einige Aktivierungs-
  schritte (bat-Cache, RustRover-Stdlib-Cache) laufen trotzdem. Sie schreiben
  nur Caches.

**Zurückrollen:** Es gibt keine eigenen HM-Generationen (die hängen an den
System-Generationen). Stattdessen die Änderung im Repo zurücknehmen
(`git revert` / `git checkout <commit> -- <datei>`) und erneut `hm-switch`.

## Rezepte

### zsh-Konfiguration ändern

| Was | Wo |
|---|---|
| Aliase, Optionen, Funktionen, oh-my-zsh (beide Macs) | `modules/profiles/core-user/zsh.nix` |
| Nur Arbeits-Mac (z. B. Env-Variablen aus sops) | `modules/profiles/work.nix` |
| Nur dieser Host | `hosts/darwin/kopf3-NB-26/default.nix`, z. B. `home-manager.users.maxvissing.programs.zsh.initContent = lib.mkAfter ''…'';` |

```bash
hm-switch && exec zsh
```

`exec zsh` lädt die neue `.zshrc` in der laufenden Shell. **Neue
`home.sessionVariables`** greifen erst in einem *neuen Terminal-Fenster*: HM
setzt ein Guard-Flag, damit die Variablen pro Session nur einmal geladen
werden, und `exec zsh` erbt dieses Flag.

Zum schnellen Ausprobieren erst direkt in der Shell testen (`alias x=…`,
Funktion einfügen) und das Ergebnis dann nach Nix übertragen. Die Dateien
unter `~/.config/zsh` sind schreibgeschützte Symlinks in den Store; dort
editieren geht nicht.

### opencode-Konfiguration ändern

Was opencode und Claude Code teilen, liegt harness-neutral in
`modules/data/agents/`; nur opencode-Eigenes in `modules/apps/opencode/`:

| Was | Wo |
|---|---|
| Skills (beide Profile) | `modules/data/agents/skills/<name>/SKILL.md` |
| Subagents | `modules/data/agents/subagents/` (`description`, `read-only: true`) |
| Skills nur für Arbeits- bzw. Privat-Repos | `modules/data/agents/profiles/{work,personal}/skills/` |
| Globale Regeln (`AGENTS.md`/`CLAUDE.md`) | `modules/data/agents/context.md` |
| `opencode.json`-Einstellungen, Permissions, LSP | `modules/apps/opencode/core.nix` → `settings` |
| Commands, Primary-Agent `milestone` | `modules/apps/opencode/commands/`, `profiles/*/commands/`, `milestone-agent.md` |

Dann `hm-switch` und die opencode-Session neu starten. Neue Dateien, z. B.
ein neuer Skill, brauchen vorher `git add -N`.

`profiles/*` werden direkt aus dem Store referenziert (`OPENCODE_CONFIG_DIR`).
Auch dort wirkt eine Änderung erst nach `hm-switch`.

Zum Experimentieren ohne Switch das **Projekt-Verzeichnis `.opencode/`** im
jeweiligen Repo nutzen (`.opencode/opencode.json`, `.opencode/agent/`,
`.opencode/command/`). Es hat Vorrang vor der globalen Konfiguration. Was
sich bewährt, wandert danach nach `modules/apps/opencode/`. `OPENCODE_CONFIG`
von Hand zu setzen bringt nichts: Der Wrapper überschreibt es pro
Verzeichnis.

### Neues CLI-Tool

**Nur mal kurz benutzen** – keine Konfiguration, kein Switch:

```bash
nix shell nixpkgs#httpie      # Tool in einer temporären Shell
nix run nixpkgs#cowsay -- hi  # einmal ausführen
```

**Dauerhaft:** in `home.packages` eintragen, dann `hm-switch`.

| Für | Wo |
|---|---|
| beide Macs | passendes Profil, z. B. `modules/profiles/development.nix` |
| nur Arbeits-Mac | `hosts/darwin/kopf3-NB-26/default.nix` → `home-manager.users.maxvissing.home.packages` |

Paketnamen findet `nix search nixpkgs <name>`. Danach liegt das Tool sofort
im `PATH` des User-Profils, auch in der laufenden Shell (ggf. `rehash`).

⚠️ **Nicht** `environment.systemPackages` benutzen: Das ist System-Ebene und
braucht den Rebuild.

### Neue GUI-App

Die Reihenfolge ist zugleich die Empfehlung:

1. **Gibt es die App in nixpkgs mit macOS-Build?** Dann wie ein CLI-Tool in
   `home.packages` (Beispiel: `modules/apps/zoom.nix`), Muster: eigene Datei
   `modules/apps/<app>.nix`, im Host importiert. Nach `hm-switch` liegt sie
   unter `~/Applications/Home Manager Apps/`, komplett ohne sudo. Updates
   kommen über Renovate (nixpkgs-Bump) + `hm-switch`.

2. **Nur als Homebrew-Cask?** Deklarieren, dann `hm-switch`:

   ```nix
   # modules/apps/<app>.nix
   {homebrew.casks = ["<app>"];}
   ```

   ```bash
   hm-switch
   ```

   Der Schritt `brewInstall` (`modules/system/darwin-brew-install.nix`)
   installiert jeden deklarierten, aber fehlenden Cask. Er fragt nie nach
   einem Passwort: Was Admin-Rechte braucht, überspringt er mit Hinweis.
   Entfernt wird nichts: Ein nicht mehr deklarierter Cask verschwindet erst
   beim Rebuild (`homebrew.onActivation.cleanup = "uninstall"`).
   ⚠️ **Kein `brew install` von Hand.** Installationen laufen immer über
   dieses Repo.

   Grenzen:
   - Casks mit `pkg`- oder `installer`-Artefakt (Treiber, Systemerweiterungen,
     Hersteller-Installer) bleiben beim Rebuild.
   - Auf `kopf3-NB-26` landen Casks in `~/Applications`
     (`homebrew.caskArgs.appdir`, für Handinstallationen
     `HOMEBREW_CASK_OPTS`), damit die eingebauten Updater ohne Passwort
     laufen. Ausnahmen, die nur aus `/Applications` laufen (1Password,
     Docker Desktop, Tunnelblick), pinnen `args.appdir` im eigenen Modul.
     Auch sie installiert dort nur der Rebuild. Auf dem privaten Mac bleibt alles in `/Applications`.

3. **Weder noch** (DMG, App Store): von Hand installieren. Das ist dann
   bewusst nicht deklarativ.

Formeln funktionieren genauso wie Casks: in `homebrew.brews` deklarieren,
dann `hm-switch`.

### Updates holen

| Was | Ohne sudo | Braucht Rebuild |
|---|---|---|
| Nix-Pakete in `home.packages` | `git pull && hm-switch` nach dem Renovate-Merge | – |
| Brew-Casks/-Formeln, deren neue Version der Tap schon kennt | automatisch (LaunchAgent Di/Do) oder `brew upgrade` | – |
| Brew-Versionen, die erst ein neuer Tap-Stand bringt | `git pull && hm-switch`: biegt die Taps um und startet bei Änderung direkt `brew-autoupdate` | nur wenn der neue Tap-Stand ein neueres brew braucht (brew selbst biegt nur der Rebuild um) |
| Apps mit eigenem Updater (Spur 1) | die App selbst | – |
| `environment.systemPackages` (git, vim, curl, rsync) | – | ja |

Für das Nix-Update ohne Renovate:

```bash
nix flake update nixpkgs && hm-switch   # danach flake.lock committen
```

### macOS-Einstellungen

Reine User-Einstellungen gehören in
`home-manager.users.maxvissing.targets.darwin.defaults.<domain>` und gehen
dann per `hm-switch`. Die Locale-/Format-Einstellungen in
`modules/system/darwin.nix` liegen bereits dort. Manche Einstellungen
greifen erst nach erneutem Anmelden.

Dock, Finder, Trackpad und die übrigen Einstellungen stehen noch in
`system.defaults` und brauchen den Rebuild.

## Was weiterhin den Admin-Rebuild braucht

- `system.defaults`, `power`, `networking`, `security.pam`
- `environment.systemPackages`, alles unter `/etc`, nix-daemon-Settings
  (`nix.settings`, Caches, `trusted-users`)
- nix-darwin `launchd.daemons` / `launchd.user.agents`
- Homebrew: brew selbst (`Library/Homebrew`, `bin/brew`), Entfernen nicht
  deklarierter Pakete, Casks mit Installer oder Ziel `/Applications`
  (Arbeits-Mac), App-Store-Apps. Taps und fehlende Casks/Formeln erledigt
  `hm-switch` (`brewTaps`, `brewInstall`).

**Faustregel:** Steht es unter `home-manager.users.…`, reicht `hm-switch`
(Ausnahme: `homebrew.casks`/`brews`, siehe oben).
Steht es auf oberster Ebene eines Moduls, braucht es den Rebuild.

## Wenn etwas hakt

- **`Existing file '…' is in the way`**: Eine Datei, die HM verwalten will,
  existiert schon als echte Datei. Prüfen, sichern, löschen, dann erneut
  `hm-switch`.
- **`error: path '…' does not exist`** bzw. eine fehlende Datei: Die Datei
  ist Git noch nicht bekannt → `git add -N`.
- **`Oops, Nix failed to install your new Home Manager profile`**: Ein von
  Hand per `nix profile install` installiertes Paket kollidiert.
  `nix profile list`, das Paket entfernen, erneut `hm-switch`.
- **Änderung „wirkt nicht“**: neue Shell bzw. neues Terminal (Session-
  Variablen), App neu starten, oder es ist eine System-Option (siehe oben).
- **`hm-switch: command not found`**: Der einmalige Admin-Rebuild fehlt
  noch → Handbefehl aus „Einmalig“ verwenden.
