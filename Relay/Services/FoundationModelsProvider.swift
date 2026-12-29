import Foundation

// Optional, text-only adapter. Enable explicitly with a compatible Apple SDK.
#if RELAY_LOCAL && canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, macOS 26.0, *)
struct FoundationModelsProvider: AgentProvider {
    func streamTurn(
        history: [ProviderMessage],
        tools: [AgentTool]
    ) -> AsyncThrowingStream<TurnEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    // Flatten provider history into a single prompt. (Tool use
                    // here would be wired through FoundationModels' own Tool
                    // protocol; kept text-only for a clear, compiling baseline.)
                    let prompt = history
                        .flatMap { msg in
                            msg.blocks.compactMap { block -> String? in
                                if case let .text(t) = block { return t }
                                return nil
                            }
                        }
                        .joined(separator: "\n")

                    let session = LanguageModelSession()
                    let response = session.streamResponse(to: prompt)
                    var previous = ""
                    for try await partial in response {
                        let text = partial.content
                        guard text.hasPrefix(previous) else {
                            throw AgentError.decoding("Unexpected snapshot revision")
                        }
                        continuation.yield(.textDelta(String(text.dropFirst(previous.count))))
                        previous = text
                    }
                    continuation.yield(.turnEnded(
                        needsToolResults: false,
                        assistantBlocks: [.text(previous)]
                    ))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
#endif
