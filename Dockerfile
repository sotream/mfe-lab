# Build: install, build all apps, and deploy the API's production deps.
FROM node:26-slim@sha256:abe7e5a82b61a8ef67b315b85497c9e65173387ccf2f4a029248184b8e020be5 AS build
# Node 26 no longer bundles corepack.
RUN npm install -g corepack && corepack enable
WORKDIR /repo
COPY . .
RUN corepack install && pnpm install --frozen-lockfile && pnpm build \
  && pnpm --filter @mfe/api deploy --prod /out/api

FROM node:26-slim@sha256:abe7e5a82b61a8ef67b315b85497c9e65173387ccf2f4a029248184b8e020be5 AS api
ENV NODE_ENV=production HOST=0.0.0.0
WORKDIR /app
COPY --from=build --chown=node:node /out/api .
# The canary allowlist (deploy/canary.ts) is imported from outside the app dir: ../../../deploy from /app/src.
COPY --from=build /repo/deploy /deploy
# Not root: the image ships a `node` user. DATABASE_URL comes from the environment. Migrating and seeding are idempotent.
USER node
CMD ["sh", "-c", "node src/db.ts && node src/seed.ts && node src/server.ts"]

FROM nginx:alpine@sha256:7fc0fb4af7bf006aeb31aea88069976060f8f0a0a86b667126742cc17f4e31ae AS web
ARG APP
ENV PORT=3000
COPY docker/nginx.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /repo/apps/${APP}/dist /usr/share/nginx/html
