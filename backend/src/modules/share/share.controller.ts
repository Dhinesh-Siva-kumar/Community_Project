import { Request, Response, NextFunction } from 'express';
import * as shareService from './share.service';
import type { ShareData } from './share.service';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { storage, publicRefFromPath } from '../../services/storage';

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function resolveAssetUrl(pathOrUrl: string | null, assetBaseOrigin: string): string | null {
  if (!pathOrUrl) return null;
  if (/^https?:\/\//i.test(pathOrUrl)) return pathOrUrl;
  if (pathOrUrl.startsWith('//')) return `https:${pathOrUrl}`;
  const clean = pathOrUrl.startsWith('/') ? pathOrUrl : `/${pathOrUrl}`;
  // With object storage, point crawlers straight at the file instead of the redirect.
  const ref = publicRefFromPath(clean);
  const direct = ref ? storage.publicUrl(ref.key) : null;
  return direct ?? `${assetBaseOrigin}${clean}`;
}

function safeOrigin(urlLike: string, fallbackOrigin: string): string {
  try {
    return new URL(urlLike).origin;
  } catch {
    try {
      return new URL(urlLike, fallbackOrigin).origin;
    } catch {
      return fallbackOrigin;
    }
  }
}

function looksLikeCrawler(userAgent: string): boolean {
  return /(facebookexternalhit|facebot|twitterbot|xbot|linkedinbot|slackbot|telegrambot|whatsapp|discordbot|googlebot|bingbot|pinterest|crawler|spider|preview)/i.test(userAgent);
}

/**
 * Renders one entity's OG/Twitter-meta share page and sends it. Shared by
 * every `*SharePage` handler below (post/job/business/community/event) so
 * the HTML template, crawler detection, and redirect mechanics are written
 * once — each handler only supplies the `ShareData` and a `/share/<type>/:id`
 * request path for the canonical URL.
 *
 * A crawler (WhatsApp/Facebook/Slack/etc. unfurling the link) gets just the
 * static meta tags, no redirect, so link previews render correctly. A human
 * visitor additionally gets a `<meta refresh>` + JS redirect straight into
 * the Angular SPA at `redirectPath` — never left sitting on this page.
 */
function renderSharePage(req: Request, res: Response, sharePathPrefix: string, shared: ShareData): void {
  // The Host header is client-controlled: only trust it when it names one of
  // our configured hosts, otherwise canonical/og URLs could be poisoned.
  const host = req.get('host');
  const trustedHosts = new Set(
    [env.APP_URL, env.FRONTEND_URL, ...env.CORS_ORIGIN].map((u) => {
      try { return new URL(u).host; } catch { return ''; }
    }),
  );
  const requestOrigin = host && trustedHosts.has(host)
    ? `${req.protocol}://${host}`
    : safeOrigin(env.APP_URL, 'http://localhost:3000');
  const frontendOrigin = safeOrigin(env.FRONTEND_URL, requestOrigin);
  const assetBaseOrigin = safeOrigin(env.APP_URL, requestOrigin);
  const sharePageUrl = `${requestOrigin}${sharePathPrefix}/${shared.id}`;
  const redirectUrl = `${frontendOrigin}${shared.redirectPath}`;
  const crawlerRequest = looksLikeCrawler((req.get('user-agent') ?? '').toLowerCase());

  const imageUrl = resolveAssetUrl(shared.image, assetBaseOrigin);
  const secureImageUrl = imageUrl && imageUrl.startsWith('https://') ? imageUrl : null;
  const videoUrl = resolveAssetUrl(shared.video?.path ?? null, assetBaseOrigin);
  const redirectMetaTag = crawlerRequest ? '' : `<meta http-equiv="refresh" content="0;url=${escapeHtml(redirectUrl)}" />`;
  const redirectScript = crawlerRequest
    ? ''
    : `<script>window.location.replace(${JSON.stringify(redirectUrl).replace(/</g, '\\u003c')});</script>`;

  const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${escapeHtml(shared.title)}</title>
  <meta name="description" content="${escapeHtml(shared.description)}" />
  <meta name="robots" content="noindex, nofollow" />
  <link rel="canonical" href="${escapeHtml(sharePageUrl)}" />

  <meta property="og:type" content="article" />
  <meta property="og:title" content="${escapeHtml(shared.title)}" />
  <meta property="og:description" content="${escapeHtml(shared.description)}" />
  <meta property="og:url" content="${escapeHtml(sharePageUrl)}" />
  <meta property="og:site_name" content="Community Project" />
  ${imageUrl ? `<meta property="og:image" content="${escapeHtml(imageUrl)}" />` : ''}
  ${secureImageUrl ? `<meta property="og:image:secure_url" content="${escapeHtml(secureImageUrl)}" />` : ''}
  ${imageUrl ? `<meta property="og:image:alt" content="${escapeHtml(shared.title)}" />` : ''}
  ${videoUrl ? `<meta property="og:video" content="${escapeHtml(videoUrl)}" />` : ''}
  ${videoUrl && videoUrl.startsWith('https://') ? `<meta property="og:video:secure_url" content="${escapeHtml(videoUrl)}" />` : ''}
  ${videoUrl ? '<meta property="og:video:type" content="video/mp4" />' : ''}
  ${videoUrl && shared.video?.width ? `<meta property="og:video:width" content="${Number(shared.video.width)}" />` : ''}
  ${videoUrl && shared.video?.height ? `<meta property="og:video:height" content="${Number(shared.video.height)}" />` : ''}

  <meta name="twitter:card" content="summary_large_image" />
  <meta name="twitter:title" content="${escapeHtml(shared.title)}" />
  <meta name="twitter:description" content="${escapeHtml(shared.description)}" />
  <meta name="twitter:url" content="${escapeHtml(sharePageUrl)}" />
  ${imageUrl ? `<meta name="twitter:image" content="${escapeHtml(imageUrl)}" />` : ''}
  ${imageUrl ? `<meta name="twitter:image:alt" content="${escapeHtml(shared.title)}" />` : ''}

  ${redirectMetaTag}
  ${redirectScript}
</head>
<body>
  <p>Redirecting...</p>
  <p><a href="${escapeHtml(redirectUrl)}">Open</a></p>
</body>
</html>`;

  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.status(200).send(html);
}

export async function postSharePage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const shared = await shareService.getPostShareData(req.params['id'] as string);
    renderSharePage(req, res, '/share/post', shared);
  } catch (err) { next(err); }
}

export async function jobSharePage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const shared = await shareService.getJobShareData(req.params['id'] as string);
    renderSharePage(req, res, '/share/job', shared);
  } catch (err) { next(err); }
}

export async function businessSharePage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const shared = await shareService.getBusinessShareData(req.params['id'] as string);
    renderSharePage(req, res, '/share/business', shared);
  } catch (err) { next(err); }
}

export async function communitySharePage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const shared = await shareService.getCommunityShareData(req.params['id'] as string);
    renderSharePage(req, res, '/share/community', shared);
  } catch (err) { next(err); }
}

export async function eventSharePage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const shared = await shareService.getEventShareData(req.params['id'] as string);
    renderSharePage(req, res, '/share/event', shared);
  } catch (err) { next(err); }
}

/**
 * A reel share link is shared far more widely (chat, "Send in a message")
 * and goes stale far more often (hidden/removed/privated) than a post/job/etc
 * share link, so a human opening a dead one gets a small readable page
 * instead of a raw JSON 404 from the error handler.
 */
function renderReelUnavailablePage(req: Request, res: Response): void {
  const requestOrigin = `${req.protocol}://${req.get('host')}`;
  const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>This reel isn't available</title>
  <meta name="robots" content="noindex, nofollow" />
</head>
<body style="font-family: sans-serif; text-align: center; padding: 48px 16px;">
  <p>This reel isn't available anymore.</p>
  <p><a href="${requestOrigin}">Open Tamilya</a></p>
</body>
</html>`;
  res.status(404).setHeader('Content-Type', 'text/html; charset=utf-8').send(html);
}

export async function reelSharePage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const shared = await shareService.getReelShareData(req.params['id'] as string);
    renderSharePage(req, res, '/share/reel', shared);
  } catch (err) {
    if (err instanceof AppError && err.code === 'REEL_NOT_FOUND') {
      renderReelUnavailablePage(req, res);
      return;
    }
    next(err);
  }
}
