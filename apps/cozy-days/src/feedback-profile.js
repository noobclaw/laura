// Presentation-only values; never used for rewards, timing or collision rules.
export function streakProfile(count) {
  const tier = count >= 8 ? 3 : count >= 5 ? 2 : 1;
  return { tier, fontSize: [16,20,24][tier-1], scale: [1.04,1.12,1.22][tier-1],
    particles: [4,8,12][tier-1], pitch: [1,1.1892,1.4983][tier-1],
    vibration: [8,12,18][tier-1] };
}
export const VICTORY_PARTICLES = 32;
export const neighborNoteKey = stage => `neighborNote${Math.abs(Math.trunc(stage || 1)-1)%3+1}`;
