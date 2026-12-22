![Qampanion](Assets/banner.png)

# Qampanion

**Test what your users see.**

Qampanion creates and runs regression and E2E tests for iOS, Android and macOS apps.

![License: GPL-3.0-only](https://img.shields.io/badge/license-GPL--3.0--only-blue)
![macOS 26](https://img.shields.io/badge/macOS-26-black)

[Website](https://qampanion.com) · [Documentation](https://qampanion.com/docs/) · [Releases](https://github.com/qampanion/Qampanion/releases)

## What is Qampanion

Qampanion is a macOS app for regression and E2E tests of iOS, Android and macOS apps.

- Visual editor: you add test cases, steps, and actions in the app.
- AI agent: you can use the CLI, the MCP server, and the skill.
- Deterministic screenshot comparison: Qampanion compares expected and actual screens before a step's actions when the step has an expected screenshot. A run does not use an AI agent unless you turn on self-healing.

You do not write test code for a normal step, and you do not set up a server. Qampanion stores projects and test data on your Mac. Self-healing sends failed-step data to your chosen AI provider.

## Why Qampanion

Many tools for app testing ask you to write code, run servers, or rent a device farm. That is a lot of work before the first test.

Qampanion is a companion for your tests. A user sees pixels, not element IDs, so Qampanion checks what the screen shows. You build tests in a visual editor on your Mac. An AI agent can write and run them for you, and you can open the app at any time to see the whole project and change it. Anyone on your team can automate regression tests for the whole app.

## Install

You can install Qampanion in three ways.

1. Download the app from [qampanion.com](https://qampanion.com).
2. Download a release from [GitHub Releases](https://github.com/qampanion/Qampanion/releases).
3. Install the app with Homebrew:

```bash
brew install --cask qampanion/tap/qampanion
```

The app updates itself. To upgrade it with Homebrew, run `brew upgrade --cask --greedy qampanion/tap/qampanion`.

You need a Mac with Apple Silicon and macOS 26 or later.

Install the testing tools in the app, or run `qampanion install-dependencies --platform apple` or `qampanion install-dependencies --platform android`. macOS apps need no testing tools, only [permissions](#test-macos-apps).

## Quick start

1. Install Qampanion and open the app.
2. Install the testing tools, add a device, and import your .app or .apk. For a macOS app, select the **This Mac** device.
3. Create a test case, add steps, and click Launch.

A full run removes the old build, installs it again, and runs every step. Read the [documentation](https://qampanion.com/docs/) for the full steps.

## Features

- Test iOS and Android apps on simulators, emulators, and physical devices.
- Test macOS apps on your Mac.
- Organize test cases, steps, and actions in projects that support all three platforms.
- Use default, linked, network request, and script steps with tap, tap element, long press, long press element, swipe, type, wait, assert visible, and assert not visible actions. Element actions find a UI element by its ID or text.
- Compare expected and actual screenshots before actions when a step has an expected screenshot.
- Set comparison thresholds and excluded zones for one step or a whole test case.
- Turn on self-healing with an OpenAI-compatible API to review and fix failed required steps.
- Run test plans and save test reports on your Mac.
- Debug one step without reinstalling the app.
- Create and run tests with the CLI, MCP server, or AI skill.

## Test macOS apps

The **This Mac** device (ID `this-mac`) runs your macOS app on the Mac that you use.

1. Allow Screen Recording and Accessibility in System Settings > Privacy & Security. To request them from a terminal, run `qampanion install-dependencies --platform macos`.
2. Check the permissions with `qampanion check-dependencies`.

- macOS gives the permissions to the app that starts the test: Qampanion, your terminal, or your AI agent's app.
- A test uses your mouse and keyboard. Do not use them while the test runs.
- Qampanion resizes the app window to 1200×700 points when possible.
- A local .app runs from its own folder. Qampanion does not copy it.

## CLI

The CLI is a terminal tool for Qampanion projects. You can list devices, test cases, and test plans, and you can run tests.

The app includes the CLI at this path:

```bash
/Applications/Qampanion.app/Contents/MacOS/QampanionCLI
```

Homebrew adds the short commands `qampanion` and `qampanion-mcp`. A build from source has only `QampanionCLI` and `QampanionMCP`.

Install the testing tools for one platform:

```bash
qampanion install-dependencies --platform apple
```

List devices:

```bash
qampanion get-devices
```

Create a project:

```bash
qampanion create-project --path "/path/to/projects" --name "MyProject"
```

Run one test case:

```bash
qampanion run-test-case \
  --project "/path/to/Project.qpn" \
  --bundle "/path/to/App.app" \
  --device-id "0EBECE94-2084-4F51-8591-9A82A8C3B549" \
  --test-case-id "A1B2C3D4-0000-0000-0000-000000000000"
```

The full command list is in the [CLI reference](https://qampanion.com/docs/cli/).

## MCP server and skill

The CLI and the MCP server can create tests and run them, as the app does. You connect over stdio or HTTP.

Use this config for one agent on the same Mac. With a build from source, set `command` to the path of `QampanionMCP`:

```json
{
    "mcpServers": {
        "qampanion": {
            "command": "qampanion-mcp"
        }
    }
}
```

Install the skill with `qampanion install-skill`. The skill source is [qampanion/qampanion-skill](https://github.com/qampanion/qampanion-skill).

## Build from source

You need Xcode 27 or later (Swift 6.4). Open `Qampanion.xcworkspace`, choose the `Qampanion` scheme, and run.

Qampanion has no telemetry. It sends no usage data.

## Contributing and support

Read [CONTRIBUTING.md](CONTRIBUTING.md) before you send a change. You sign the [CLA](CLA.md) with a comment on your first pull request.

Write to [support@qampanion.com](mailto:support@qampanion.com) for help. Report bugs in [GitHub Issues](https://github.com/qampanion/Qampanion/issues). Report a security problem as [SECURITY.md](SECURITY.md) describes.

## License

Qampanion uses [GPL-3.0-only](LICENSE).

The name and the icon are not part of that license. Read [TRADEMARKS.md](TRADEMARKS.md).

Read [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) for the other licenses.
