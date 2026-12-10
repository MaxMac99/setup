- Status: waiting-merge
- Progress: 9/11 · next: 2.2.3 Auf maxdata ausrollen
- Until: all
- Repos: MaxMac99/homelab-k8s, MaxMac99/setup
- Mode: Project

# Homelab-Observability

## Summary

- Logs von allen Hosts 30 Tage statt 7, auch von winkel-pi, das heute gar nichts liefert
- Ein Grafana-Dashboard zeigt die Mesh-Latenz beider Sites und liegt als Code im Repo
- Alarm aufs Handy, wenn ein Host vom Mesh fällt oder maxdata auf den DNS-Fallback wechselt
- Zwei Repos: `homelab-k8s` (Loki, Grafana, Alarme) und `setup` (Alloy auf den Hosts)

## Out of scope

- photonic auf eine neue Rust-Version (separat)
- Alarme für einzelne Pods

## Design

**Was sich ändert**

```mermaid
flowchart LR
    subgraph setup["setup (NixOS)"]
        A1["Alloy maxdata"]
        A2["Alloy winkel-pi<br/>Ziel korrigiert"]
        A3["Alloy brink-server"]
        R["resolved-Fallback-Metrik<br/>maxdata"]
    end
    subgraph k8s["homelab-k8s (Pulumi)"]
        L["Loki<br/>30 Tage"]
        G["Grafana<br/>Dashboard als Code"]
        AR["Alert-Regeln"]
    end
    A1 & A2 & A3 -->|lokiVIP| L
    R --> L
    L --> G
    L --> AR -->|ntfy| N(["dein Handy"])

    classDef new fill:#d3f9d8,stroke:#2b8a3e,color:#1b4332
    classDef changed fill:#ffe8cc,stroke:#e8590c,color:#5c2b00
    classDef same fill:#f1f3f5,stroke:#adb5bd,color:#495057
    class G,AR,R new
    class L,A2 changed
    class A1,A3,N same
```

- 🟢 neu · 🟠 geändert · ⚪ bleibt
- Alle Hosts schicken über `lokiVIP`, es gibt keinen zweiten Log-Pfad
- Die Fallback-Metrik gibt es nur auf maxdata: Nur dort fehlt heute jedes Signal

**Wie ein DNS-Alarm entsteht**

```mermaid
sequenceDiagram
    participant R as resolved (maxdata)
    participant A as Alloy
    participant L as Loki
    participant G as Grafana
    participant N as ntfy (Handy)
    R->>R: winkel-pi-AdGuard startet neu → Fallback
    R->>A: Metrik fallback=1
    A->>L: über lokiVIP
    G->>L: Regel prüft jede Minute
    Note over G: < 10 min: nichts (Deploy-Neustart)
    G->>N: ≥ 10 min: Alarm
```

- 10 min Wartezeit, weil jeder Deploy von `site-dns.nix` AdGuard neu startet
- resolved wechselt nie von selbst zurück, deshalb bleibt der Alarm stehen, bis jemand neu startet

## Phases

✅ fertig · 🔨 läuft · ⏳ wartet auf dich · ⬜ offen

### ✅ Phase 1: Logs vollständig und lange genug

- Alle Hosts liefern Logs, und sie bleiben 30 Tage

> ✅ **M1.1 Loki hält 30 Tage** · homelab-k8s
> - Retention über die Loki-Config, der Compactor löscht danach

> ✅ **M1.2 winkel-pi liefert Logs** · setup
> - Ursache: falsches Alloy-Ziel; jetzt `lokiVIP` und Label `site`
> - Rollout per `boot` + Reboot wegen Scripted Networking

### ⏳ Phase 2: Sehen und gewarnt werden

- Probleme im Mesh und beim DNS fallen auf, ohne dass jemand nachsieht

> ✅ **M2.1 Dashboard beider Sites** · homelab-k8s
> - Mesh-Latenz pro Site aus Tailscale-Metriken
> - Als JSON im Repo, per Pulumi provisioniert; ersetzt ein Backup

> ⏳ **M2.2 Alarm bei Mesh-Ausfall und DNS-Fallback** · homelab-k8s, setup
> - Alarm, wenn ein Host vom Mesh fällt
> - Alarm, wenn maxdata 10 min auf dem DNS-Fallback hängt
> - 👉 Du: Rebuild auf maxdata (2.2.3), danach baut der Agent die Regel (2.2.4)

---

## Agent

### Decisions

1. Die Retention steuert die Loki-Config (`retention_period`), nicht die Größe des Volumes.
2. Das Dashboard liegt als JSON im Repo und wird per Pulumi provisioniert. Das ersetzt ein eigenes Backup.
3. Mesh-Latenz kommt aus Tailscale-Metriken über Alloy. Es gibt keinen eigenen Prober.
4. Der DNS-Alarm feuert nach 10 min auf dem Fallback, nicht sofort. Ein AdGuard-Neustart beim Deploy löst sonst jedes Mal aus.
5. Alarme gehen an die bestehende ntfy-Route. Es gibt keinen neuen Kanal.
6. PR-Reihenfolge: `homelab-k8s` vor `setup`. Die Regel aus 2.2 schadet ohne Daten nicht.

### Checks

| Repo | Step (targeted, ≤ ~2 min) | Before push | CI only |
| --- | --- | --- | --- |
| homelab-k8s | `bunx tsc --noEmit` | `bunx prettier --check .` | `pulumi preview` |
| setup | `nix eval .#nixosConfigurations.<host>.config.<option>`, Assertions-Check aus CLAUDE.md | `nix fmt -- --check .` | `nix flake check --all-systems` |

### Phase 1: Logs vollständig und lange genug

#### M1.1 Loki hält 30 Tage

- Depends on: —

- [x] **1.1.1 Retention auf 30 Tage setzen**
  - Files: apps/loki.ts
  - Check: `bunx tsc --noEmit`
  - Test: no - Konfiguration, `pulumi preview` in der CI zeigt die Änderung
- [x] **1.1.2 Compactor mit Retention aktivieren**
  - Files: apps/loki.ts
  - Check: `bunx tsc --noEmit`
  - Test: no - Konfiguration
  - Notes: ohne `compactor.retention_enabled` löscht Loki trotz `retention_period` nichts

#### M1.2 winkel-pi liefert Logs

- Depends on: —

- [x] **1.2.1 Ursache im Alloy-Journal finden**
  - Needs user: auf winkel-pi `journalctl -u alloy -n 50` ausführen und die Ausgabe einfügen
- [x] **1.2.2 Alloy-Ziel auf lokiVIP und Label `site` setzen**
  - Files: hosts/nixos/winkel-pi/monitoring.nix
  - Check: `nix eval .#nixosConfigurations.winkel-pi.config.services.alloy.enable`
  - Test: no - Konfiguration, der Check zeigt, dass das Modul auswertet
- [x] **1.2.3 Auf winkel-pi ausrollen**
  - Needs user: `dry-activate`; startet eine Netzwerk-Unit neu, dann `boot` + Reboot (Scripted Networking, CLAUDE.md)

### Phase 2: Sehen und gewarnt werden

#### M2.1 Dashboard beider Sites

- Depends on: M1.2

- [x] **2.1.1 Dashboard-JSON mit Mesh-Latenz pro Site anlegen**
  - Files: apps/grafana/dashboards/sites.json
  - Check: `bunx prettier --check apps/grafana/dashboards/sites.json`
  - Test: no - Daten, kein Verhalten
- [x] **2.1.2 Dashboard per Pulumi provisionieren**
  - Files: apps/grafana.ts
  - Check: `bunx tsc --noEmit`
  - Test: no - Verdrahtung

#### M2.2 Alarm bei Mesh-Ausfall und DNS-Fallback

- Depends on: M1.2

- [x] **2.2.1 Alert-Regel: Host fällt vom Mesh**
  - Files: apps/grafana/alerts.ts
  - Check: `bunx tsc --noEmit`
  - Test: yes - neue Logik (Schwellwert und Dauer), Test zuerst, er muss fehlschlagen
- [x] **2.2.2 resolved-Fallback als Metrik auf maxdata exportieren**
  - Files: hosts/nixos/maxdata/monitoring.nix
  - Check: `nix eval .#nixosConfigurations.maxdata.config.services.alloy.enable`
  - Test: no - Konfiguration
  - Notes: Label `site` wie in 1.2.2
- [~] **2.2.3 Auf maxdata ausrollen**
  - Needs user: `nixos-rebuild switch` auf maxdata, danach `resolvectl status` einfügen
- [~] **2.2.4 Alert-Regel DNS-Fallback nach 10 min**
  - Files: apps/grafana/alerts.ts
  - Check: `bunx tsc --noEmit`
  - Test: yes - neue Logik (10-min-Fenster), Test zuerst
  - Notes: braucht die Metrik aus 2.2.2 auf dem Host, daher nach 2.2.3

### Assumptions

- Loki hat genug Platz für 30 Tage. Nicht geprüft, steht im PR unter „Not verified“.
- ntfy-Route `homelab` existiert in Grafana (aus `apps/grafana.ts` abgeleitet, nicht live geprüft).
- Ob der Alarm wirklich feuert, zeigt erst ein echter Mesh-Ausfall. Nicht verifiziert.

### Clarifications

#### Session 2026-12-10

- Sortiert: 7 Punkte → 2 Phasen, 4 Meilensteine, 1 separat (photonic). → ok
- Q: Backup der Dashboards? → A: Dashboard als Code (Decision 2), damit erledigt sich das Backup.
- Q: DNS-Alarm sofort oder verzögert? → A: nach 10 min (Decision 4).
- Q: Neuer Alarm-Kanal? → A: nein, ntfy (Decision 5).
- Nachgeschärft nach M1.2: 2.2.2 nutzt das Label `site`, das 1.2.2 eingeführt hat.
- Nachtlauf 2026-12-10: 2.2.3 und 2.2.4 übersprungen (`[~]`), weil 2.2.3 einen Rebuild auf maxdata braucht.
