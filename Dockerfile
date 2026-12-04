# Use official slim Python runtime matching project setup
FROM python:3.13-slim AS base

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Install system dependencies required by Pillow and healthchecks
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libjpeg62-turbo-dev \
    zlib1g-dev \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Install Python dependencies + Gunicorn WSGI server
COPY requirements.txt .
RUN pip install --upgrade pip \
    && pip install -r requirements.txt gunicorn

# Copy application source
COPY . .

# Create directories for staticfiles, media, and SQLite persistence
RUN mkdir -p /app/staticfiles /app/media /app/data

# Collect static files (WhiteNoise will serve them)
RUN python manage.py collectstatic --noinput

# Run as non-root user for container security
RUN useradd -m appuser && chown -R appuser:appuser /app
USER appuser

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD curl -f http://localhost:8000/ || exit 1

# Run migrations and start Gunicorn
CMD ["sh", "-c", "python manage.py migrate --noinput && gunicorn careerconnect.wsgi:application --bind 0.0.0.0:8000 --workers 3 --timeout 60"]
