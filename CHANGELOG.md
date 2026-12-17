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
