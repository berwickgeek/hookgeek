# Contributing

Thanks for looking at hookgeek. It is a small project, so the process is small too.

## Reporting a bug or requesting a feature

Open an issue. Include your setup (Docker Compose, plain Node, which PaaS) and, for a
bug, the service logs around the failure.

## Sending a change

1. Fork the repo and create a branch off `main`.
2. For `service/`: `cd service && npm install`, then `npm run typecheck` and `npm run build`
   before opening a pull request.
3. For `mac/`: `xcodegen generate`, then build in Xcode (or `xcodebuild`). Keep the light
   theme and the existing UI patterns (Card, ScreenHeader, StatusPill) rather than
   introducing new ones for a single screen.
4. For `agent/`: `cd agent && npm install && npm run typecheck`.
5. Keep pull requests focused. A refactor and a feature in the same PR is harder to review
   and harder to revert if one half is wrong.

## Code style

- TypeScript: the existing files are the style guide. ESM, `async`/`await`, small route
  handlers, errors caught and logged rather than left to crash the process.
- Swift: SwiftUI, `@MainActor` view models, no third-party dependencies beyond what is
  already in `mac/project.yml`.
- No comma-and-dash sentence style; write plain sentences.

## What belongs here vs. a fork

Anything that only serves one deployment (a specific domain, a specific provider's API
quirks) belongs in your own fork's config and environment variables, not in the shared
code. See the README's "Renaming" section if you're taking this in a different direction
entirely.
