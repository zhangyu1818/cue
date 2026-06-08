# CLAUDE.md

## Scope
This repository is a macOS SwiftUI application.

## Mandatory skill loading
Before starting any non-trivial task, explicitly invoke these skills in the prompt and keep them active throughout the task:
- `$swift-concurrency`
- `$swift-testing-expert`
- `$swiftui-expert-skill`

If a task touches concurrency, testing, or SwiftUI UI implementation, these three skills are not optional.

## Source-of-truth order for Apple platform details
When Apple platform API behavior, capability, lifecycle, accessibility, AppKit, SwiftUI, or testing details are uncertain, use this order:
1. `apple-docs` MCP
2. local repository code and existing docs
3. `$deep-research` only if both `apple-docs` MCP and local code cannot answer

Do not use `$deep-research` first for Apple API questions.

## Product goals
Build a lightweight macOS text-selection assistant:
- When the user selects text in any app, show a small horizontal floating menu near the selection.
- The initial menu contains one action: Translate.
- When Translate is clicked, send the selected text plus prompt to an LLM.
- Show the translation result near the selected text in a slightly larger floating window.
- If the user clicks elsewhere or focus is lost, immediately cancel the in-flight request and hide both menu/result windows.
- Provider architecture must support multiple backends.
- Default implementation only needs an OpenAI-compatible provider.

## Platform and technical constraints
- Swift 6 only.
- Use Swift Concurrency, not callback-heavy designs.
- No App Sandbox requirement.
- Use Swift Package Manager for dependencies.
- Alamofire is already available; do not add another networking library unless there is a strong reason.
- Prefer Apple frameworks and standard library over third-party packages.

## Architecture rules
- Keep the app target thin. Put most logic into local Swift packages/modules so `swift test` can cover core logic.
- Separate responsibilities cleanly:
  - accessibility selection capture
  - overlay/panel presentation
  - translation domain logic
  - provider abstraction
  - OpenAI-compatible provider
  - shared models / utilities
- UI state changes must be main-actor isolated.
- Long-running or external work must be cancellable.
- Every LLM request must have cancellation wired through task cancellation when focus is lost or the window/menu dismisses.
- Avoid singletons unless a system integration point truly requires one.
- Prefer protocols at module boundaries.

## Accessibility and overlay behavior
- Use macOS Accessibility APIs to detect the focused element, selected text, selected range, and selection bounds.
- Design for best-effort behavior: some apps may expose incomplete accessibility information.
- Floating UI should behave like a lightweight non-activating overlay, not a normal document window.
- Clicking outside, app deactivation, or selection invalidation should dismiss the overlay and cancel work.

## Provider design
- Define a provider protocol that does not leak OpenAI-specific request or response types into domain/UI layers.
- Model request/response payloads with app-owned types.
- Support streaming in the abstraction only if it provides clear product value; otherwise start with one-shot responses and keep the abstraction extensible.
- Default provider: OpenAI-compatible HTTP API.
- Authentication, base URL, model, timeout, and headers must be configurable.
- Do not hardcode vendor-specific field names outside the provider module.

## UI and design rules
- Visual style: minimal, calm, native, and aligned with macOS 26 Liquid Glass direction.
- Prefer native SwiftUI/AppKit capabilities for glass, materials, hover, focus, and panel behavior.
- Keep controls compact, high-contrast, and readable.
- Avoid decorative complexity.
- The menu and result window should feel fast and transient.

## Code quality
- Follow SwiftFormat and SwiftLint.
- Prefer small files and focused types.
- Use explicit access control.
- Avoid force unwraps unless exhaustively justified.
- Document non-obvious Accessibility/AppKit decisions near the code.
- When introducing a workaround for Apple API behavior, explain why in comments and link the relevant source if available.

## Testing rules
- Core business logic must be covered by `swift test`.
- Prefer Swift Testing for new tests.
- Put provider parsing, request building, cancellation logic, reducer/view-model behavior, and selection-state transitions under automated tests.
- Where direct UI automation is impractical, extract testable state machines or presenters and test them separately.
- Do not mark work complete until tests relevant to the change pass.

## Dependency policy
Default runtime dependency policy:
- keep dependencies minimal
- prefer built-in Apple APIs
- justify every added package in the plan
- avoid packages that overlap with Foundation/AppKit/SwiftUI capabilities

Allowed categories when justified:
- lint/format tooling
- optional accessibility wrapper
- optional updater framework

## Commands and completion criteria
Before declaring a task complete, run the smallest relevant validation set and report results.

Preferred validation order:
1. `swift package plugin --allow-writing-to-package-directory swiftformat` (if package/plugin setup exists)
2. `swift package plugin swiftlint` or project lint command
3. `swift test`
4. any required `xcodebuild` build/test command for app integration

A task is done only when:
- implementation matches the current spec/plan/tasks artifacts
- formatting and lint expectations are satisfied
- relevant tests pass
- any known limitations or best-effort behaviors are documented

## Prompting guidance for Codex in this repo
When responding to prompts:
- restate the concrete objective briefly in working notes
- prefer scoped edits over broad rewrites
- inspect existing code before introducing new abstractions
- keep implementation incremental
- surface assumptions and edge cases early
- verify changes with commands whenever possible

If the user asks for research or architecture work, produce the spec/plan/tasks artifacts first unless they explicitly ask for direct coding.
