import 'dotenv/config';
import http from 'http';
import app from './app';
import db from './config/db';
import { env } from './config/env';
import { createSocketIOServer, initNotificationsGateway } from './services/notifications.gateway';
import { initChatGateway } from './modules/chat/chat.gateway';
import { initCommunityGateway } from './modules/posts/community.gateway';
import { ensureUploadDirs } from './services/upload-storage.service';
import { startDigestScheduler } from './services/digest.service';
import { startReelWorker } from './modules/reels/reels.processing';
import { startChatUploadSweeper } from './services/chat-storage.service';
import { storage } from './services/storage';
import { startStagingSweeper } from './services/storage-sweeper.service';

async function bootstrap(): Promise<void> {
  // ------------------------------------------------------------------
  // 1. Verify DB connectivity
  // ------------------------------------------------------------------
  try {
    await db.raw('SELECT 1');
    console.log('[DB] PostgreSQL connected successfully');
  } catch (err) {
    console.error('[DB] Failed to connect to PostgreSQL:', err);
    process.exit(1);
  }

  // ------------------------------------------------------------------
  // 2. Prepare file storage: local folders, or check the R2 buckets
  // ------------------------------------------------------------------
  if (storage.name === 'local') {
    ensureUploadDirs();
  } else {
    try {
      await storage.check();
      console.log('[Storage] Cloudflare R2 buckets are reachable and writable');
    } catch {
      console.error('[Storage] Cannot use the R2 buckets; check the R2_* settings and the API token permission');
      process.exit(1);
    }
    if (!env.CLOUDFLARE_ZONE_ID || !env.CLOUDFLARE_PURGE_TOKEN) {
      console.warn(
        '[Storage] CLOUDFLARE_ZONE_ID / CLOUDFLARE_PURGE_TOKEN are not set: hidden or deleted files ' +
          'can stay in Cloudflare\'s cache until it expires.',
      );
    }
    startStagingSweeper();
  }

  // ------------------------------------------------------------------
  // 3. Create HTTP server and attach Socket.IO
  // ------------------------------------------------------------------
  const httpServer = http.createServer(app);
  const io = createSocketIOServer(httpServer);
  initNotificationsGateway(io);
  initChatGateway(io);
  initCommunityGateway(io);

  // ------------------------------------------------------------------
  // 4. Start the email digest scheduler
  // ------------------------------------------------------------------
  startDigestScheduler();

  // ------------------------------------------------------------------
  // 4b. Start the reel processing worker. A no-op unless REELS_ENABLED;
  //     it checks for ffmpeg and resumes jobs interrupted by a restart.
  // ------------------------------------------------------------------
  await startReelWorker();

  // 4c. Remove chat videos/documents that were uploaded but never sent.
  startChatUploadSweeper();

  // ------------------------------------------------------------------
  // 5. Start listening
  // ------------------------------------------------------------------
  httpServer.listen(env.PORT, () => {
    console.log(`[Server] Running on port ${env.PORT} in ${env.NODE_ENV} mode`);
  });
}

bootstrap().catch((err: unknown) => {
  console.error('[Bootstrap] Unexpected error:', err);
  process.exit(1);
});
