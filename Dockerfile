# ==========================================
# Stage 1: Build dependencies & cache models
# ==========================================
FROM python:3.11-slim AS builder

# Install compilation tools needed for potential source builds
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# Set up Python virtual environment
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# Build/install dependencies using pyproject.toml
WORKDIR /build
COPY pyproject.toml .
# Touch a dummy README.md as referenced in pyproject.toml
RUN touch README.md

RUN pip install --no-cache-dir -U pip setuptools wheel && \
    pip install --no-cache-dir .

# Pre-download and cache Hugging Face model assets.
# We set HOME to /home/appuser so the cache files are saved under /home/appuser/.cache/supertonic3
ENV HOME=/home/appuser
RUN mkdir -p /home/appuser/.cache/supertonic3 && \
    python -c "from supertonic import TTS; TTS(auto_download=True)"

# ==========================================
# Stage 2: Minimal runner image
# ==========================================
FROM python:3.11-slim AS runner

# Install essential runtime system libraries:
# - libsndfile1: Required by python's soundfile library for audio encoding/decoding
# - libgomp1: OpenMP shared library required by ONNX Runtime
# - curl: Required for container health checks
RUN apt-get update && apt-get install -y --no-install-recommends \
    libsndfile1 \
    libgomp1 \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root system user for security
RUN useradd --create-home --shell /bin/bash appuser

# Copy virtual environment and cached models from builder
COPY --from=builder --chown=appuser:appuser /opt/venv /opt/venv
COPY --from=builder --chown=appuser:appuser /home/appuser/.cache /home/appuser/.cache

# Runtime environment variables optimized for low-memory (512MB RAM constraint)
ENV PATH="/opt/venv/bin:$PATH" \
    HOME=/home/appuser \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    OMP_NUM_THREADS=1 \
    MKL_NUM_THREADS=1 \
    OMP_WAIT_POLICY=PASSIVE

USER appuser
WORKDIR /home/appuser

EXPOSE 7788

# Healthcheck to verify the server is running and responding
HEALTHCHECK --interval=30s --timeout=10s --start-period=15s --retries=3 \
  CMD curl -f http://localhost:7788/docs || exit 1

ENTRYPOINT ["supertonic"]
CMD ["serve", "--host", "0.0.0.0", "--port", "7788"]
