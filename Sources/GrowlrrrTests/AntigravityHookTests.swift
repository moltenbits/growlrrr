import Foundation
import GrowlrrrCore
import XCTest

final class AntigravityHookTests: XCTestCase {
  // MARK: - Payload fields

  func testSessionIdPrefersConversationIdAndFallsBackToSessionId() {
    XCTAssertEqual(
      AntigravityHook.sessionId(from: [
        "conversationId": "conv-123",
        "session_id": "legacy-456",
      ]),
      "conv-123")
    XCTAssertEqual(AntigravityHook.sessionId(from: ["session_id": "legacy-456"]), "legacy-456")
    XCTAssertNil(AntigravityHook.sessionId(from: ["conversationId": "  \n "]))
    XCTAssertNil(AntigravityHook.sessionId(from: [:]))
  }

  func testEventNamePrefersCamelCaseHookEventName() {
    XCTAssertEqual(
      AntigravityHook.eventName(from: ["hookEventName": "Stop", "hook_event_name": "Other"]),
      "Stop")
    XCTAssertEqual(AntigravityHook.eventName(from: ["hook_event_name": "Stop"]), "Stop")
    XCTAssertNil(AntigravityHook.eventName(from: [:]))
  }

  // MARK: - Filtering

  func testShouldNotifySkipsUserCanceledAndNonIdleStops() {
    XCTAssertTrue(
      AntigravityHook.shouldNotify(from: [
        "hookEventName": "Stop",
        "terminationReason": "NO_TOOL_CALL",
        "fullyIdle": true,
      ]))
    XCTAssertTrue(
      AntigravityHook.shouldNotify(from: [
        "hookEventName": "Stop",
        "terminationReason": "NO_TOOL_CALL",
      ]))
    XCTAssertTrue(
      AntigravityHook.shouldNotify(from: [
        "hookEventName": "Stop",
        "terminationReason": "NO_TOOL_CALL",
        "fullyIdle": true,
        "continuationActive": true,
      ]))
    XCTAssertFalse(
      AntigravityHook.shouldNotify(from: [
        "hookEventName": "Stop",
        "terminationReason": "USER_CANCELED",
        "fullyIdle": true,
      ]))
    XCTAssertFalse(
      AntigravityHook.shouldNotify(from: [
        "hookEventName": "Stop",
        "terminationReason": "NO_TOOL_CALL",
        "fullyIdle": false,
      ]))
    // An error should still notify even if background work was pending.
    XCTAssertTrue(
      AntigravityHook.shouldNotify(from: [
        "hookEventName": "Stop",
        "terminationReason": "ERROR",
        "fullyIdle": false,
      ]))
  }

  func testShouldDismissOnlyActsOnFirstInvocationOfATurn() {
    XCTAssertTrue(
      AntigravityHook.shouldDismiss(from: [
        "hookEventName": "PreInvocation",
        "invocationNum": 0,
      ]))
    XCTAssertTrue(
      AntigravityHook.shouldDismiss(from: [
        "hookEventName": "PreInvocation"
      ]))
    XCTAssertFalse(
      AntigravityHook.shouldDismiss(from: [
        "hookEventName": "PreInvocation",
        "invocationNum": 1,
      ]))
    XCTAssertFalse(
      AntigravityHook.shouldDismiss(from: [
        "hookEventName": "PreInvocation",
        "invocationNum": 5,
      ]))
    XCTAssertTrue(AntigravityHook.shouldDismiss(from: [:]))
  }

  // MARK: - Stdout responses

  func testStdoutResponsesAreValidJSON() throws {
    let stopResponse = AntigravityHook.stdoutResponse(forNotifyEvent: "Stop")
    let stopJSON = try XCTUnwrap(
      try JSONSerialization.jsonObject(with: Data(stopResponse.utf8)) as? [String: Any])
    XCTAssertEqual(stopJSON["decision"] as? String, "stop")

    XCTAssertEqual(AntigravityHook.stdoutResponse(forNotifyEvent: nil), stopResponse)
    XCTAssertEqual(AntigravityHook.stdoutResponse(forNotifyEvent: "PostInvocation"), "{}")
    XCTAssertEqual(AntigravityHook.stdoutResponse(forNotifyEvent: "PreInvocation"), "{}")
    XCTAssertEqual(AntigravityHook.dismissStdoutResponse, "{}")
  }

  // MARK: - Transcript parsing

  func testLastAssistantMessageReadsFinalPlannerResponseInCurrentTurn() {
    let lines = [
      #"{"type":"USER_INPUT","content":"First prompt"}"#,
      #"{"type":"PLANNER_RESPONSE","content":"First reply."}"#,
      #"{"type":"USER_INPUT","content":"Second prompt"}"#,
      #"{"type":"SYSTEM_MESSAGE","content":"Notice"}"#,
      #"{"type":"PLANNER_RESPONSE","tool_calls":[{"name":"read_file"}]}"#,
      #"{"type":"GENERIC","content":"file contents"}"#,
      #"{"type":"PLANNER_RESPONSE","content":"All done and verified."}"#,
    ].joined(separator: "\n")

    XCTAssertEqual(
      AntigravityHook.lastAssistantMessage(inTranscriptData: Data(lines.utf8)),
      "All done and verified.")
  }

  func testLastAssistantMessageDoesNotLeakPreviousTurnReply() {
    let lines = [
      #"{"type":"USER_INPUT","content":"First prompt"}"#,
      #"{"type":"PLANNER_RESPONSE","content":"Previous reply."}"#,
      #"{"type":"USER_INPUT","content":"Second prompt"}"#,
      #"{"type":"SYSTEM_MESSAGE","content":"Error notice"}"#,
      #"{"type":"PLANNER_RESPONSE","tool_calls":[{"name":"run_command"}]}"#,
    ].joined(separator: "\n")

    XCTAssertNil(AntigravityHook.lastAssistantMessage(inTranscriptData: Data(lines.utf8)))
  }

  func testLastAssistantMessageSkipsWhitespaceContentAndMalformedLines() {
    let lines = [
      #"{"type":"USER_INPUT","content":"Prompt"}"#,
      #"{"type":"PLANNER_RESPONSE","content":"Useful reply."}"#,
      #"not valid json {"#,
      #"{"type":"PLANNER_RESPONSE","content":"   \n\t  "}"#,
    ].joined(separator: "\n")

    XCTAssertEqual(
      AntigravityHook.lastAssistantMessage(inTranscriptData: Data(lines.utf8)),
      "Useful reply.")
  }

  func testLastAssistantMessageHandlesUnicodeLineSeparatorInsideJSON() {
    let line = "{\"type\":\"PLANNER_RESPONSE\",\"content\":\"Before\u{2028}After\"}"
    XCTAssertEqual(
      AntigravityHook.lastAssistantMessage(inTranscriptData: Data(line.utf8)),
      "Before\u{2028}After")
  }

  func testLastAssistantMessageReadsFromFilePathAndReturnsNilWhenMissing() throws {
    let tempDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("growlrrr-agy-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let transcript = tempDir.appendingPathComponent("transcript.jsonl")
    let contents = """
      {"type":"USER_INPUT","content":"Run tests"}
      {"type":"PLANNER_RESPONSE","content":"All 182 tests passed."}
      """
    try contents.write(to: transcript, atomically: true, encoding: .utf8)

    XCTAssertEqual(
      AntigravityHook.lastAssistantMessage(atPath: transcript.path),
      "All 182 tests passed.")
    XCTAssertNil(
      AntigravityHook.lastAssistantMessage(
        atPath: tempDir.appendingPathComponent("missing.jsonl").path))
  }

  // MARK: - Notification content resolution

  func testAntigravityStopUsesTranscriptMessageUnderWaitingSubtitle() {
    var queriedPath: String?
    let content = HookNotificationContentResolver.content(
      from: [
        "hookEventName": "Stop",
        "conversationId": "conv-42",
        "terminationReason": "NO_TOOL_CALL",
        "fullyIdle": true,
        "transcriptPath": "/tmp/transcript.jsonl",
      ],
      agent: .antigravity,
      transcriptMessageReader: { path in
        queriedPath = path
        return "Implemented Antigravity hooks.\nAll tests pass."
      })

    XCTAssertEqual(queriedPath, "/tmp/transcript.jsonl")
    XCTAssertEqual(content.subtitle, "Antigravity is waiting for your input")
    XCTAssertEqual(content.subtitle(conversationName: "Support Antigravity"), "Support Antigravity")
    XCTAssertEqual(content.message, "Implemented Antigravity hooks. All tests pass.")
    XCTAssertEqual(content.sessionId, "conv-42")
  }

  func testAntigravityStopWithoutTranscriptMessageShowsWaitingLine() {
    let content = HookNotificationContentResolver.content(
      from: [
        "hookEventName": "Stop",
        "conversationId": "conv-42",
        "terminationReason": "NO_TOOL_CALL",
        "transcriptPath": "/tmp/empty.jsonl",
      ],
      agent: .antigravity,
      transcriptMessageReader: { _ in nil })

    XCTAssertNil(content.subtitle)
    XCTAssertEqual(content.subtitle(conversationName: "Support Antigravity"), "Support Antigravity")
    XCTAssertEqual(content.message, "Antigravity is waiting for your input")
    XCTAssertEqual(content.sessionId, "conv-42")
  }

  func testAntigravityErrorStopShowsErrorMessageOverTranscript() {
    let content = HookNotificationContentResolver.content(
      from: [
        "hookEventName": "Stop",
        "conversationId": "conv-42",
        "terminationReason": "ERROR",
        "error": "Model request timed out\nplease retry",
        "transcriptPath": "/tmp/transcript.jsonl",
      ],
      agent: .antigravity,
      transcriptMessageReader: { _ in "Earlier assistant message" })

    XCTAssertEqual(content.subtitle, "Antigravity stopped with an error")
    XCTAssertEqual(content.subtitle(conversationName: "Support Antigravity"), "Support Antigravity")
    XCTAssertEqual(content.message, "Model request timed out please retry")
    XCTAssertEqual(content.sessionId, "conv-42")
  }

  func testAntigravityErrorStopWithoutErrorTextFallsBackCleanly() {
    let content = HookNotificationContentResolver.content(
      from: [
        "hookEventName": "Stop",
        "conversationId": "conv-42",
        "terminationReason": "ERROR",
        "error": "",
      ],
      agent: .antigravity,
      transcriptMessageReader: { _ in nil })

    XCTAssertNil(content.subtitle)
    XCTAssertEqual(content.subtitle(conversationName: "Support Antigravity"), "Support Antigravity")
    XCTAssertEqual(content.message, "Antigravity stopped with an error")
  }
}
