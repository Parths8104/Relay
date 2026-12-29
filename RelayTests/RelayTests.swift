import XCTest
@testable import Relay

private struct LoopingProvider: AgentProvider {
    func streamTurn(
        history: [ProviderMessage],
        tools: [AgentTool]
    ) -> AsyncThrowingStream<TurnEvent, Error> {
        AsyncThrowingStream { continuation in
            let toolCall = ProviderMessage.Block.toolUse(
                id: "calculator-call",
                name: "calculator",
                inputJSON: #"{"expression":"2+2"}"#
            )

            continuation.yield(
                .toolUse(
                    id: "calculator-call",
                    name: "calculator",
                    inputJSON: #"{"expression":"2+2"}"#
                )
            )

            continuation.yield(
                .turnEnded(
                    needsToolResults: true,
                    assistantBlocks: [toolCall]
                )
            )

            continuation.finish()
        }
    }
}

/// Tests focus on the deterministic, high-value seams: tools, the registry,
/// and agent-loop safety behavior.
final class RelayTests: XCTestCase {

    func testCalculatorEvaluatesExpression() async throws {
        let tool = CalculatorTool()
        let result = try await tool.run(
            arguments: ["expression": .string("12 * (3 + 4)")]
        )
        XCTAssertEqual(result, "84")
    }

    func testCalculatorHandlesMissingArgument() async throws {
        let tool = CalculatorTool()
        let result = try await tool.run(arguments: [:])
        XCTAssertTrue(result.contains("Error"))
    }

    func testRegistryRoutesByName() async {
        let registry = ToolRegistry(tools: [CalculatorTool()])
        let output = await registry.execute(
            name: "calculator",
            inputJSON: #"{"expression":"2+2"}"#
        )

        XCTAssertEqual(output, "4")
    }

    func testRegistryReportsUnknownToolAsText() async {
        let registry = ToolRegistry(tools: [CalculatorTool()])

        let output = await registry.execute(
            name: "nonexistent",
            inputJSON: "{}"
        )

        XCTAssertTrue(output.contains("no tool named"))
    }

    func testDateTimeToolReturnsNonEmpty() async throws {
        let tool = DateTimeTool()
        let result = try await tool.run(arguments: [:])

        XCTAssertFalse(result.isEmpty)
    }

    func testAgentEmitsStepLimitReached() async throws {
        let engine = AgentEngine(
            provider: LoopingProvider(),
            registry: ToolRegistry(tools: [CalculatorTool()]),
            maxSteps: 2
        )

        let history = [
            ProviderMessage(
                role: .user,
                blocks: [.text("Keep using the calculator.")]
            )
        ]

        var reachedLimit: Int?

        for try await event in engine.run(history: history) {
            if case let .stepLimitReached(maxSteps) = event {
                reachedLimit = maxSteps
            }
        }

        XCTAssertEqual(reachedLimit, 2)
    }
}

extension RelayTests {
    func testMalformedInputReturnsToolError() async throws {
        for expression in ["3 / 0", "(2 +", "x + 1", "2 3"] {
            let result = try await CalculatorTool().run(arguments: ["expression": .string(expression)])
            XCTAssertTrue(result.hasPrefix("Error"))
        }
    }

    func testDecimalPrecedence() async throws {
        let output = try await CalculatorTool().run(arguments: ["expression": .string("-2 + 3.5 × 2")])
        XCTAssertEqual(output, "5")
    }

    func testTruncatedStreamIsAnError() async throws {
        struct Incomplete: AgentProvider {
            func streamTurn(history: [ProviderMessage], tools: [AgentTool]) -> AsyncThrowingStream<TurnEvent, Error> {
                AsyncThrowingStream { continuation in continuation.finish() }
            }
        }
        let engine = AgentEngine(provider: Incomplete(), registry: ToolRegistry(tools: []))
        do {
            for try await _ in engine.run(history: []) { }
            XCTFail("An incomplete stream cannot count as a final answer.")
        } catch AgentError.decoding(_) { }
    }
}

extension RelayTests {
    func testFinalTurnCompletesOnce() async throws {
        struct Final: AgentProvider {
            func streamTurn(history: [ProviderMessage], tools: [AgentTool]) -> AsyncThrowingStream<TurnEvent, Error> {
                AsyncThrowingStream { continuation in
                    continuation.yield(.textDelta("Done"))
                    continuation.yield(.turnEnded(needsToolResults: false, assistantBlocks: [.text("Done")]))
                    continuation.finish()
                }
            }
        }
        let engine = AgentEngine(provider: Final(), registry: ToolRegistry(tools: []))
        var terminals = 0
        for try await event in engine.run(history: []) {
            if case .completed = event { terminals += 1 }
            if case .stepLimitReached = event { XCTFail("Unexpected limit") }
        }
        XCTAssertEqual(terminals, 1)
    }
}

extension RelayTests {
    func testConcurrentToolCardsMatchProviderID() {
        var message = ChatMessage(role: .assistant)
        message.toolCalls = [
            ToolCallRecord(id: "call_a", name: "calculator", arguments: "2+2"),
            ToolCallRecord(id: "call_b", name: "calculator", arguments: "3+3")
        ]
        message.finishTool(id: "call_a", result: "4")
        XCTAssertEqual(message.toolCalls[0].result, "4")
        XCTAssertNil(message.toolCalls[1].result)
        message.finishTool(id: "unknown", result: "ignore")
        XCTAssertNil(message.toolCalls[1].result)
        message.finishTool(id: "call_b", result: "6")
        XCTAssertEqual(message.toolCalls[1].result, "6")
    }
}
