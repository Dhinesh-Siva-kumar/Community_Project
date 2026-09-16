#!/usr/bin/env bash
#
# Deploy script for Community Project (backend + frontend).
# Run on the production server after merging into main.
#
# Steps: git pull main -> backend migrate/seed/build + pm2 restart/reload
#        -> frontend build + nginx reload.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

echo "==> Pulling latest changes from main"
git pull origin main

echo "==> Building backend"
cd "$REPO_ROOT/backend"
export NODE_ENV=production
npm ci
npm run migrate
npm run seed
npm run build

echo "==> Restarting backend (pm2)"
pm2 restart tamilya-backend || true
pm2 reload tamilya-backend || true

echo "==> Building frontend"
cd "$REPO_ROOT/frontend"
npm ci
npm run build

echo "==> Reloading nginx"
sudo systemctl reload nginx || true
sudo nginx -s reload || true

echo "==> Deploy complete"
