import { describe, expect, it } from "vitest";
import { chatListTime } from "./chat-time";

const now = new Date(2026, 11, 1, 18, 30); // Tue 1 Dec 2026, 6:30 pm

describe("chatListTime", () => {
  it("shows the clock time for today", () => {
    expect(chatListTime(new Date(2026, 11, 1, 16, 5), "en", now)).toBe("4:05 PM");
  });
  it("says Yesterday for the previous day", () => {
    expect(chatListTime(new Date(2026, 10, 30, 23, 59), "en", now)).toBe("Yesterday");
  });
  it("shows the weekday within a week", () => {
    expect(chatListTime(new Date(2026, 10, 27, 9, 0), "en", now)).toBe("Fri");
  });
  it("shows a short date for older messages", () => {
    expect(chatListTime(new Date(2026, 9, 2, 9, 0), "en", now)).toBe("10/2/26");
  });
});
