/**
 * Server-side AI personalization context for aiProxy.
 */

/** Marks the start of the personalization block inside a system instruction. */
export const PROFILE_BLOCK_START = 'USER PERSONALIZATION DATA';

/** Marks the end of the personalization block (see PROFILE_BLOCK_START). */
export const PROFILE_BLOCK_END = '[PERSONALIZATION END]';

/** Fields read from the Firestore `user_profiles/{uid}` document. */
export interface AiProfileFields {
  goals?: unknown;
  sensitivities?: unknown;
  lifestyle?: unknown;
  cycleSyncEnabled?: unknown;
  cyclePhase?: unknown;
  aiPreferences?: unknown;
}

function cleanList(value: unknown): string[] {
  let list = value;
  if (typeof list === 'string') {
    try {
      list = JSON.parse(list) as unknown;
    } catch {
      return [];
    }
  }
  if (!Array.isArray(list)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const entry of list) {
    if (typeof entry !== 'string') continue;
    const trimmed = entry.trim();
    if (!trimmed || seen.has(trimmed.toLowerCase())) continue;
    seen.add(trimmed.toLowerCase());
    out.push(trimmed);
  }
  return out.sort((a, b) => a.toLowerCase().localeCompare(b.toLowerCase()));
}

function hasPhase(phase: unknown): boolean {
  if (typeof phase !== 'string') return false;
  const normalized = phase.trim().toLowerCase();
  return normalized.length > 0 && !['not specified', 'unknown', 'null', 'string'].includes(normalized);
}

/**
 * Builds the canonical personalization block for a user profile in clean Markdown.
 */
export function buildAiProfileBlock(profile: AiProfileFields | null | undefined): string {
  const goals = cleanList(profile?.goals);
  const sensitivities = cleanList(profile?.sensitivities);
  const lifestyle = cleanList(profile?.lifestyle);
  const cycleSyncValue = profile?.cycleSyncEnabled;
  const cycleSyncEnabled = cycleSyncValue === true || cycleSyncValue === 1 ||
    (typeof cycleSyncValue === 'string' && ['true', '1'].includes(cycleSyncValue.trim().toLowerCase()));
  const cyclePhase = profile?.cyclePhase;
  const hasCyclePhase = cycleSyncEnabled && hasPhase(cyclePhase);

  if (goals.length === 0 && sensitivities.length === 0 && lifestyle.length === 0 && !hasCyclePhase) {
    return '';
  }

  const sensitivityRules: Record<string, string> = {
    'dairy': '- Dairy: Exclude milk, cheese, butter, cream, whey, and yogurt from all titles and suggestions. NEVER name a dish "Greek Yogurt" or "Cheese" in titles unless explicitly titled "Dairy-Free Coconut Yogurt". Do NOT use 🥛/🧀 emojis.',
    'gluten': '- Gluten: Exclude wheat, barley, rye, and standard pasta/bread.',
    'sugar': '- Sugar: Avoid high-added-sugar ingredients, syrups, and sweetened choices.',
    'seed oils': '- Seed oils: Exclude canola, soybean, corn, and sunflower oils.',
    'artificial dyes': '- Artificial dyes: Exclude artificial food dyes and dyed items.',
    'fast food': '- Fast food: Exclude fast-food items and deep-fried foods.',
    'spicy foods': '- Spicy foods: Exclude chilies, hot peppers, and spicy sauces.',
    'peanuts': '- Peanuts: Exclude peanuts, peanut butter, and peanut oil. Do NOT use 🥜 emojis.',
    'tree nuts': '- Tree nuts: Exclude almonds, almond milk, almond flour, almond butter, walnuts, cashews, cashew milk, pecans, hazelnuts, pistachios, macadamia nuts, and pine nuts. Do NOT use 🥜 emojis.',
    'shellfish': '- Shellfish: Exclude shrimp, crab, lobster, and shellfish. Do NOT use 🦐 emojis.',
    'eggs': '- Eggs: Exclude whole eggs, egg whites, egg noodles, mayonnaise, and egg ingredients. Do NOT use 🍳 emojis.',
    'soy': '- Soy: Exclude tofu, edamame, soy milk, soy sauce, and soy lecithin.',
    'fish': '- Fish: Exclude finfish, salmon, tuna, and fish items. Do NOT use 🐟 emojis.',
    'sesame': '- Sesame: Exclude sesame seeds, tahini, and sesame oil.',
  };

  const lines: string[] = [];
  lines.push('### ACTIVE USER PERSONALIZATION & CONSTRAINTS:');

  if (sensitivities.length > 0) {
    lines.push('\n🚫 STRICT ALLERGY & SENSITIVITY EXCLUSIONS (MANDATORY):');
    lines.push('1. You MUST NOT suggest, recommend, title, pair, or swap any meal or ingredient containing the following items:');
    lines.push('2. CRITICAL CONFLICT RULE: If the user scans or submits a food containing any of these active sensitivity items (e.g. wheat bun when Gluten is active, or deep-fried food when Fast Food is active):');
    lines.push('   - Under "One thing to consider", you MUST explicitly warn: "This item contains [Ingredient/Preparation], which conflicts with your active [Sensitivity] preference."');
    lines.push('   - Under "Would I swap anything?", you MUST NOT say "keep it as it is". Instead, recommend a fully compliant alternative excluding the sensitivity item.');
    for (const s of sensitivities) {
      const key = s.trim().toLowerCase();
      const rule = sensitivityRules[key];
      if (rule) {
        lines.push(rule);
      } else {
        lines.push(`- ${s}: Exclude all ${s} ingredients and options from any suggestions.`);
      }
    }
  }

  if (goals.length > 0) {
    lines.push('\n🎯 ACTIVE USER GOALS:');
    lines.push(`- Selected Goals: ${goals.join(', ')}`);
    lines.push('- Instruction: In 1 short conversational sentence, naturally connect the meal recommendation to one of these active goals.');
  }

  if (lifestyle.length > 0) {
    lines.push('\n🧘 LIFESTYLE & TRAITS:');
    lines.push(`- Selected Traits: ${lifestyle.join(', ')}`);
    lines.push('- Instruction: Tailor the meal idea and tone to fit this daily context without assuming unstated training schedules.');
  }

  if (hasCyclePhase) {
    const phaseKey = String(cyclePhase).toLowerCase();
    const phaseFocus = phaseKey.includes('menstrual')
      ? 'iron-rich foods, vitamin C, hydration, and replenishing nutrients'
      : phaseKey.includes('follicular')
      ? 'balanced energy, protein, fiber, and nutrient variety'
      : phaseKey.includes('ovulatory')
      ? 'colorful fruits, vegetables, antioxidants, and balanced nutrition'
      : phaseKey.includes('luteal')
      ? 'magnesium-rich foods, fiber, satisfying meals, and managing cravings'
      : 'balanced phase-aware nutrition';

    lines.push('\n🌙 BODY RHYTHM / CYCLE SYNC:');
    lines.push(`- Active Phase: ${cyclePhase}`);
    lines.push(`- Phase Nutritional Focus: ${phaseFocus}`);
    lines.push(`- Instruction: Include 1 concise sentence explicitly mentioning "${cyclePhase}" by name and connecting the food choice to ${phaseFocus} without making false medical or hormonal claims.`);
  }

  const blockText = lines.join('\n');
  return `\n${PROFILE_BLOCK_START} (explicit user selections):\n${blockText}\n${PROFILE_BLOCK_END}`;
}

/**
 * Injects (or refreshes) the personalization block in a system instruction.
 */
export function mergeProfileIntoSystem(systemInstruction: string, profileBlock: string): string {
  const existing = systemInstruction ?? '';
  if (!profileBlock) return existing;

  const blockPattern = new RegExp(
    `${PROFILE_BLOCK_START}[\\s\\S]*?${PROFILE_BLOCK_END}\\n?`,
    'g',
  );
  if (blockPattern.test(existing)) {
    return existing.replace(blockPattern, `${profileBlock}\n`);
  }
  if (existing.trim().length === 0) return `${profileBlock}\n`;
  return `${existing.trimEnd()}\n\n${profileBlock}\n`;
}
