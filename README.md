# Relay

Relay is a SwiftUI chat client that streams model output and displays calls to a calculator and a local date/time tool. Its core is an asynchronous loop over provider events. The cloud provider sends conversation text and tool outputs to Anthropic.

## Open the project

1. Open `Relay.xcodeproj` on a Mac with Xcode and an iOS 17 or newer simulator. Choose the shared Relay scheme and an iPhone destination.
2. Press Command-U to run the included XCTest suite. These tests use local tools and fixture providers. They need no account key.
3. Run the app. In Settings, enter an Anthropic model ID available to your account and save a development API key. The model ID is stored in app preferences and the key in Keychain.
4. Ask “What is 12 × (3 + 4), and what is today's date?” Check whether the calculator returns 84 and the time tool shows the simulator's local clock. Try Stop while a response streams.

The project and Swift syntax were checked on Linux. Xcode compilation, XCTest results, Keychain behavior and live responses still require Apple hardware or the included macOS CI job.

## Reading the source

- `Relay/Services/AnthropicProvider.swift` reassembles streamed text and fragmented tool arguments by content block index.
- `Relay/Services/AgentEngine.swift` checks turn completion, executes tools concurrently and returns results by call ID. A six-turn limit bounds the loop.
- `Relay/ViewModels/ChatViewModel.swift` owns UI state on the main actor. Each response has an active ID so late events from a cancelled task cannot close the next response.
- `Relay/Tools/CalculatorTool.swift` parses signed decimal arithmetic with parentheses. Unsupported input returns an error.

## Scope

The default build uses the cloud provider. The optional `RELAY_LOCAL` adapter is text-only, requires a compatible Foundation Models SDK and still needs device validation. It is excluded from the default build. Conversation history is in memory. Subsequent user turns use the visible text, with structured tool blocks retained inside the active run only. This is a personal development app. Do not distribute a shared provider key.

[Architecture](ARCHITECTURE.md) · [MIT license](LICENSE)
