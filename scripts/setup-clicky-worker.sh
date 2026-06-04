#!/usr/bin/env bash
# Deploy the Clicky Cloudflare Worker and write the URL into Info.plist.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORKER_DIR="$REPO_ROOT/worker"
INFO_PLIST="$REPO_ROOT/leanring-buddy/Info.plist"
WRANGLER="$WORKER_DIR/node_modules/.bin/wrangler"

echo "==> Installing Worker dependencies"
cd "$WORKER_DIR"
npm install

echo "==> Checking Cloudflare login"
if ! "$WRANGLER" whoami 2>/dev/null | grep -qi "account"; then
  echo "Opening Cloudflare login in your browser..."
  "$WRANGLER" login
fi

if [[ ! -f "$WORKER_DIR/.dev.vars" ]]; then
  echo ""
  echo "Tip: secrets are stored in Cloudflare after deploy."
  echo "For local-only dev, copy worker/.dev.vars.example to worker/.dev.vars"
  echo ""
fi

echo "==> Setting Worker secrets (paste each API key when prompted)"
"$WRANGLER" secret put ANTHROPIC_API_KEY
"$WRANGLER" secret put ASSEMBLYAI_API_KEY
"$WRANGLER" secret put ELEVENLABS_API_KEY

echo "==> Deploying Worker (clicky-proxy)"
DEPLOY_OUTPUT="$("$WRANGLER" deploy 2>&1)" || true
echo "$DEPLOY_OUTPUT"

WORKER_URL="$(echo "$DEPLOY_OUTPUT" | grep -oE 'https://[a-zA-Z0-9.-]+\.workers\.dev' | head -1 || true)"

if [[ -z "$WORKER_URL" ]]; then
  echo ""
  echo "Could not detect Worker URL from deploy output."
  echo "Paste your workers.dev URL (e.g. https://clicky-proxy.yourname.workers.dev):"
  read -r WORKER_URL
fi

WORKER_URL="${WORKER_URL%/}"

echo "==> Writing ClickyWorkerBaseURL to Info.plist: $WORKER_URL"
if /usr/libexec/PlistBuddy -c "Print :ClickyWorkerBaseURL" "$INFO_PLIST" &>/dev/null; then
  /usr/libexec/PlistBuddy -c "Set :ClickyWorkerBaseURL $WORKER_URL" "$INFO_PLIST"
else
  /usr/libexec/PlistBuddy -c "Add :ClickyWorkerBaseURL string $WORKER_URL" "$INFO_PLIST"
fi

echo ""
echo "Done. Worker URL: $WORKER_URL"
echo "Opening Xcode — select your signing team, then press Cmd+R."
open "$REPO_ROOT/leanring-buddy.xcodeproj"
