# Performance

These are targets, not guarantees. The machine is a MacBook Air with 8 GB of RAM and 8 CPU cores, running macOS 26.2.

| Metric | Target |
| --- | --- |
| Idle CPU | Below 1% |
| Idle memory | Preferably under 60 MB |
| Time to first view | Preferably under 2 seconds |
| Sync interval | 30 minutes unless changed |
| Background timers | One sleep loop. A one-second clock only while a study session is running and its screen is visible |

## How it stays quiet

- The schedule loop sleeps until the next sync or reminder.
- URLSession does not wait for connectivity and does not keep a disk cache.
- No animation repeats. The progress ring animates only when its value changes.
- GitHub is not contacted on launch unless a sync is due and a token exists.
- The measurement below is a release build with no token, so it does not include a network sync.

## Measurements for 0.3.0

Taken on 30 November 2026 from the release build. No GitHub credential was stored in the Keychain, so this run does not include a live sync. Projects, tracks, and goals already saved on this Mac were loaded.

| Clock | Result |
| --- | --- |
| `open` until the process appeared | 0.217 s |
| `open` until `launch-metrics.json` | 2.179 s |
| `App.init` until the first view | 1,151 ms |

The metrics file was `{"timeToFirstViewMilliseconds":1151.143584}`. The external clock includes Launch Services and is above 2 seconds. The in-process time is under 2 seconds.

`footprint` was 39 MB. Six idle samples, RSS in KB then %CPU:

```text
101104  0.0
101792  0.1
101792  0.0
101872  0.0
101328  0.0
96576   0.0
```

RSS was about 94–99 MB, above the 60 MB preference. CPU stayed under 1% in this idle window. No Instruments trace was taken.

## Measurements after Phase 2

Taken on 30 November 2026 on this MacBook Air, release build, no GitHub token, no study timer. No Instruments trace was taken.

The launch that loads saved preferences before the first view:

| Clock | Result |
| --- | --- |
| `open` until the process appeared | 0.118 s |
| `open` until `launch-metrics.json` was written | 2.095 s |
| `DevMomentumApp.init` until the first view’s `onAppear` | 1,112 ms |

The file was `{"timeToFirstViewMilliseconds":1112.265291}`. The 2.095 s includes Launch Services and is above the 2 second preference. The in-process time is under 2 seconds.

Idle samples from the same feature set, taken on the build immediately before that launch-order fix, after four seconds (`ps` RSS in KB, then %CPU):

```text
85840  0.0
84192  0.1
85136  1.4
84832  3.2
80400  2.1
80128  1.6
```

`footprint` was 26 MB. RSS was about 78–84 MB, above the 60 MB preference. CPU was not steadily under 1%. These samples do not include a GitHub sync.

## Earlier Phase 1 measurements

Taken on this MacBook Air (8 GB RAM, 8 CPU cores, macOS 26.2) from a release build with no GitHub token and no study timer running. `ps` RSS is resident memory. `footprint` is the system’s memory figure and is smaller than RSS. No Instruments trace was taken.

### Startup

Cold launch immediately after the bundle was signed (pid 24369):

| Clock | Result |
| --- | --- |
| `open` until `pgrep` saw the process | 0.114 s |
| `open` until `launch-metrics.json` was written | 1.711 s |
| `DevMomentumApp.init` until the first view’s `onAppear` | 695 ms |

The metrics file from that launch was `{"timeToFirstViewMilliseconds":695.024417}`. The file is written on first `onAppear`, so the 1.711 s includes Launch Services as well as the process. The 0.114 s is process appearance, before the window is up.

A later launch of the already-signed bundle, after the database path change (pid 25670):

| Clock | Result |
| --- | --- |
| `open` until the process appeared | 0.085 s |
| `open` until the metrics file | 0.346 s |
| `App.init` until first view | 251 ms |

The second launch is faster because the binary and Launch Services registration were already warm. Both external times are under 2 seconds.

A reading of 0.000125 ms was discarded. The clock lived in a lazy static, so it started inside the function that was meant to measure from app launch.

### Idle CPU and memory

Cold launch, five samples one second apart, starting about five seconds after the metrics file (`ps` RSS in KB, then %CPU):

```text
79344  0.0
79488  4.6
79488  2.3
79376  4.4
81760  2.5
```

`footprint` then: 26 MB.

After that same process had been running longer, RSS was about 90.2–90.4 MB and the eight CPU samples were 0.4, 0.8, 1.9, 0.0, 0.3, 2.1, 0.0, 0.0. A later `footprint` on it was 42 MB. An earlier settled run (pid 24185) was RSS about 85.7–91.7 MB, CPU 0.0% on six samples, and footprint 29 MB.

Warm launch after the database path change (pid 25670), six samples after four seconds of idle:

```text
104080  0.0
104224  0.1
104224  0.0
103456  0.0
103456  0.0
103456  0.0
```

`footprint`: 35 MB.

### Against the targets

- Time to first view under 2 seconds: met on both launches.
- Idle CPU under 1%: met on the settled warm sample and on pid 24185. The five samples taken while the cold launch was still settling peaked at 4.6%.
- Memory preferably under 60 MB: `ps` RSS stayed around 78–104 MB, so that preference was not met. `footprint` was 26–42 MB.
- A GitHub sync and a visible study timer are outside these samples. Either one will use more CPU while it is running.
