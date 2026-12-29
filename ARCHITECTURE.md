# From a user message to the transcript

The main-actor view model creates a user message and an empty assistant entry. It builds history from nonempty text, starts the engine stream and ignores events from superseded tasks. UI tool records retain the provider's actual string ID.

The provider consumes server-sent events and keeps buffers by block index. A tool call is emitted at the end of its block. A valid terminal reason and end-of-message signal are required to finish the turn. The engine checks that the requested IDs agree with those in the assistant history before performing any tool work.

The task group can finish in any order. Each returned result includes its own call ID. Within the run, the provider gets the assistant's tool requests followed by corresponding result blocks. A normal text turn finishes the loop. Cancellation, an incomplete provider stream and the step limit take separate paths.

On a Mac, verify two calls with the same tool name and different arguments, reverse their response order, interrupt streaming, start a fresh message immediately, then test key deletion and a missing or unsupported model ID.
