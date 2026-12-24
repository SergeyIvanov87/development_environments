FROM mcr.microsoft.com/playwright:v1.50.0-noble

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_BREAK_SYSTEM_PACKAGES=1 \
    PLAYWRIGHT_BROWSERS_PATH=/ms-playwright

# Install pip/Python Playwright package only if not already present in the base image
RUN apt-get update \
    && apt-get install -y --no-install-recommends python3-pip \
    && python3 -m pip install --no-cache-dir playwright==1.50.0 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY scripts/playwright_codex_device_code.py /app/playwright_codex_device_code.py

ENTRYPOINT ["python3", "/app/playwright_codex_device_code.py"]
