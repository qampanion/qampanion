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
- Changes the test run to read the UI hierarchy before the first step, and no longer repeats a failed action.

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
