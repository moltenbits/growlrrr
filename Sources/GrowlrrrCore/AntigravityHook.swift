import Foundation

/// Helpers for Antigravity's lifecycle hook protocol (`hooks.json`).
///
/// Antigravity sends camelCase JSON payloads on stdin (`conversationId`,
/// `hookEventName`, `terminationReason`, `fullyIdle`, `transcriptPath`,
/// `invocationNum`) and expects a JSON object on stdout for every hook run.
public enum AntigravityHook {
  public static let dismissStdoutResponse = "{}"

  private static let stopStdoutResponse = #"{"decision":"stop"}"#
  private static let maxTranscriptTailBytes: UInt64 = 4 * 1024 * 1024

  /// Extracts the conversation/session identifier from an Antigravity hook
  /// payload, preferring `conversationId` and falling back to `session_id`.
  public static func sessionId(from json: [String: Any]) -> String? {
    trimmedString(json["conversationId"]) ?? trimmedString(json["session_id"])
  }

  /// Extracts the hook event name from an Antigravity hook payload, preferring
  /// `hookEventName` and falling back to `hook_event_name`.
  public static func eventName(from json: [String: Any]) -> String? {
    trimmedString(json["hookEventName"]) ?? trimmedString(json["hook_event_name"])
  }

  /// Whether an Antigravity hook payload should produce a user notification.
  ///
  /// Skips stops cancelled by the user and stops where background work is still
  /// running (`fullyIdle == false`), unless execution terminated with an error.
  public static func shouldNotify(from json: [String: Any]) -> Bool {
    let reason = trimmedString(json["terminationReason"])
    if reason == "USER_CANCELED" {
      return false
    }
    if reason != "ERROR", boolValue(json["fullyIdle"]) == false {
      return false
    }
    return true
  }

  /// Whether an Antigravity `PreInvocation` hook should act as a prompt
  /// submission (clearing notifications and notifying adapters).
  ///
  /// Antigravity has no `UserPromptSubmit` hook; `PreInvocation` fires before
  /// every model call in a turn with a 0-indexed `invocationNum`. Only the
  /// first invocation (`0` or omitted) corresponds to a submitted prompt.
  public static func shouldDismiss(from json: [String: Any]) -> Bool {
    if let invocationNum = intValue(json["invocationNum"]), invocationNum > 0 {
      return false
    }
    return true
  }

  /// The JSON object `grrr hook notify --antigravity` prints to stdout.
  ///
  /// `Stop` hooks require a `decision` string (anything other than `"continue"`
  /// allows the loop to stop); other events expect `{}`.
  public static func stdoutResponse(forNotifyEvent eventName: String?) -> String {
    if eventName == nil || eventName == "Stop" {
      return stopStdoutResponse
    }
    return "{}"
  }

  /// Reads the latest assistant reply from an Antigravity `transcript.jsonl`
  /// file, stopping at the most recent `USER_INPUT` entry so a failed or empty
  /// turn never repeats an older reply.
  public static func lastAssistantMessage(atPath path: String) -> String? {
    let expanded = (path as NSString).expandingTildeInPath
    guard let handle = FileHandle(forReadingAtPath: expanded) else {
      return nil
    }
    defer { try? handle.close() }

    guard let fileSize = try? handle.seekToEnd(), fileSize > 0 else {
      return nil
    }

    let startOffset = fileSize > maxTranscriptTailBytes ? fileSize - maxTranscriptTailBytes : 0
    do {
      try handle.seek(toOffset: startOffset)
    } catch {
      return nil
    }

    guard var data = try? handle.readToEnd(), !data.isEmpty else {
      return nil
    }

    if startOffset > 0 {
      guard let newlineIndex = data.firstIndex(of: 0x0A) else {
        return nil
      }
      data = Data(data[data.index(after: newlineIndex)...])
    }

    return lastAssistantMessage(inTranscriptData: data)
  }

  /// Scans JSONL transcript bytes in reverse for the latest non-empty
  /// `PLANNER_RESPONSE` `content` in the current turn.
  public static func lastAssistantMessage(inTranscriptData data: Data) -> String? {
    let lines = data.split(separator: 0x0A, omittingEmptySubsequences: true)
    for line in lines.reversed() {
      guard let json = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
        let type = json["type"] as? String
      else {
        continue
      }

      if type == "USER_INPUT" {
        break
      }

      if type == "PLANNER_RESPONSE", let content = trimmedString(json["content"]) {
        return content
      }
    }
    return nil
  }

  private static func trimmedString(_ value: Any?) -> String? {
    guard let value = value as? String else { return nil }
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }

  private static func boolValue(_ value: Any?) -> Bool? {
    guard let number = value as? NSNumber,
      CFGetTypeID(number) == CFBooleanGetTypeID()
    else {
      return nil
    }
    return number.boolValue
  }

  private static func intValue(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber,
      CFGetTypeID(number) != CFBooleanGetTypeID()
    else {
      return nil
    }
    return number.intValue
  }
}
