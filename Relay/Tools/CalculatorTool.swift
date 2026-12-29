import Foundation

/// Evaluates an arithmetic expression. A clean example of a deterministic tool:
/// the model is bad at exact math, so it delegates instead of hallucinating.
struct CalculatorTool: AgentTool {
    let name = "calculator"
    let description = "Evaluate a basic arithmetic expression, e.g. '12 * (3 + 4)'."
    var inputSchema: JSONSchema {
        JSONSchema(
            properties: [
                "expression": .init(
                    type: "string",
                    description: "The arithmetic expression to evaluate."
                )
            ],
            required: ["expression"]
        )
    }

    func run(arguments: [String: JSONValue]) async throws -> String {
        guard let expr = arguments["expression"]?.stringValue else {
            return "Error: missing 'expression'."
        }
        guard expr.utf8.count <= 256 else { return "Error: expression too long." }
        do {
            var parser = Arithmetic(input: Array(expr))
            let value = try parser.expression()
            parser.skipSpaces()
            guard parser.position == parser.input.count, value.isFinite else {
                throw Arithmetic.Invalid.input
            }
            return String(format: "%.12g", locale: Locale(identifier: "en_US_POSIX"), value)
        } catch {
            return "Error: invalid arithmetic expression."
        }
    }
}

private struct Arithmetic {
    enum Invalid: Error { case input }
    let input: [Character]
    var position = 0

    mutating func skipSpaces() {
        while position < input.count && input[position].isWhitespace { position += 1 }
    }

    mutating func take(_ token: Character) -> Bool {
        skipSpaces()
        guard position < input.count, input[position] == token else { return false }
        position += 1
        return true
    }

    mutating func expression() throws -> Double {
        var value = try product()
        while true {
            if take("+") { value += try product() }
            else if take("-") { value -= try product() }
            else { return value }
        }
    }

    mutating func product() throws -> Double {
        var value = try atom()
        while true {
            if take("*") || take("×") { value *= try atom() }
            else if take("/") || take("÷") {
                let divisor = try atom()
                guard divisor != 0 else { throw Invalid.input }
                value /= divisor
            } else { return value }
        }
    }

    mutating func atom() throws -> Double {
        if take("-") { return -(try atom()) }
        if take("+") { return try atom() }
        if take("(") {
            let value = try expression()
            guard take(")") else { throw Invalid.input }
            return value
        }
        let start = position
        while position < input.count && (input[position].isNumber || input[position] == ".") {
            position += 1
        }
        guard let value = Double(String(input[start..<position])) else { throw Invalid.input }
        return value
    }
}
