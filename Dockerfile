FROM python:3.12-slim-trixie AS builder

RUN pip install --no-cache-dir pipenv==2026.12.6

WORKDIR /app

COPY Pipfile Pipfile.lock /app/
# Install the locked dependencies into a local virtualenv, then copy it to the
# runtime image. pip is removed from the venv afterwards: nothing at runtime
# needs it, and its vendored libraries only add scanner findings.
RUN python3 -m venv /app/.venv \
    && PIPENV_VERBOSITY=-1 VIRTUAL_ENV=/app/.venv pipenv install --deploy \
    && /app/.venv/bin/python -m pip uninstall -y pip

FROM python:3.12-slim-trixie AS runtime

# CI rebuilds this stage on every run (no-cache-filters in
# .github/workflows/build.yml), so `apt-get upgrade` always installs that day's
# Debian security fixes for packages already in the base image; otherwise they
# stay at whatever the python tag held when it was last rebuilt, and the Trivy
# gate fails on any fixable HIGH/CRITICAL finding.
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=builder /app/.venv /app/.venv
COPY . /app

ENV PATH="/app/.venv/bin:$PATH"
ENV PYTHONUNBUFFERED=TRUE

CMD [ "python", "-u", "./main.py" ]
