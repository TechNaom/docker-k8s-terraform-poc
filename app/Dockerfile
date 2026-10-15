# Stage 1: install dependencies into a virtualenv (build tools stay in this stage)
FROM python:3.12-slim AS build
WORKDIR /app
RUN python -m venv /venv
COPY requirements.txt .
RUN /venv/bin/pip install --no-cache-dir -r requirements.txt

# Stage 2: the runtime image, only the venv and the code
FROM python:3.12-slim
WORKDIR /app
COPY --from=build /venv /venv
COPY main.py .
# Run as a non-root user
RUN useradd --uid 10001 appuser
USER appuser
ENV PATH="/venv/bin:$PATH" PYTHONUNBUFFERED=1
EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
