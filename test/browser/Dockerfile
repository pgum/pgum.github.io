FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends chromium fonts-liberation poppler-utils && rm -rf /var/lib/apt/lists/*
WORKDIR /qa
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY *.mjs ./
USER node
ENTRYPOINT ["node", "check.mjs"]
