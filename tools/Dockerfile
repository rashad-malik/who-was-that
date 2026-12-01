# Lua 5.1 with busted and luacheck, for running the checks locally (tools/test.ps1).
FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        lua5.1 liblua5.1-0-dev luarocks build-essential ca-certificates git unzip curl \
    && luarocks install busted \
    && luarocks install luacheck \
    && apt-get purge -y build-essential \
    && apt-get autoremove -y \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
