# Kairo

A focus app that measures the time you actually spend working, interruptions included.

**[Get Kairo on the App Store](https://apps.apple.com/ch/app/kairo-pomodoro-focus/id6756648791)** · iPhone and iPad, iOS 18 or later · English and French

<p>
  <img src="screenshots/timer.png" width="230" alt="45-minute timer, ready to start">
  <img src="screenshots/sessions.png" width="230" alt="List of the day's sessions, separated by breaks">
  <img src="screenshots/statistics.png" width="230" alt="Weekly statistics: total time, cycles, daily average and interruptions">
</p>

## Why

Many productivity apps make you feel productive. You overestimate your work, forget the interruptions, and confuse time at the library with time spent working.

Kairo records what really happened. A session you pause counts as interrupted, and the statistics show it. There are no points and no streaks to keep up: it is a tool, not a game.

## What it does

- **Timer** with adjustable sessions, breaks and cycles
- **Categories** to split your time by subject or project
- **Statistics** by day, week and month, compared with the previous period
- **App and website blocking** during work sessions
- **Widget and Live Activity** on the Lock Screen
- **Timer sync** across devices through iCloud
- **Background sounds** to help you focus

The app is free, with a Pro version. The codebase also includes a native macOS version, which is not published on the App Store.

## How it is built

About 14,800 lines of Swift, with no third-party libraries.

| Need | Technology |
|---|---|
| iOS and macOS interface | SwiftUI, with AppKit for Mac windows |
| Data | SwiftData, synced with iCloud |
| Timer shared across devices | CloudKit and silent notifications |
| App blocking | FamilyControls and ManagedSettings |
| Widget and Live Activity | WidgetKit, ActivityKit, App Intents |
| Charts | Swift Charts |
| Purchases | StoreKit |

Some design choices:

- **Time is computed from dates, not by counting seconds.** The timer stays accurate even when iOS suspends the app.
- **Statistics are computed in a separate `actor`**, so they do not block the interface.
- **If the database fails to open**, the app still launches, warns that nothing will be saved and offers to contact support.
- **iOS and macOS share the same core**: data, timer and statistics. Only the interface changes.

## Code samples

Since the app is live, its full source code stays private. Here are four files taken from the project, without their dependencies: they are meant to be read and do not compile on their own.

| File | What it shows |
|---|---|
| [TimerEngine.swift](code-samples/TimerEngine.swift) | The core of the timer: start, pause, resume and restore |
| [SessionManager.swift](code-samples/SessionManager.swift) | Saving sessions, tracking interruptions and recovering after a restart |
| [StatsComputationService.swift](code-samples/StatsComputationService.swift) | Computing daily, weekly and monthly statistics |
| [LiveActivityController.swift](code-samples/LiveActivityController.swift) | The Live Activity on the Lock Screen |

File headers and disabled code were removed. Everything else is unchanged, including some comments in French.

## Use of AI

I wrote most of the code myself. I used AI as support for questions, debugging and some parts of the code, without a coding agent.

## Project status

Personal project, built from June 2025 to March 2026. The app is still available, but I no longer add features.

Looking back, I would add automated tests, especially for the timer and the statistics. The project has none.

## Credits

Background sounds: [LaSonothèque](https://lasonotheque.org).

## Rights

Code and images: all rights reserved. The samples are published to be read, not reused.
