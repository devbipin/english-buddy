import type { TeacherTurnOut, TurnRequest } from "../schema.js";

/** Errors a provider may raise, mapped to HTTP statuses by the app. */
export class ProviderError extends Error {
  constructor(
    public readonly kind: "rate_limited" | "auth" | "overloaded" | "bad_output" | "refused" | "upstream",
    message: string,
  ) {
    super(message);
  }
}

/**
 * Provider-independent interface. Add a new AI provider by implementing this and
 * registering it in providers/index.ts. The provider must return a TeacherTurnOut.
 */
export interface TeacherProvider {
  readonly name: string;
  generateTurn(req: TurnRequest): Promise<TeacherTurnOut>;
  /** Marathi sentence → simple English sentence. Optional: providers without it return 501. */
  translate?(marathi: string): Promise<string>;
}
