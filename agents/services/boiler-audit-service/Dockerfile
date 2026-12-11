# Boiler audit service: one audit per run. Mount the historian export and configuration at /data.
#   docker build -t xm-boiler-audit .
#   docker run --rm -v "$PWD/data:/data" -e XM_SQL_SERVER -e XM_SQL_DATABASE -e XM_SQL_USER -e XM_SQL_PASSWORD \
#     xm-boiler-audit run /data/historian.csv --config /data/audit.json --asset-id BLR-1 --out /data/out --write
FROM python:3.12-slim
WORKDIR /app
COPY pyproject.toml README.md NOTICE.md ./
COPY src ./src
RUN pip install --no-cache-dir ".[sql]"
ENTRYPOINT ["xm-boiler-audit"]
