# Contributing to Qampanion

## Build

Read [AGENTS.md](AGENTS.md) for the build steps.

## Pull requests

Open one pull request for one logical change.
Use a Conventional Commits title.
Name the branch `<type>/<short-description>`. Use a Conventional Commits type and lowercase words with hyphens, for example `feat/tap-element` or `fix/empty-project`.
From the repository root, run `swiftformat --lint .` and `swiftlint lint --quiet --strict`. Both must pass.
Then run `cd QampanionCore && swift test`. The tests must pass.
Add a line to `CHANGELOG.md` when a user can see the change.
If you use AI to write part of the change, say so in the description.

## License of contributions

Qampanion uses GPL-3.0-only. Read [CLA.md](CLA.md) before you open a pull request:

- You license your contribution under GPL-3.0-only.
- You keep the copyright of your contribution.
- You also give the Owners the extra rights that the CLA lists (see [CLA.md](CLA.md)).

You sign the CLA with a comment on your first pull request: `I agree to the terms of CLA.md`. The CLA bot checks your pull request and asks for it. It saves your signature in the `cla-signatures` branch. Comment `recheck` to run the check again.

## Help

Write to [support@qampanion.com](mailto:support@qampanion.com).
You can also open a [GitHub issue](https://github.com/qampanion/Qampanion/issues).
