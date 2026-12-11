/**
 * Server-side AI personalization context for aiProxy.
 */

/** Marks the start of the personalization block inside a system instruction. */
export const PROFILE_BLOCK_START = 'USER PERSONALIZATION DATA';

/** Marks the end of the personalization block (see PROFILE_BLOCK_START). */
export const PROFILE_BLOCK_END = '[PERSONALIZATION END]';

/** Fields read from the Firestore `user_profiles/{uid}` document. */
export interface AiProfileFields {
  displayName?: unknown;
  goals?: unknown;
  sensitivities?: unknown;
  lifestyle?: unknown;
  cycleSyncEnabled?: unknown;
  cyclePhase?: unknown;
  aiPreferences?: unknown;
  gutScore?: unknown;
  streak?: unknown;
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
  const name = typeof profile?.displayName === 'string' ? profile.displayName.trim() : '';
  const goals = cleanList(profile?.goals);
  const sensitivities = cleanList(profile?.sensitivities);
  const lifestyle = cleanList(profile?.lifestyle);
  const cycleSyncValue = profile?.cycleSyncEnabled;
  const cycleSyncEnabled = cycleSyncValue === true || cycleSyncValue === 1 ||
    (typeof cycleSyncValue === 'string' && ['true', '1'].includes(cycleSyncValue.trim().toLowerCase()));
  const cyclePhase = profile?.cyclePhase;
  const hasCyclePhase = cycleSyncEnabled && hasPhase(cyclePhase);

  if (!name && goals.length === 0 && sensitivities.length === 0 && lifestyle.length === 0 && !hasCyclePhase) {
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
  lines.push('CRITICAL LIVE PROFILE OVERRIDE: The settings below represent the user\'s ONLY live real-time profile choices. You MUST NEVER use past conversation summaries or earlier chat messages to infer or add sensitivities, goals, or traits that are NOT listed below.');

  if (name) {
    lines.push(`- User Name: ${name}`);
    lines.push('- Instruction: Address the user naturally by their name when appropriate (e.g. in greetings or supportive notes), without overusing it in every single sentence.');
  }

  if (sensitivities.length > 0) {
    lines.push('\n🚫 STRICT ALLERGY & SENSITIVITY EXCLUSIONS (MANDATORY):');
    lines.push(`- Active Exclusions: ${sensitivities.join(', ')}`);
    lines.push('- You MUST NOT suggest, recommend, title, pair, or swap any meal or ingredient containing these active items:');
    for (const s of sensitivities) {
      const key = s.trim().toLowerCase();
      const rule = sensitivityRules[key];
      if (rule) {
        lines.push(rule);
      } else {
        lines.push(`- ${s}: Exclude all ${s} ingredients and options from any suggestions.`);
      }
    }
  } else {
    lines.push('\n🚫 STRICT ALLERGY & SENSITIVITY EXCLUSIONS:');
    lines.push('- Active Sensitivities: None. The user has no active food allergies or sensitivities selected. Do NOT assume or list any sensitivities.');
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

  const gutScore = typeof profile?.gutScore === 'number' && profile.gutScore > 0 ? profile.gutScore : null;
  const streak = typeof profile?.streak === 'number' && profile.streak > 0 ? profile.streak : null;
  if (gutScore != null || streak != null) {
    lines.push('\n📊 USER HEALTH METRICS:');
    if (gutScore != null) {
      lines.push(`- User's Overall GutScore: ${gutScore}/100 (User's personal historical profile metric; distinct from the food's intrinsic quality rating).`);
    }
    if (streak != null) lines.push(`- Active Streak: ${streak} day${streak === 1 ? '' : 's'}`);
  }

  const aiPrefs = profile?.aiPreferences as Record<string, unknown> | undefined;
  if (aiPrefs && typeof aiPrefs === 'object') {
    const detailLevel = typeof aiPrefs.detailLevel === 'string' ? aiPrefs.detailLevel.trim() : '';
    const tone = typeof aiPrefs.tone === 'string' ? aiPrefs.tone.trim() : '';
    const standingNotes = typeof aiPrefs.standingNotes === 'string' ? aiPrefs.standingNotes.trim() : '';

    if (detailLevel || tone || standingNotes) {
      lines.push('\n⚙️ USER RESPONSE PREFERENCES:');
      if (detailLevel) lines.push(`- Detail Level: ${detailLevel}`);
      if (tone) lines.push(`- Tone: ${tone}`);
      if (standingNotes) lines.push(`- Standing Instructions: ${standingNotes}`);
    }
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
