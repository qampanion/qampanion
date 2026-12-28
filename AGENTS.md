# AGENTS.md

Instructions for AI agents and contributors who work on Qampanion.

## About the project

Qampanion is a macOS app (macOS 26, Swift 6.4, Apple Silicon) that creates and runs tests for iOS, Android and macOS apps.

The repository has four parts:

- **App** (`Qampanion/`): the SwiftUI app.
- **Core** (`QampanionCore/`): a local Swift package. All business logic lives here.
- **CLI** (`QampanionCLI/`): the `QampanionCLI` binary. Homebrew installs it as `qampanion`. It is a thin layer over Core.
- **MCP** (`QampanionMCP/`): the MCP server. Each tool runs the CLI binary next to it.

The repository root is the folder that holds `Qampanion.xcworkspace`. All paths below start from it.

## Working rules

- Do not invent facts, APIs, files or results. If you are not sure, ask the user.
- Do not guess what the user wants. If a request is unclear, ask a short question.
- Keep answers short, plain and easy to read. Use simple words.
- Make the smallest change that solves the task. Do not add features, abstractions or cleanups that nobody asked for.
- Write clean, simple code that is easy to test. Follow the Swift API Design Guidelines and the common Swift style.
- Do not duplicate code. Reuse what the project already has before you add something new.
- A failing test is a signal about the code. Fix the code, not the test. Change a test only when the behavior changes on purpose.
- Build the project after a code change. Run the tests that cover your change. Report what you ran and what you did not run.
- Treat every committed file as public. Never commit or print secrets, tokens, keys, personal data or private paths. Keep secrets in ignored local files. Document needed values with safe placeholders.
- Ask before you add a dependency, change a public API, or change the format of project files.
- Do not commit, push or open a pull request unless the user asks.
- If you use AI to write a pull request, say so in the description. Keep the change small and focused. The maintainers can reject any pull request.

## Answers to the user

These are recommendations. Change the format when another one is clearer.

- Start with the result. Then give the details.
- Use a list when there is more than one topic.
- For each item, say what changed, where and why it matters. Keep each part short.
- If the user must decide, give the options and say what you recommend.
- Use simple words. Explain a term with a short example.
- Answer a simple question in plain text.

## Repository structure

| Folder | What it holds | Put new code here |
|---|---|---|
| `Qampanion/Scenes/` | One folder per screen | A new screen |
| `Qampanion/Components/` | Reusable views | A view used by 2 or more screens |
| `Qampanion/Providers/` | Protocols and actors that give screens access to Core | Screen data access |
| `Qampanion/Workers/` | Shared app work, such as sessions, layouts and updates | Logic that screens share |
| `Qampanion/ViewModels/`, `Models/` | Presentation models and app-only types | View data and app types |
| `Qampanion/Common/` | Shared app infrastructure and SwiftUI extensions | Shared app infrastructure |
| `Qampanion/Resources/` | Assets and `Localizable.xcstrings` | Strings and images |
| `QampanionCore/Sources/QampanionCore/` | `Qampanion<Name>Manager.swift` files are the public entry points | A new Core feature |
| `QampanionCore/Sources/QampanionCore/Services/` | One folder per service (devices, process, snapshots, ...) | A service that talks to a tool or to the disk |
| `QampanionCore/Sources/QampanionCore/Workers/` | Test execution | Step and action execution |
| `QampanionCore/Sources/QampanionCore/Models/`, `Types/` | Data models and enums | Codable models, `Kind` enums |
| `QampanionCore/Tests/QampanionCoreTests/` | Tests. The folders mirror `Sources/` | Tests, helpers in `Support/` |
| `QampanionCLI/Commands/` | One file per command, flat | A new command |
| `QampanionCLI/Arguments/` | `<Name>GroupArguments` and `ExpressibleByArgument` conformances | Shared options |
| `QampanionCLI/Managers/` | CLI logic with dependencies | Logic that a command needs |
| `QampanionMCP/Tools/` | One file per tool | A new tool |
| `QampanionMCP/Managers/`, `Services/` | CLI runner, sessions, HTTP server | Server logic |
| `Config/` | `.xcconfig` files and `*.example` files | Build settings |

A full screen usually has `<Name>View`, `<Name>Presenter`, `<Name>Factory`, `<Name>Models` and `<Name>Error`.
Add an `Error` file when the screen has its own errors. A small row view can use its parent screen's files.

Do not create a new common folder. Use `Qampanion/Common/` for shared app infrastructure.
Create a new folder only for 2 or more files.

## Build and check

Build with the Xcode MCP server if you have it. This is the recommended way.
Build the `Qampanion` scheme.
You can also build in Xcode or with `xcodebuild`.
Pass `-skipMacroValidation -skipPackagePluginValidation`, because Core uses Mockable macros for test mocks.

Run the Core tests:

```bash
cd QampanionCore && swift test
```

**Before every commit, run both tools from the repository root. Both must report no problems.**

```bash
swiftformat --lint .
swiftlint lint --quiet --strict
```

Run `swiftformat .` to fix formatting. SwiftFormat and SwiftLint have fixed versions: SwiftFormat 0.64.8 and SwiftLint 0.65.1. SwiftLint checks only what SwiftFormat cannot fix. Read `.swiftformat` and `.swiftlint.yml` for the rules.

A build does not prove behavior. Say what you did not check on a device.
An incremental build hides warnings. Use a clean build to check them.
Agents that build at the same time use different `-derivedDataPath` values.

## Code rules

**Files and names**

- Start each file with this header. SwiftLint checks it.

  ```swift
  //
  //  <Name>.swift
  //  Qampanion
  //
  //  Created by <Author> on dd.MM.yyyy.
  //
  ```

- Name the file after its main type. A file can also hold the type's protocol and related error.
- A type with logic and dependencies is called `<Name>Manager` and lives in `Managers/`. Do not use the suffixes `Helper`, `Util` or `Preparer`.
- `Extensions/` holds only extensions. `Foo+Bar.swift` extends only `Foo`.
- Groups of CLI options are called `<Name>GroupArguments`.
- Use one term for one thing. Reuse names from Core (`Kind`, `allCases`) and do not copy an enum into a second place.

**Style**

- Line length is 120.
- Avoid `static`. Use it only when the architecture needs it: a protocol requirement, a style or factory shortcut such as `.primary`, or a shared constant. A private constant is an instance property.
- Do not add global functions. Put a new function on the type that it works with.
- Put private methods in a `private extension` at the end of the file, under `// MARK: - Private Methods`. Write the methods without `private`. Do not put `private func` in the main type or in a public extension. Reuse the existing private extension of the file.
- Keep action kinds in this order everywhere (enum cases, `switch`, lists, docs): `tap`, `tapElement`, `longPress`, `longPressElement`, `swipe`, `type`, `wait`, `assertVisible`, `assertNotVisible`. Put a new kind next to the similar ones.
- New code must not use force unwrap, `try!` or implicitly unwrapped optionals.
- New code must not call `print`. The CLI writes through `QampanionCLI/Models/Console.swift`.
- Only Core declares a public API.
- Use `Mutex`, `actor` or `Sendable` for new shared state. Do not add `NSLock` or `@unchecked Sendable`.
- Order of members in a SwiftUI view: `SwiftUI Properties` (`@State`), `Properties`, `Computed Properties`, `Content Properties` (`body`). Keep the order that SwiftFormat writes. Do not add your own `// MARK:` groups.
- A method of a SwiftUI view that returns a part of the view (`some View`) ends with `View`, for example `tapPointRowView()`. Do not name it `...Row`, `...Content` or `...Section`.

**Comments**

- Document every public protocol, enum, method and parameter of Core with `///`. Start the text with a verb in the third person, for example `Returns` or `Creates`. SwiftLint checks public declarations and selected comment starts. It does not check every parameter.
- Do not comment what the code already says. Do not leave commented-out code.

**Localization**

- All user text goes into `Qampanion/Resources/Localizable.xcstrings`. Xcode adds the keys during the build. Edit single values. Do not rewrite the whole file.
- Core strings are in `QampanionCore/Sources/QampanionCore/Resources/Localizable.xcstrings`.

## Architecture

- **App.** Each screen uses MVP. The View shows state. The Presenter loads and saves data through Providers and Core managers. Use an `actor` or a `Sendable` struct for the Presenter. The Factory builds the screen and passes dependencies. A screen holds no business logic.
- **Core.** Every feature is a `Qampanion<Name>Manager` with a protocol (`...Managing`). Managers use services. Services wrap tools such as processes, files and the network.
- **CLI.** A command parses its arguments and calls Core. A command has no business logic.
- **MCP.** A tool checks its arguments, builds the CLI arguments and runs the CLI. A tool does not use Core managers.
- Names of CLI commands and options, MCP tool names and schemas, and the JSON output are a public contract. Do not change them without the owners' agreement.

## Platforms

- Do not add a method to a common protocol for one platform. Empty implementations are not allowed.
- Platform logic lives in the service of that platform. Common managers and workers call only common methods.
- If the common methods are not enough, ask before you change them.
- Behavior that only the app needs stays in the app, not in Core.

## Design choices

- A protocol with one implementation lives in the same file or folder as the implementation.
- Put helper types of a service in a `Support/` folder inside the service folder.
- Prefer a new option of an existing CLI command over a new command or MCP tool.
- Group the errors of one platform into a few cases with a localized detail. Do not add a separate error type
  or static error factories for them.

## Safety

- Do not log typed text, secrets or process arguments that hold them.
- Escape user text before a shell reads it.

## Test execution

- A failed action is a failed result, not a thrown error. Save it and continue the test plan.
- A negative check must not pass on incomplete data.

## macOS

- Activate the target app before you read its window. Wait until the window frame stops changing.
- Do not run live actions on the Mac without the consent of the user. They take the mouse and the focus.
- macOS grants permissions to the process that starts the CLI, not to Qampanion.

## UI

- Prefer a simple SwiftUI layout. Do not compute sizes from the window size.

## Review

- Fix small local problems at once.
- Report changes of public contracts, layers or behavior. Give two options and a recommendation.
- Report format: what, where, why. One short line for each item.

## How to add

Xcode uses synchronized folders for the app, CLI and MCP targets. New files in these folders join the target automatically.
Swift Package Manager finds new Core files. Do not add file entries to `project.pbxproj`.

**A CLI command**

1. Create `QampanionCLI/Commands/<Verb><Object>Command.swift`. Use the same style as the neighbor commands.
2. Put the logic in Core. The command only calls it.
3. Use `console` for output. Data goes to stdout. Errors go to stderr (`throw CLIError("...")`).
4. Register the command in `subcommands` in `QampanionCLI/QampanionCLI.swift`.

**An MCP tool**

1. Create `QampanionMCP/Tools/<Verb><Object>Tool.swift`. Copy the shape of a neighbor tool: `var tool` and `func handle(_:)`. Add `enum Arguments` if the tool takes arguments.
2. The tool name is `snake_case`. It runs the CLI command with the same name in `kebab-case`. Add and register that CLI command if it does not exist.
3. Add the tool to the list in `QampanionMCP/Services/MCPService.swift`.
4. Use Core `allCases` for schema values when Core defines them.

**A screen**

1. Create a folder in `Qampanion/Scenes/...` with `View`, `Presenter`, `Factory` and `Models`. Add `Error` if the screen needs it.
2. Put data access behind a Provider protocol. Do not call Core from the View.
3. Add user text to `Qampanion/Resources/Localizable.xcstrings`.

**A Core feature**

1. Add or extend a `Qampanion<Name>Manager` and its protocol. Put tool or disk access in a service.
2. Add `@Mockable` to a protocol if tests need a generated mock.
3. Document the public API with `///`.
4. Add tests if the code holds business logic (see below).

## Tests

- Tests cover only critical business logic of Core: managers, the test runner, snapshot comparison, the project file coder, the data store. Do not test views, thin wrappers, the CLI or the MCP server.
- Use Swift Testing (`import Testing`). Do not use XCTest.
- One suite per type: `@Suite("TypeName") struct TypeNameTests`. The test file sits in the folder that mirrors the source folder.
- Create the object under test with `makeSUT()` or a test harness in each test. Share no mutable state.
- Split setup, action and checks with `// given`, `// when`, `// then`. Error tests can put checks in `// when`.
- Start the `@Test` display name with `Should ...`.
- Mark Core protocols with `@Mockable` and use the generated mocks. Do not use the network, real processes, `UserDefaults.standard`, the Keychain or singletons. Use a temporary folder for files.
- Test errors with `#expect { ... } throws:`. Add `await` for async calls.
- Set `.timeLimit(.minutes(1))` on async tests that can wait for work.
- Do not use `Issue.record`, `Task.sleep`, `try!`, `DispatchSemaphore` or `.serialized`.
- Put shared builders in `QampanionCore/Tests/QampanionCoreTests/Support/`. The temporary folder helper is in `.../Helpers/TemporaryDirectory.swift`.

## UI tests

UI tests of the app are in `Qampanion.qpn` (plan `Smoke`). CI runs them on every pull request.

- After you change what the user sees or does in the app, ask if you should add or update UI tests.
  Ask when the work is done, before you open the pull request.
- Name the changed screens and the test scenarios that you propose.
- Do not add or change tests until the user agrees.
- Always load the `qampanion` skill before you create or change tests, and follow it.
  If the skill is not available, tell the user and do not write the tests.
- Tests find elements by their text. If you rename or remove a text, say which tests can fail.
- Do not ask for changes that the user cannot see, for example a refactoring.
- Edit the project only with the Qampanion CLI or MCP. Add new test cases to the `Smoke` plan.
- Check elements. Do not add snapshots until the owners agree.
- The repository is public. Keep personal data, private paths and device names out of the project.

## Commits and pull requests

- Use Conventional Commits: `feat(core): ...`, `fix(cli): ...`, `test(core): ...`, `docs: ...`.
- One pull request holds one logical change.
- SwiftFormat, SwiftLint and the Core tests must pass.
- A new contributor signs the [CLA](CLA.md). Read [CONTRIBUTING.md](CONTRIBUTING.md).

## Changelog

- Keep `CHANGELOG.md` up to date. Follow the rules at the top of that file.
- Add the entry when the work on a feature or fix is done, before you open the pull request. Do not add it earlier.
- Add the line under `[Unreleased]`, in the group that fits (Added, Changed, Fixed, Removed, Deprecated, Security).
- Start the line with a verb in the third person: Adds, Changes, Fixes, Removes, Deprecates. For a security fix, start with Fixes.
- Keep it a plain list. One short line for one change. Do not add technical details.
- Skip changes that users do not see, such as tests, comments and formatting.

## Releases

- Before you publish a release, bump the version. Set a new `MARKETING_VERSION` and a higher `CURRENT_PROJECT_VERSION` in all targets.
- Rename `[Unreleased]` in `CHANGELOG.md` to the new version. The release notes come from it.
- Follow `RELEASING.md`. Do not tag, push or publish a release unless the user asks.
- The app reads the update feed from GitHub Releases. Do not upload the appcast or the notes to the website.

## Do not touch

- Secrets and private files: `Config/Local.xcconfig`, signing keys, certificates and tokens. Never commit them. Never print them.
- Use the `*.example` files in `Config/` as templates.
- Qampanion has no telemetry. Do not add a network call that sends usage data.
