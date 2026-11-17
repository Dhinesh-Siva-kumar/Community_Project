/// A player this close to 9:16 (0.5625) crops a negligible sliver, so it
/// still fills the vertical player edge-to-edge. Anything wider (landscape,
/// square) switches to [ReelFitMode.contain] so the full frame survives,
/// per the Reels design decision to never crop content away just to force a
/// 9:16 shape. Mirrors frontend/src/app/shared/utils/reel-fit.ts.
const double kReelCoverMaxRatio = 0.62;

enum ReelFitMode { cover, contain }

/// [width]/[height] are the processed reel's dimensions; null falls back to
/// the historical 9:16 cover behaviour.
ReelFitMode reelFitMode(int? width, int? height) {
  if (width == null || height == null || height == 0) return ReelFitMode.cover;
  return width / height <= kReelCoverMaxRatio ? ReelFitMode.cover : ReelFitMode.contain;
}
