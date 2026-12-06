/**
 * In-memory limits (single server instance). They protect the parent's AI bill:
 * a per-device per-minute rate, a per-device daily cap and a global daily cap.
 */
export class Limiter {
  private minute = new Map<string, number[]>();
  private daily = new Map<string, number>();
  private globalCount = 0;
  private day = "";

  constructor(
    private readonly perMinute: number,
    private readonly perDay: number,
    private readonly globalPerDay: number,
    private readonly now: () => number = Date.now,
  ) {}

  private rollDay() {
    const d = new Date(this.now()).toISOString().slice(0, 10);
    if (d !== this.day) {
      this.day = d;
      this.daily.clear();
      this.globalCount = 0;
    }
  }

  /** Returns null if allowed (and counts it), otherwise the reason. */
  take(key: string): null | "rate_limited" | "daily_limit" {
    this.rollDay();
    const t = this.now();
    const recent = (this.minute.get(key) ?? []).filter((x) => t - x < 60_000);
    if (recent.length >= this.perMinute) {
      this.minute.set(key, recent);
      return "rate_limited";
    }
    if ((this.daily.get(key) ?? 0) >= this.perDay || this.globalCount >= this.globalPerDay) return "daily_limit";
    recent.push(t);
    this.minute.set(key, recent);
    this.daily.set(key, (this.daily.get(key) ?? 0) + 1);
    this.globalCount++;
    return null;
  }
}
