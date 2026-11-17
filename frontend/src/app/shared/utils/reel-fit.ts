/**
 * A player this close to 9:16 (0.5625) crops a negligible sliver, so it still
 * fills the vertical player edge-to-edge. Anything wider (landscape, square)
 * switches to "contain" so the full frame survives, per the Reels design
 * decision to never crop content away just to force a 9:16 shape.
 */
export const REEL_COVER_MAX_RATIO = 0.62;

export type ReelFitMode = 'cover' | 'contain';

/** `width`/`height` are the processed reel's dimensions; null falls back to the historical 9:16 cover behaviour. */
export function reelFitMode(width: number | null | undefined, height: number | null | undefined): ReelFitMode {
  if (!width || !height) return 'cover';
  return width / height <= REEL_COVER_MAX_RATIO ? 'cover' : 'contain';
}
