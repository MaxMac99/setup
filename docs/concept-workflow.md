# Beispiel: ein Tag mit dem Konzept-Workflow

Stand: 2026-12-10 · beschreibt den Konzept-Workflow (Sammel-Eingang, Phase → Meilenstein → Step, Umfang pro Lauf, `Needs user:` / `[~]`, Nachschärfen, Draft-PR nach dem ersten Meilenstein).

Die Inhalte sind ein erfundenes Homelab-Beispiel. Es geht um den Ablauf, nicht um die Punkte.

## Der Tag auf einen Blick

```mermaid
sequenceDiagram
    participant U as Du
    participant T as Thread
    Note over U,T: 08:30 Sammel-Eingang
    U->>T: /concept + 7 lose Punkte
    T-->>U: 2 Überblick-Fragen: Ziel, Priorität
    U->>T: Antworten
    T-->>U: sortiert: 2 Phasen, 4 Meilensteine, 1 Punkt separat
    U->>T: Gliederung ok
    Note over U,T: 08:45–09:15 Interview (Opus)
    T-->>U: 4 Fragen, dann "das entscheide ich selbst" (5 Punkte)
    U->>T: ok, Freigabe als Projekt
    T->>T: Steps schreiben, neuer Sonnet-Thread im Projekt
    Note over U,T: 09:45 kurze Schleife
    U->>T: /milestone homelab-observability M1.1
    T-->>U: M1.1 fertig, 3 Commits, paused
    Note over U,T: 11:00 Step mit dir
    U->>T: /milestone homelab-observability M1.2
    T-->>U: Needs user: Alloy-Journal, dann Reboot winkel-pi
    U->>T: erledigt, Ausgabe ok
    T-->>U: M1.2 fertig, paused, M2.x nachgeschärft
    Note over U,T: 17:30 Übergabe
    U->>T: /milestone homelab-observability all
    T-->>U: läuft, nächste Meldung morgen
    Note over U,T: Nacht
    T->>T: Phase 2 ab, Needs-user-Steps übersprungen, PR, CI
    Note over U,T: 08:00 nächster Morgen
    T-->>U: Bericht: PRs grün, 2 Steps warten auf dich
```

## 08:30 · Sammel-Eingang

Du wirfst alles in einen Prompt, ohne zu sortieren:

```text
/concept
- loki hält logs nur 7 tage, will 30
- grafana dashboard für die zwei sites fehlt, will latenz über das overlay sehen
- alloy auf winkel-pi schickt nix?
- alerts wenn ein host vom mesh fällt
- dns-ausfall auf maxdata merkt keiner (resolved re-elect)
- backup der grafana dashboards
- irgendwann mal photonic auf neue rust version
```

Zuerst kommen höchstens drei Fragen zum Ganzen. Was deine Nachricht schon sagt, wird nicht gefragt (hier: was nicht dazugehört, photonic ist erkennbar „irgendwann“):

```markdown
## Frage 1 von ~2 (Überblick)

**Was soll danach anders sein: vor allem Logs, die lange genug da sind, oder vor allem, dass du Ausfälle mitbekommst?**
…
```

Du antwortest: „Ausfälle mitbekommen ist das Ziel, Logs braucht es dafür.“ Auf dieser Basis sortiert der Thread:

```markdown
Sortiert: 7 Punkte → 1 Konzept mit 2 Phasen, 1 Punkt separat.
Reihenfolge nach deinem Ziel: erst die Datenbasis, dann die Alarme.

Phase 1 · Logs vollständig und lange genug
- M1.1 Loki-Retention 30 Tage            (Punkt 1)
- M1.2 Alloy auf winkel-pi liefert wieder (Punkt 3)

Phase 2 · Sehen und gewarnt werden
- M2.1 Mesh-Latenz-Dashboard + Backup    (Punkte 2, 6: Backup gehört zum Dashboard)
- M2.2 Alerts: Host fällt vom Mesh, DNS-Fallback auf maxdata (Punkte 4, 5)

Separat, dient nicht dem Ziel:
- photonic Rust-Update (Punkt 7) - anderes Repo. Eigenes Konzept oder direkt?

Passt die Gliederung?
```

Du antwortest „ja, photonic später“.

## 08:45 · Interview, Freigabe

Opus fragt Thema für Thema, aber nur, was du merkst oder was schwer umkehrbar ist. Beispiel:

```markdown
## Frage 3 von ~4

**Soll der DNS-Alarm auf maxdata feuern, sobald resolved auf den Fallback wechselt, oder erst nach 10 Minuten?**

**Background:** …

| Option | Bedeutet | Was du merkst |
| --- | --- | --- |
| A | sofort | bei jedem Deploy von `site-dns.nix` ein Fehlalarm aufs Handy |
| B | nach 10 min | nur echte Ausfälle, bis zu 10 min später |

**Empfehlung: B.** Ein AdGuard-Neustart beim Deploy löst sonst jedes Mal Alarm aus.
```

Nach 4 Fragen kommt alles, was der Thread selbst entscheidet, in einer Nachricht:

```markdown
Das entscheide ich selbst (sag Bescheid, wenn eins davon nicht passt):
- Retention über die Loki-Config, nicht über die Volume-Größe - Loki löscht sonst nicht
- Mesh-Latenz aus Tailscale-Metriken, kein eigener Prober - existiert schon
- Dashboard als JSON im Repo - ersetzt das Backup
- Label `site` auf allen Alloy-Streams - fürs Dashboard pro Site
- PR-Reihenfolge homelab-k8s vor setup - die Regel schadet ohne Daten nicht
```

Du antwortest „ok“. Der Thread zeigt die obere Schicht, und du gibst frei: „ok, als Projekt“. Er legt ein T3-Projekt mit beiden Repos an und startet darin einen Sonnet-Thread.

## Das Dokument nach der Freigabe

`~/concepts/homelab-observability/concept.md`, Format wie im [Beispielkonzept](../modules/data/agents/skills/concept/example.md), nur alles noch ⬜ offen:

- Kopf: `Status: approved`, `Progress: 0/11`, `Mode: Project` (zwei Repos)
- oben: Summary, Out of scope, zwei Diagramme mit Stichpunkten, Phasen mit Meilenstein-Blöcken
- unten (`## Agent`): Decisions, Checks pro Repo, 11 Schritte mit Files/Check/Test, Assumptions, Clarifications

## 09:45 · Kurze Schleife: ein Meilenstein

```text
/milestone homelab-observability M1.1
```

- Der Thread setzt `Until: M1.1` und `Status: building`. Der Stop-Hook zählt nur offene Steps bis M1.1.
- Er arbeitet 1.1.1 und 1.1.2 über Subagents ab, committet jeden Step, pusht und öffnet einen **Draft-PR**. Die CI läuft in diesen Repos nur bei PRs, so gibt es ab jetzt bei jedem Push Feedback.
- Danach setzt er `Status: paused` und meldet:

```text
✓ M1.1 Loki-Retention 30 Tage · 2/11 · 2 Commits · CI grün
Next: M1.2 (2 von 3 Steps brauchen dich)
```

Dauer etwa 10–20 min. Du schaust dir nur die Meldung an, nicht den Diff.

## 11:00 · Ein Meilenstein mit dir

```text
/milestone homelab-observability M1.2
```

Der Thread stößt auf `Needs user:` und fragt **tagsüber** direkt:

```text
❓ 1.2.1 braucht dich: auf winkel-pi `journalctl -u alloy -n 50` ausführen und die Ausgabe hier einfügen.
```

Du fügst sie ein. Der Thread findet die Ursache, erledigt 1.2.2 und fragt für 1.2.3 nach dem Rollout. Danach:

```text
✓ M1.2 Alloy auf winkel-pi · 5/11 · Phase 1 fertig
Nachgeschärft: 2.2.3 nutzt jetzt den Alloy-Label `site`, den 1.2.2 eingeführt hat.
```

Das Nachschärfen nach jedem Meilenstein hält den Plan für den Abend aktuell.

## 13:00–17:00 · Weiter in Häppchen, oder gar nicht

Du entscheidest pro Schleife, wie groß sie ist:

| Befehl | Läuft bis |
| --- | --- |
| `/milestone <konzept> M2.1` | ein Meilenstein |
| `/milestone <konzept> phase 2` | eine Phase |
| `/milestone <konzept> all` | alles, was ohne dich geht |

## 17:30 · Übergabe in den Feierabend

Vorher, etwa 5 min:

1. Prüfe im Dokument, welche offenen Steps `Needs user:` tragen. Was sich schnell erledigen lässt, machst du jetzt mit dem Thread.
2. Dann:

```text
/milestone homelab-observability all
```

Der Thread bestätigt, was er nachts tun wird und was liegen bleibt:

```text
▶ Abendlauf · Until: all · 4 Steps ohne dich, 2 übersprungen
  übersprungen: 2.2.3 Rebuild auf maxdata (Needs user), 2.2.4 DNS-Regel (hängt an 2.2.3)
  am Ende: /code-review, Ernte nach CLAUDE.md, PRs homelab-k8s → setup, CI
```

## Nachts

- Der Stop-Hook hält den Thread am Laufen, bis alle Steps ohne `Needs user:` erledigt sind.
- `Needs user:`-Steps werden mit `[~]` markiert und übersprungen, ebenso der Rest ihres Meilensteins und Meilensteine, die davon abhängen.
- Am Ende: ein `/code-review high` und eine Fix-Runde, die Ernte, dann werden die Draft-PRs in der Reihenfolge des Konzepts auf „ready“ gesetzt, und die CI läuft bis grün (höchstens 3 Versuche). Übersprungene Steps stehen im PR-Body unter „Waiting on the user“.
- Bei einer echten Frage, die das Konzept nicht klärt, stoppt der Thread mit `· ❓` im Titel. Der Rest der Nacht ist dann verloren. Deshalb gilt: tagsüber gut vorbereiten.

## 08:00 · Morgenbericht

Titel in der T3-Seitenleiste: `Homelab-Observability · ⏸ 2 warten`. Im Thread:

```text
Nachtlauf · 9/11 Steps
✓ PR homelab-k8s #412 · CI grün
✓ PR setup #78 · CI grün
⏸ wartet auf dich: 2.2.3 Rebuild auf maxdata, danach baut der Thread 2.2.4
Review: 2 Hinweise im PR-Body, nichts Blockierendes
Not verified: Loki-Speicher für 30 Tage
```

Du machst den Rebuild (2.2.3), der Thread baut die Regel (2.2.4) und pusht, dann mergst du die PRs in der genannten Reihenfolge. Danach setzt er `Status: done`.

## Was dafür gebaut werden muss

| # | Ergänzung | wo |
| --- | --- | --- |
| 1 | Sammel-Eingang: erst sortieren und gliedern, dann Interview | `concept` |
| 2 | Phase → Meilenstein → Step, IDs `1.2.3` | `concept`, `milestone` |
| 3 | `Until:` und `Status: paused`; der Stop-Hook zählt nur bis `Until` | `milestone`, `stop-gate.sh` |
| 4 | `Needs user:`: tagsüber fragen, nachts überspringen samt Abhängigen | `concept`, `milestone`, `stop-gate.sh` |
| 5 | Nach jedem Meilenstein die nächsten Steps nachschärfen | `milestone` |

Geschätzt 1–1,5 h, als weitere Commits auf PR #77.
