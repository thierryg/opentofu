# PDF toolchain: Python, WeasyPrint, Mermaid CLI, Chromium, and fonts.
# Used by "make pdf-docker" through tools/docker-build.sh.
FROM node:22-bookworm-slim@sha256:c88745c2d38bc82ba20d2bdfdb18423b1d2b8968dbcfc6dbae140044ed14b31e
ENV PUPPETEER_SKIP_DOWNLOAD=1 PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium
RUN apt-get update \
 && apt-get install -y --no-install-recommends chromium python3 python3-venv \
      libpango-1.0-0 libpangoft2-1.0-0 libharfbuzz-subset0 fonts-dejavu-core fonts-noto-core \
 && rm -rf /var/lib/apt/lists/*
RUN npm install -g --no-audit --no-fund @mermaid-js/mermaid-cli@11.17.1 && npm cache clean --force
COPY requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/venv && /opt/venv/bin/pip install --no-cache-dir -r /tmp/requirements.txt
ENV PATH=/opt/venv/bin:$PATH
# Chromium runs without its own sandbox: the container is the boundary, and
# the only input is this repository.
ENV PYTHONDONTWRITEBYTECODE=1 HOME=/tmp
WORKDIR /course
CMD ["python3", "tools/md2pdf.py", "--help"]
