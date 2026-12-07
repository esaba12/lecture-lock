# Lecture Lock

A tiny macOS app: click **LOCK IN** and your Mac is locked to the lecture you're watching until you're done: a timer runs out, the video ends, you finish the course, and more.

- Every other app gets hidden the moment it's activated (Cmd-Tab, Dock, Spotlight — all bounce you back).
- In a browser (Chrome, Safari, Arc, Brave, Edge) you're pinned to the lecture **tab**: switching tabs snaps back, closing it reopens it. YouTube locks to the exact video.
- Quit the browser and it relaunches on the lecture. LectureLock itself ignores Cmd-Q while locked, and comes straight back after a Force Quit.
- **Advanced** (collapsed by default):
  - **Unlock when…**
    - **Timer ends** (default) — 5–180 min slider.
      - **Breaks** — `25 + 5` or `50 + 10` splits the session into work rounds with breaks between. The lock lifts during a break (a chime marks each switch) and snaps back after; *Back to work* ends a break early. No break at the end: 2 hr with 50 + 10 ends at 1 hr 50 min.
    - **Video ends** — unlocks when the page's video finishes. Skipping and speed-ups are fine; YouTube ads are ignored.
    - **I reach a link** — e.g. `sqlbolt.com/lesson/end`. Only counts if you click your way there (typed URLs have no referrer).
    - **I finish a course** — built-in SQLBolt support: pick a goal lesson; each lesson counts once all its exercises are solved, starting from the lesson you're on.
    - **I solve a LeetCode problem** — open the problem in your selected browser and stay signed in. Unlocks after a new **Accepted** submission for that problem; old solutions and Run Code results do not count. Keep the problem tab open while using allowed sites. Checks about every 10 seconds.
    - **Page shows text** — e.g. `Accepted`, `Submitted`, `Congratulations`.
    - **I say I'm done** — an *I'm done* button appears after a minimum time.
  - **Stay on** — this page or the whole site (link/course/text modes always use the whole site, so you can move between pages).
  - **Also allow** — let a notes app (Notes, Notion, GoodNotes…) through alongside the lecture. Finder is always allowed.
  - **Allowed websites** — add domains or URLs to use alongside the task in the locked browser. A shortcut adds SoundCloud, Claude, and LeetCode. Subdomains are included; other sites still bounce back. For Claude desktop, use **Also allow → Add app** (or **Other app…**).
  - **Schedule** — timer locks that start by themselves, e.g. Mon/Wed at 10:00 in Chrome on your Canvas page for 75 min. LectureLock opens the app (and page), then locks to it. Only fires while LectureLock is running, and not if you're already locked.
- Video, link, course, LeetCode and text modes read the page with a little JavaScript. One-time setup: Chrome/Brave › View › Developer › *Allow JavaScript from Apple Events* (Safari: Develop › same option).
- **Menu bar icon** — 🔓 sits in the menu bar; click it to lock to whatever app you're using (saved settings, or a quick 30/60/90-min timer). While locked it shows the time left or lessons done. Can be turned off under Advanced.
- **Hotkey** — ⌃⌥L locks in from anywhere with your saved settings, to whatever app you're using.
- **Finish sound** — the chime when you unlock. Can be turned off under Advanced.
- **Notifications** — a heads-up at 5 minutes left (timer and video), and when manual mode's minimum time is up. When the lock ends the window comes back even if you'd closed it. Can be turned off under Advanced.
- **Open at login** — starts LectureLock (in the menu bar) when you log in. Off by default; under Advanced.
- **History** — the setup screen shows time locked in today and this week, your streak (days in a row with a finished session) and how often you used the emergency exit this week.
- **Emergency exit** — type `i am choosing to stop learning`. It has to be typed; pasting is blocked. Set it to *After 15 min* under Advanced to keep it closed for the first 15 minutes of every lock.

## Install

> **Note:** the 1.1 download (October 8) predates breaks, schedules, the ⌃⌥L hotkey, history and streaks, LeetCode locks, and allowed websites. For those, [build from source](#build-from-source) until the next release.

1. Download **LectureLock.zip** from the [latest release](https://github.com/esaba12/lecture-lock/releases/latest) and unzip it.
2. Drag **LectureLock.app** into Applications.
3. The app isn't notarized by Apple, so the first launch is blocked. Right-click it › **Open** › **Open**. If macOS still refuses, go to System Settings › Privacy & Security and click **Open Anyway**.

Requires macOS 14 (Sonoma) or later.

## Build from source

Requires the Xcode command line tools (`xcode-select --install`).

```sh
./build.sh
open LectureLock.app
```

`./build.sh --install` puts the build in Applications instead (quitting and relaunching LectureLock if it's open). It won't run during a lock.

`./test.sh` runs the logic tests (break rounds, schedules, streaks) without locking anything. GitHub runs both on every PR.

The first time you lock a browser tab, macOS asks to let LectureLock control the browser — click **Allow** (or enable it in System Settings › Privacy & Security › Automation).

## Limits

It's friction, not a jail, but the emergency phrase is the only clean way out: Force Quit (⌥⌘⎋) just relaunches LectureLock and the lock picks up where it left off. After a restart the lock comes back too, if LectureLock is set to open at login. On non-YouTube sites the lock matches the page's host + path, so e.g. other Panopto videos are reachable. "Until video ends" can't see videos embedded from another site (e.g. Panopto inside Canvas) — open the video directly or use the timer.

Plain Swift + AppleScript, with no AI calls. LeetCode mode reads your signed-in submission history through the LeetCode page. This relies on LeetCode’s undocumented submission endpoint; connection, sign-in, or API errors keep the lock active. The emergency exit remains available.
