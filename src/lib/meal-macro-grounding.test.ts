import { describe, expect, it } from "vitest";
import { exactCommonFood, groundLogMealActionsFast } from "./meal-macro-grounding";

describe("exactCommonFood", () => {
  it("uses the USDA serving for a counted staple", () => {
    const egg = exactCommonFood("2 eggs");
    expect(egg?.calories).toBe(156);
    expect(egg?.protein).toBe(12);
  });

  it("does not treat a composed meal as a single staple", () => {
    expect(exactCommonFood("chipotle chicken burrito")).toBeNull();
    expect(exactCommonFood("chicken caesar salad")).toBeNull();
  });

  it("keeps a cooking word on a single staple", () => {
    const chicken = exactCommonFood("grilled chicken breast");
    expect(chicken?.calories).toBe(165);
    expect(chicken?.protein).toBe(31);
  });
});

describe("groundLogMealActionsFast", () => {
  it("replaces guessed macros with the fast lookup", async () => {
    const actions = [
      {
        type: "log_meal",
        payload: { name: "Chipotle chicken burrito", calories: 400, protein: 20, carbs: 30, fat: 10 },
      },
    ];
    const notes = await groundLogMealActionsFast(actions, async () => ({
      calories: 665,
      protein: 32,
      carbs: 64,
      fat: 24,
      source: "cache(web-grounding)",
    }));
    expect(actions[0].payload.calories).toBe(665);
    expect(actions[0].payload.protein).toBe(32);
    expect(actions[0].payload.macroSource as string).toBe("cache(web-grounding)");
    expect(notes[0]).toContain("665 cal");
  });
});
