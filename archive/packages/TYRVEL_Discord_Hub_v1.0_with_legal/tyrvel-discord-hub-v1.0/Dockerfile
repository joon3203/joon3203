FROM python:3.12-slim
WORKDIR /app
COPY pyproject.toml ./
COPY src ./src
RUN pip install --no-cache-dir . && mkdir -p /app/data && chown -R 10001:10001 /app/data
USER 10001
ENV DATABASE_PATH=/app/data/tyrvel.sqlite3
CMD ["tyrvel-hub"]
