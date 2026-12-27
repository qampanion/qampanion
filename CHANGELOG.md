# Changelog

All notable changes to this project are in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

<!--
How to write entries:
- Add a line under `## [Unreleased]`, in the group that fits: Added, Changed, Fixed, Removed, Deprecated, Security.
- Start each line with a verb in the third person: Adds, Changes, Fixes, Removes, Deprecates.
- One line for one change. Keep it short and plain. Name what the user sees, not how the code works.
- Write the entry when the work is done, before you open the pull request.
- At a release, rename `[Unreleased]` to the version and the date, and add a new empty `[Unreleased]`.
-->

## [Unreleased]

## [0.0.84] - 2026-12-27

### Changed
- Changes the test plan report to show why each test case failed.
- Changes the test reports and the GIF to show the screen at the start of every default step, also without a snapshot.
- Changes the test reports to name the failed action.
- Changes the run of a single test case to write a report also when a snapshot or a network request ends with an error.

### Fixed
- Fixes test plans that stopped after an error, such as a wrong snapshot size or a failed app launch. The plan continues.
- Fixes the "Open report" buttons of the test plan report, which did not work in Safari.

### Removed
- Removes the slideshow from the test plan report. The test case reports still have it.

## [0.0.83] - 2026-12-24

### Fixed
- Fixes the UI hierarchy and element actions on This Mac, which did not find the items of an open menu.

## [0.0.82] - 2026-12-23

### Fixed
- Fixes the installation of the skill for AI agents, which failed with a checksum error.

## [0.0.81] - 2026-12-22

### Added
- Adds testing of macOS apps on This Mac: snapshots, taps, scrolls, typing and element actions.
- Adds the `macos` platform to `install-dependencies` to request the macOS permissions. `check-dependencies` reports them.
- Adds the `macos` platform to the install script for AI agents.

### Changed
- Changes the skill for AI agents to version 1.3.0, which covers macOS testing and test design.
- Changes the `both` value of the install script to `all`, which installs iOS, Android and macOS support.
- Changes the bundle list to keep a local macOS app in place. Removing it from the list does not delete the app.
- Changes `perform-action` and the `perform_action` MCP tool to make the project optional.
- Changes the snapshot comparison in test case details to show larger images.
- Changes the Flow Map to show wide snapshots, such as iPad and macOS, on wider cards.
- Changes the snapshot editor to open a wider window for landscape snapshots.

### Fixed
- Fixes test plans that stopped after a failed action. The test case fails, its result is saved and the plan continues.
- Fixes typing of special characters on Android.
- Fixes variables whose name starts with the name of another variable, such as `$NAME` and `$NAME_FULL`.
- Fixes the endless spinner or old frame in the device preview when the screen capture fails.
- Fixes steps created by the CLI and MCP missing the global excluded zones.
- Fixes the console that opened at the first log instead of the last one.

## [0.0.80] - 2026-12-19

### Added
- Adds the Long press action in the app, the CLI and MCP. It holds a point for a set time. You can pick the point on the snapshot.
- Adds the Long press element action. It holds a UI element found by its ID or text.
- Adds the Assert visible action. It fails the test when a UI element is not found.
- Adds the Assert not visible action. It fails the test when a UI element is still found.

### Changed
- Changes Self-Healing to fix long presses and element actions. It never changes the element checks.
- Updates the Qampanion skill for AI agents to describe the long press and visibility check actions.
- Changes the seconds option of the CLI and MCP to accept decimal numbers for the long press actions.
- Changes the Wait action to accept fractional seconds, like 0.5.
- Changes the Wait action to accept at most 2147483 seconds (about 24.8 days).
- Changes the Long press and Long press element actions to accept at most 10 seconds.
- Changes the CLI to print each line at once when the output goes to a file or a pipe.

### Fixed
- Fixes the snapshot interval of a test case: a value like 0.5 seconds is no longer cut to 0.
- Fixes the coordinate fields: a number like 2371 no longer shows as 2,371.
- Fixes a crash when a test case has a very large snapshot interval. The interval is now limited to 2147483 seconds.

## [0.0.79] - 2026-12-17

### Added
- Adds the Tap element action in the app, the CLI and MCP. It taps a UI element by its Maestro-compatible ID or text.
- Adds the element ID to the output of the UI hierarchy command.

### Changed
- Changes the label of the step switch in the step details to "Required step".
- Updates the Qampanion skill for AI agents to describe the Tap element action.

## [0.0.78] - 2026-12-13

### Changed
- Speeds up the download of the testing tools and the Java runtime. It uses much less memory.
- Checks for app updates and reads release notes from GitHub Releases.

## [0.0.77] - 2026-12-12

### Added
- Publishes Qampanion as open source under GPL-3.0-only.
- Adds the "Report an Issue" button. It opens GitHub Issues.

### Changed
- Downloads the agent skill and the demo project from GitHub releases.

### Removed
- Removes the old feedback form.
- Removes Firebase Analytics. The app has no telemetry and sends no usage data.
