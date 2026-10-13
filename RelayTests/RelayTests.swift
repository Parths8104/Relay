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
