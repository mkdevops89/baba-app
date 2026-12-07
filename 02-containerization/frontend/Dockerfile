# =========================
# Dependencies
# =========================
FROM node:26-alpine3.24 AS deps

WORKDIR /app

COPY 01-application/frontend/package.json .
COPY 01-application/frontend/package-lock.json .

RUN npm ci


# =========================
# Build
# =========================
FROM node:26-alpine3.24 AS builder

WORKDIR /app

ARG NEXT_PUBLIC_API_URL=http://localhost:8080/api
ENV NEXT_PUBLIC_API_URL=${NEXT_PUBLIC_API_URL}

COPY --from=deps /app/node_modules ./node_modules
COPY 01-application/frontend/ .

RUN npm run build


# =========================
# Production runtime
# =========================
FROM alpine:3.24 AS runner

RUN apk upgrade --no-cache && apk add --no-cache ca-certificates libstdc++
COPY --from=deps /usr/local/bin/node /usr/local/bin/node

WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
ENV HOSTNAME=0.0.0.0

COPY --from=builder --chown=65532:65532 /app/public ./public
COPY --from=builder --chown=65532:65532 /app/.next/standalone ./
COPY --from=builder --chown=65532:65532 /app/.next/static ./.next/static

EXPOSE 3000

USER 65532:65532
ENTRYPOINT ["node"]
CMD ["server.js"]