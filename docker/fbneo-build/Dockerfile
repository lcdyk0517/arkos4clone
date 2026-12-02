# Cross-build environment for the FBNeo A35 core: Debian trixie (GCC 14)
# with the arm64 cross compiler.
FROM debian:trixie

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates git make crossbuild-essential-arm64 \
 && rm -rf /var/lib/apt/lists/*
