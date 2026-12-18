# Hindsight memory server (API only, slim image, ~500 MB).
# "Slim" = no local embedding/reranker models; we use Vertex AI embeddings and
# the rrf reranker instead (see hindsight.env). Config is passed as env vars
# by Pulumi, so this file stays tiny. Add customisations below FROM.
ARG HINDSIGHT_VERSION=0.9.2
FROM ghcr.io/vectorize-io/hindsight-api:${HINDSIGHT_VERSION}-slim

EXPOSE 8888
