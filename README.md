# Supertonic Server Dockerized

This project containerizes the **Supertonic** local text-to-speech (TTS) server and optimizes it for low-memory environments (specifically targeted to run comfortably within a **512MB RAM** constraint).

## Project Structure

- `Dockerfile`: Multi-stage Docker build separating compile-time and runtime environments.
- `pyproject.toml`: Modern Python packaging and dependency management configuration.
- `.dockerignore`: Excludes host environment artifacts to ensure clean builds and small context sizes.

---

## Optimizations for Size and Memory

To satisfy the 512MB memory limit and optimize execution:

1. **Multi-Stage Build**:
   - Uses `python:3.11-slim` as the base image for both building and running. This provides a lightweight glibc-based container (~120MB) compatible with ONNX Runtime.
   - Separation of builder and runner keeps compiler dependencies (`build-essential`) out of the final image.

2. **Pre-Cached Models**:
   - The ~400MB Hugging Face models are downloaded during the Docker build process (`docker build`).
   - They are packaged directly into the image under `/home/appuser/.cache/supertonic3`. This allows the container to start instantly and operate offline, preventing dynamic runtime downloads and temporary memory/storage spikes.

3. **CPU Threading Restrictions**:
   - `OMP_NUM_THREADS=1` and `MKL_NUM_THREADS=1` are set.
   - Restricting OpenMP and Intel MKL to 1 thread prevents ONNX Runtime from spawning separate threads per CPU core. This drastically reduces the memory footprint of thread stacks and intermediate tensors under concurrency.

4. **Thread Wait Policy**:
   - `OMP_WAIT_POLICY=PASSIVE` is configured, which instructs OpenMP threads to release the CPU immediately after finishing execution, minimizing idle resource utilization.

5. **Python Runtime Tuning**:
   - `PYTHONUNBUFFERED=1` is set to stream logs in real-time.
   - `PYTHONDONTWRITEBYTECODE=1` is set to prevent generating `.pyc` files, saving filesystem cache overhead.

6. **Security Compliance**:
   - Container executes under a non-root system user `appuser` (UID/GID 10001).

---

## How to Build the Image

Run the following command in the root directory:

```bash
docker build -t supertonic-server .
```

*Note: The build phase will download the TTS model files from Hugging Face, which requires active internet access and might take a few minutes.*

---

## How to Run the Server

To launch the server under the **512MB RAM** limit, run:

```bash
docker run -d \
  -p 7788:7788 \
  -m 512m --memory-swap 512m \
  --name supertonic-tts \
  supertonic-server
```

### Explaining the Run Flags:
- `-d`: Runs the container in detached background mode.
- `-p 7788:7788`: Maps port `7788` of the host to port `7788` of the container.
- `-m 512m`: Limits memory usage of the container to exactly 512MB.
- `--memory-swap 512m`: Disables swap usage for this container, forcing it to run entirely within physical RAM.
- `--name supertonic-tts`: Assigns a readable name to the container instance.

---

## API Endpoints

Once the container is running, the server exposes the following HTTP endpoints:
- **Interactive Documentation / OpenAPI Swagger**: `http://localhost:7788/docs`
- **Native TTS API**: `POST http://localhost:7788/v1/tts`
- **OpenAI-Compatible Speech API**: `POST http://localhost:7788/v1/audio/speech`

---

## CI/CD Pipeline (Publishing to GitHub Container Registry)

This project contains a pre-configured GitHub Actions workflow in `.github/workflows/docker-publish.yml` to automatically build and push your Docker image to the **GitHub Container Registry (GHCR)**.

### Triggers
- **Push to `main` branch**: Builds and tags the image as `ghcr.io/<owner>/<repo>:main` and `ghcr.io/<owner>/<repo>:latest`.
- **Release tag push (`v*`)**: Builds and tags the image with the specific semver tag (e.g. `ghcr.io/<owner>/<repo>:v1.0.0`).
- **Manual dispatch**: Allows manual triggering of the pipeline directly from GitHub.

### Making the Image Public
By default, GitHub Container Registry sets newly uploaded images to **Private**. To make it public:
1. Go to your GitHub profile or organization page and select **Packages**.
2. Click on the `supertonic-server` package.
3. On the right-hand side, click **Package settings**.
4. Scroll down to the **Danger Zone** section.
5. Under **Change package visibility**, click **Change visibility** and select **Public**.
