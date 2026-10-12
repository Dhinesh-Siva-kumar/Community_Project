#!/usr/bin/env bash
#
# Deploy script for Community Project (backend + frontend).
# Run on the production server after merging into main.
#
# Steps: git pull main -> backend migrate/seed/build + pm2 restart/reload
#        -> frontend build + nginx reload.

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

echo "==> Pulling latest changes from main"
git pull origin main

echo "==> Installing backend dependencies"
cd "$REPO_ROOT/backend"
npm ci --include=dev

echo "==> Running database migrations"
NODE_ENV=production npm run migrate

echo "==> Running database seeds"
NODE_ENV=production npm run seed

echo "==> Importing/refreshing geography data (countries/states/cities)"
# Idempotent — safe to run on every deploy. Countries are upserted by their
# unique iso2, states/cities by their unique source_id (see
# backend/scripts/import-geo-data.ts), so re-running never creates duplicate
# rows; it only fills in what's missing and refreshes existing rows in place.
NODE_ENV=production npm run import:geo-data

echo "==> Ensuring the official Tamilya community exists"
# Idempotent — safe to run on every deploy. Creates the worldwide read-only
# "Tamilya" community on the first run; afterwards it leaves the existing
# community untouched (admin edits are kept) and only enrols any users not yet
# members (see backend/scripts/create-tamilya-community.ts). Must run after
# migrate (needs communities.is_readonly) and seed (needs an ADMIN user).
NODE_ENV=production npm run create:tamilya-community

echo "==> Building backend"
NODE_ENV=production npm run build

echo "==> Reloading backend (pm2)"
pm2 reload tamilya-backend --update-env

echo "==> Building frontend"
cd "$REPO_ROOT/frontend"
npm ci
npm run build

echo "==> Reloading nginx"
sudo systemctl reload nginx

echo "==> Deploy complete"