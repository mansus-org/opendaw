FROM node:24-bookworm AS build

ARG UPSTREAM_SHA=d07b4141c0806395281e4d53fd76c2f5adcf3014
ARG BINARYEN_VERSION=version_120

ENV RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    RUSTUP_MAX_RETRIES=10 \
    PATH=/opt/cargo/bin:/opt/binaryen/bin:$PATH

RUN curl --proto '=https' --tlsv1.2 -sSf --retry 5 --retry-all-errors --connect-timeout 30 --max-time 300 https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain stable \
 && rustup target add wasm32-unknown-unknown \
 && rustup toolchain install nightly --profile minimal --component rust-src \
 && rustup target add wasm32-unknown-unknown --toolchain nightly

RUN mkdir /opt/binaryen \
 && curl -sSfL --retry 5 --retry-all-errors --connect-timeout 30 --max-time 300 https://github.com/WebAssembly/binaryen/releases/download/${BINARYEN_VERSION}/binaryen-${BINARYEN_VERSION}-x86_64-linux.tar.gz \
    | tar -xz --strip-components=1 -C /opt/binaryen

WORKDIR /src
RUN git init -q . \
 && git remote add origin https://github.com/andremichelle/openDAW.git \
 && git fetch -q --depth 1 origin ${UPSTREAM_SHA} \
 && git checkout -q FETCH_HEAD

RUN npm ci

# Upstream builds with CI=true to get a /<env>/releases/<uuid>/ base path for its Apache setup; unset keeps base "/".
# VITE_WCLAP_ORIGIN stays unset: plugin pages run on the studio origin (no second domain).
# scripts/fetch-sponsors.mjs is skipped: it needs a GitHub token.
RUN npm run build

# Vite already writes .br next to every js/mjs/json/css/html/wasm (except onnx ort-wasm).
RUN test -f packages/app/studio/dist/index.html.br

# The studio build only warns and skips when the Rust/WASM engine is missing; fail instead.
RUN WASM="$(find packages/app/studio/dist/wasm-engine/wasm -name '*.wasm' | sort)" \
 && test -n "$WASM" \
 && echo "$WASM" \
 && du -sh packages/app/studio/dist

FROM caddy:2-alpine
ENV XDG_DATA_HOME=/tmp/caddy-data \
    XDG_CONFIG_HOME=/tmp/caddy-config
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=build /src/packages/app/studio/dist /srv
USER 65532:65532
EXPOSE 8080
CMD ["caddy", "run", "--config", "/etc/caddy/Caddyfile", "--adapter", "caddyfile"]
