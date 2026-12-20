# Toolchain for building and running puya-sol; see run.sh.
FROM debian:trixie-slim
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates cmake g++ git make python3 python3-venv \
    libboost-filesystem-dev libboost-program-options-dev libboost-test-dev \
  && rm -rf /var/lib/apt/lists/*
RUN python3 -m venv /opt/uv \
  && /opt/uv/bin/pip install --no-cache-dir uv \
  && ln -s /opt/uv/bin/uv /usr/local/bin/uv
