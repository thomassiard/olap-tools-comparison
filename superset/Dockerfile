# Apache Superset 6.1.0 s ClickHouse konektorom (clickhouse-connect).
# Isto kao ručna instalacija konektora u kontejner opisana u radu (4.3.2), ali ponovljivo.
FROM apache/superset:6.1.0

USER root
RUN . /app/.venv/bin/activate && uv pip install clickhouse-connect
USER superset
