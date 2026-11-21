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
  // 2. Ensure upload sub-directories exist
  // ------------------------------------------------------------------
  ensureUploadDirs();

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
