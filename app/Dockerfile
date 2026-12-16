# Small, non-root image. The base is pinned by tag here; pin it by digest in your own fork so a
# rebuild always uses the exact same layers.
FROM python:3.13-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8080

WORKDIR /app
COPY main.py .

# Numeric user, so Kubernetes can verify runAsNonRoot without reading /etc/passwd.
USER 10001:10001
EXPOSE 8080

HEALTHCHECK NONE
ENTRYPOINT ["python", "main.py"]
