ARG ERLANG_VERSION=29.1
ARG GLEAM_VERSION=v1.19.2
ARG NODE_VERSION=26

# frontend step
FROM docker.io/node:${NODE_VERSION}-alpine AS frontend
WORKDIR /app
COPY ./frontend/package.json ./frontend/package-lock.json ./
RUN npm ci
COPY ./frontend/ ./
RUN npm run build --no-fund

# backend step
FROM ghcr.io/gleam-lang/gleam:${GLEAM_VERSION}-scratch AS gleam
FROM docker.io/erlang:${ERLANG_VERSION}-alpine AS builder
COPY --from=gleam /bin/gleam /bin/gleam
COPY ./backend/ /app/
COPY --from=frontend /app/dist /app/priv/static

WORKDIR /app
RUN apk add --no-cache build-base
RUN gleam export erlang-shipment

# runner step
FROM ghcr.io/gleam-lang/gleam:${GLEAM_VERSION}-erlang-alpine AS runner
RUN apk add --no-cache wget \
    && adduser -D -H -u 10001 appuser
COPY --from=builder --chown=appuser:appuser /app/build/erlang-shipment /app

USER appuser
EXPOSE 8000
WORKDIR /app
ENTRYPOINT ["./entrypoint.sh"]
CMD ["run"]
