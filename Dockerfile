# PocketHarness gateway — headless Docker image.
#
# The gateway is dependency-free Node.js (no npm install needed). Mount a
# volume for the config folder (master key, approved devices, chats, uploads)
# and pass the harness you want to drive, e.g. an OpenAI-compatible server on
# the host with:
#   docker run -p 8787:8787 -v ph-data:/data \
#     -e OPENAI_BASE_URL=http://host.docker.internal:1234/v1 \
#     --add-host host.docker.internal:host-gateway \
#     ghcr.io/dar1ingg4/pocketharness-gateway:latest
#
# The CLI harnesses (Claude Code, Codex, Gemini, Qwen, dsh, OpenCode) are not
# bundled: uncomment the ones you use below, or mount their binaries/config.
FROM node:22-bookworm-slim

ENV NODE_ENV=production \
    POCKETHARNESS_HOME=/data

# Optional CLI harnesses (each is a separate npm package and needs its own login):
# RUN npm i -g @anthropic-ai/claude-code @openai/codex @deepseek-ai/dsh @google/gemini-cli @qwen-code/qwen-code opencode-ai

COPY bridge/ /app/bridge/
WORKDIR /app

VOLUME ["/data"]
EXPOSE 8787

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s \
  CMD node -e "fetch('http://127.0.0.1:8787/api/auth/info').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

# --host 0.0.0.0 listens on the container interface; publish the port only on
# the host's Tailscale / LAN address (docker-compose.yml does that for you).
ENTRYPOINT ["node", "bridge/bridge.mjs"]
CMD ["--host", "0.0.0.0", "--harness", "auto"]
