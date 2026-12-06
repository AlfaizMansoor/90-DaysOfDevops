# Day 77 -- Observability Project: Full Stack with Docker Compose
---

## TASK-1: Clone and Launch the Reference Stack
1. Clone the reference repository that contains the complete observability setup:

```bash
git clone https://github.com/LondheShubham153/observability-for-devops.git
cd observability-for-devops
```

2. Examine the project structure:
```bash
tree -I 'node_modules|build|staticfiles|__pycache__'
```

```
observability-for-devops/
  docker-compose.yml                    # 8 services orchestrated together
  prometheus.yml                        # Prometheus scrape configuration
  alert-rules.yml                       # (you will add this)
  grafana/
    provisioning/
      datasources/datasources.yml       # Auto-provisioned: Prometheus + Loki
      dashboards/dashboards.yml         # Dashboard provisioning config
  loki/
    loki-config.yml                     # Loki storage and schema config
  promtail/
    promtail-config.yml                 # Docker log collection config
  otel-collector/
    otel-collector-config.yml           # OTLP receivers, processors, exporters
  notes-app/                            # Sample Django + React application
```

3. Launch the entire stack:
```bash
docker compose up -d
```

4. Wait for all containers to start:
```bash
docker compose ps
```

All 8 services are running:

| Service | Port | Check |
|---------|------|-------|
| Prometheus | 9090 | `http://localhost:9090` |
| Node Exporter | 9100 | `curl http://localhost:9100/metrics \| head -5` |
| cAdvisor | 8080 | `http://localhost:8080` |
| Grafana | 3000 | `http://localhost:3000` (admin/admin) |
| Loki | 3100 | `curl http://localhost:3100/ready` |
| Promtail | 9080 | Internal only |
| OTEL Collector | 4317/4318 | `docker logs otel-collector` |
| Notes App | 8000 | `http://localhost:8000` |

![alt text](<Screenshot From 2026-12-05 13-48-32.png>)

---

## TASK-2: Validate the Metrics Pipeline
Confirm Prometheus is scraping all targets:

1. Open `http://localhost:9090/targets`
2. Verify all 4 scrape jobs are UP:
   - `prometheus` (self-monitoring)
   - `node-exporter` (host metrics)
   - `docker` / `cadvisor` (container metrics)
   - `otel-collector` (OTLP metrics)

3. Run these validation queries:

**# All targets are healthy**
```promql
up
```

![alt text](<Screenshot From 2026-12-05 14-27-25.png>)

**# Host CPU usage**
```promql
100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```

![alt text](<Screenshot From 2026-12-05 14-28-10.png>)

**# Memory usage**
```promql
(1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100
```

![alt text](<Screenshot From 2026-12-05 14-28-58.png>)

**# Container CPU per container**
```promql
rate(container_cpu_usage_seconds_total{name!=""}[5m]) * 100
```

**# Top 3 memory-hungry containers**
```promql
topk(3, container_memory_usage_bytes{name!=""})
```

![alt text](<Screenshot From 2026-12-05 14-30-31.png>)


**Comparison** -  compare the `prometheus.yml` from the reference repo with the one i built over days 73-76. Note the scrape jobs and intervals.

#### Day-(73-76)
```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

rule_files:
  - "/etc/prometheus/alert-rules.yml"

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  - job_name: "notes-app"
    static_configs:
      - targets: ["notes-app:8000"]

  - job_name: "node-exporter"
    static_configs:
      - targets: ["node-exporter:9100"]

  - job_name: "cadvisor"
    static_configs:
      - targets: ["cadvisor:8080"]

  - job_name: "otel-collector"
    static_configs:
      - targets: ["otel-collector:8889"]
```

#### Day-77
```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

# Alert rules (see prometheus/alerts.yml) and where to send firing alerts
rule_files:
  - /etc/prometheus/alerts.yml

alerting:
  alertmanagers:
    - static_configs:
        - targets: ["alertmanager:9093"]

scrape_configs:
  # Prometheus monitoring itself
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  # Container CPU/memory/network
  - job_name: "cadvisor"
    static_configs:
      - targets: ["cadvisor:8080"]

  # Host CPU/memory/disk
  - job_name: "node-exporter"
    static_configs:
      - targets: ["node-exporter:9100"]

  # App metrics arriving via OpenTelemetry (the Collector exposes them here)
  - job_name: "otel-collector"
    static_configs:
      - targets: ["otel-collector:8889"]

  # The Collector's own health (spans/logs/metrics accepted, refused, exported)
  - job_name: "otel-collector-internal"
    static_configs:
      - targets: ["otel-collector:8888"]

  # Grafana's own metrics
  - job_name: "grafana"
    static_configs:
      - targets: ["grafana:3000"]

  # Tempo's own metrics
  - job_name: "tempo"
    static_configs:
      - targets: ["tempo:3200"]

  # Loki's own metrics
  - job_name: "loki"
    static_configs:
      - targets: ["loki:3100"]
```

| **Day-(73-76)** | **Day-77** |
|---|---|
| only Alert rules are defiend | Alert rules and Manager both are defined |
| **Total 5** services are running | **Total 8** services are running |
| **services:** (1) Prometheus, (2) notes-app, (3) cadvisor, (4) otel-collector, (5) node-exporter | **services:** (1) Prometheus, (2) notes-app, (3) cadvisor, (4) otel-collector, (5)otel-collector internal, (6) node-exporter, (7) tempo, (8) loki |

---

## TASK-3: Validate the Logs Pipeline
I generate traffic so there are logs to see:

```bash
for i in $(seq 1 50); do
  curl -s http://localhost:8000 > /dev/null
  curl -s http://localhost:8000/api/ > /dev/null
done
```

Open Grafana (`http://localhost:3000`) and go to Explore:

1. Select Loki as the datasource
2. Run these LogQL queries:

```logql
# All container logs
{job="docker"}

# Only notes-app logs
{container_name="notes-app"}

# Errors across all containers
{job="docker"} |= "error"

# HTTP request logs from the app
{container_name="notes-app"} |= "GET"

# Rate of log lines per container
sum by (container_name) (rate({job="docker"}[5m]))
```

3. Check Promtail's targets to see which log files it is watching:
```bash
curl -s http://localhost:9080/targets | head -30
```

**Compare** `promtail/promtail-config.yml` from the reference repo with my from Day 75.

| **Day-75** | **Day-77** |
|---|---|
| HTTP port 9080 & GRPC port 0 | HTTP listen port 3100 & GRPC is not defined |
| Fixed file path **`promtail/promtail-config.yml`**| defined in **`loki/loki-config.yml`** |

---

## TASK-4: Validate the Traces Pipeline
1. Send OTLP traces to the collector:

```bash
curl -X POST http://localhost:4318/v1/traces \
  -H "Content-Type: application/json" \
  -d '{
    "resourceSpans": [{
      "resource": {
        "attributes": [{
          "key": "service.name",
          "value": { "stringValue": "notes-app" }
        }]
      },
      "scopeSpans": [{
        "spans": [{
          "traceId": "aaaabbbbccccdddd1111222233334444",
          "spanId": "1111222233334444",
          "name": "GET /api/notes",
          "kind": 2,
          "startTimeUnixNano": "1700000000000000000",
          "endTimeUnixNano": "1700000000150000000",
          "attributes": [{
            "key": "http.method",
            "value": { "stringValue": "GET" }
          },
          {
            "key": "http.route",
            "value": { "stringValue": "/api/notes" }
          },
          {
            "key": "http.status_code",
            "value": { "intValue": "200" }
          }],
          "status": { "code": 1 }
        },
        {
          "traceId": "aaaabbbbccccdddd1111222233334444",
          "spanId": "5555666677778888",
          "parentSpanId": "1111222233334444",
          "name": "SELECT notes FROM database",
          "kind": 3,
          "startTimeUnixNano": "1700000000020000000",
          "endTimeUnixNano": "1700000000120000000",
          "attributes": [{
            "key": "db.system",
            "value": { "stringValue": "sqlite" }
          },
          {
            "key": "db.statement",
            "value": { "stringValue": "SELECT * FROM notes" }
          }]
        }]
      }]
    }]
  }'
```

This simulates a two-span trace: an HTTP request that calls a database query.

2. Check the debug output:
```bash
docker logs otel-collector 2>&1 | grep -A 20 "GET /api/notes"
```

![alt text](<Screenshot From 2026-12-05 16-07-25.png>)

**Compare** `otel-collector/otel-collector-config.yml` from the reference repo with my task day-76

| **Day-76** | **Day-77** |
|---|---|
| Both endpoints are same but prometheus host are different | port 8888 for prometheus |
| only loki client is defined | Metrices: using prometheus scraps using endpoints: 4017 & 4018 |
| only open telemetry for data collection | uses different tools to collect and extract different kind of data |

---

## TASK-5: Build a Unified "Production Overview" Dashboard
1. I create a single Grafana dashboard that gives a complete picture of your system.

**Row 1 -- System Health (Node Exporter + Prometheus):**

| Panel | Type | Query |
|-------|------|-------|
| CPU Usage | Gauge | `100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)` |
| Memory Usage | Gauge | `(1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100` |
| Disk Usage | Gauge | `(1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) * 100` |
| Targets Up | Stat | `sum(up)` / `count(up)` |

**Row 2 -- Container Metrics (cAdvisor):**

| Panel | Type | Query |
|-------|------|-------|
| Container CPU | Time series | `rate(container_cpu_usage_seconds_total{name!=""}[5m]) * 100` (legend: `{{name}}`) |
| Container Memory | Bar chart | `container_memory_usage_bytes{name!=""} / 1024 / 1024` (legend: `{{name}}`) |
| Container Count | Stat | `count(container_last_seen{name!=""})` |

**Row 3 -- Application Logs (Loki):**

| Panel | Type | Query (Loki datasource) |
|-------|------|-------|
| App Logs | Logs | `{container_name="notes-app"}` |
| Error Rate | Time series | `sum(rate({job="docker"} \|= "error" [5m]))` |
| Log Volume | Time series | `sum by (container_name) (rate({job="docker"}[5m]))` |

**Row 4 -- Service Overview:**

| Panel | Type | Query |
|-------|------|-------|
| Prometheus Scrape Duration | Time series | `prometheus_target_interval_length_seconds{quantile="0.99"}` |
| OTEL Metrics Received | Stat | `otelcol_receiver_accepted_metric_points` (if available) |

2. Save the dashboard as "Production Overview -- Observability Stack".

![alt text](<Screenshot From 2026-12-06 16-16-22.png>)

3. I set the dashboard time range to "Last 30 minutes" and enable auto-refresh (every 10s).

---

## TASK-6: Compare Your Stack with the Reference and Document
Now compare what you built over days 73-76 with the reference repository.

| Component | Your Version | Reference Repo | Differences |
|-----------|-------------|----------------|-------------|
| `prometheus.yml` | Day 73-74 | Root directory | Compare scrape jobs |
| `loki-config.yml` | Day 75 | `loki/` directory | Compare storage config |
| `promtail-config.yml` | Day 75 | `promtail/` directory | Compare scrape configs |
| `otel-collector-config.yml` | Day 76 | `otel-collector/` directory | Compare pipelines |
| `datasources.yml` | Day 74 | `grafana/provisioning/` | Compare provisioned sources |
| `docker-compose.yml` | Days 73-76 | Root directory | Compare all 8 services |

#### Prometheus
| **Day-(73-74)** | **Day-77** |
|---|---|
| only Alert rules are defiend | Alert rules and Manager both are defined |
| **Total 3** services are running | **Total 8** services are running |
| **services:** (1) Prometheus, (2) notes-app, (3) cadvisor | **services:** (1) Prometheus, (2) notes-app, (3) cadvisor, (4) otel-collector, (5)otel-collector internal, (6) node-exporter, (7) tempo, (8) loki |

#### Loki-config
| **Day-75** | **Day-77** |
|---|---|
| both loki files are same | same as loki file day-75 |
| data file is same as Day-77 | data file as same as Day-76 |

#### Otel-collector
| **Day-76** | **Day-77** |
|---|---|
| Both endpoints are same but prometheus host are different | port 8888 for prometheus |
| only loki client is defined | Metrices: using prometheus scraps using endpoints: 4017 & 4018 |
| only open telemetry for data collection | uses different tools to collect and extract different kind of data |

#### Promtail-config
| **Day-75** | **Day-77** |
|---|---|
| HTTP port 9080 & GRPC port 0 | HTTP listen port 3100 & GRPC is not defined |
| Fixed file path **`promtail/promtail-config.yml`**| defined in **`loki/loki-config.yml`** |

#### Datasource 
| **Day-75** | **Day-77** |
|---|---|
| Only two data sources (1) Prometheus & (2) Loki | three Data sources (1) Prometheus, (2) Loki, & (3) Tempo |

#### Docker-Compose
| **Service / Component** | **Day-(73–76)** | **Day-77** | **Key Changes & Improvements** |
| :--- | :--- | :--- | :--- |
| **Network** | Default Compose network | Dedicated `monitoring` bridge network | Explicit network isolation across all services |
| **`prometheus`** | Scrapes targets (`9091:9090`), mounts `./alert-rules.yml`, sets 30d/1GB retention | Scrapes targets + OTel Collector (`:8888`, `:8889`), mounts `./prometheus/alerts.yml:ro` | Read-only config mounts (`:ro`) and integration with Alertmanager & OTel metrics |
| **`alertmanager`** | *Not present* | `prom/alertmanager:latest` (`9093:9093`) | Added alert routing and notification management |
| **`notes-app`** | Custom `Dockerfile.notes-app` exposing `/metrics` directly (`django-prometheus`) | Built from `./notes-app/Dockerfile` with OTel auto-instrumentation env vars (`OTEL_EXPORTER_OTLP_ENDPOINT`) | Replaced manual `/metrics` scraping with full OTLP push for traces, metrics, and logs |
| **`node-exporter`** | Host port published (`9100:9100`) | Internal-only (`expose: 9100`) | Tightened security by keeping metrics internal to the `monitoring` network |
| **`cadvisor`** | Host port `8081:8080`, privileged mode | Host port `8081:8080`, privileged mode, attached to `monitoring` network | Consistent container metrics collection on isolated network |
| **`grafana`** | Default login (`admin123`), mounts `./grafana/provisioning` | Custom home dashboard (`start-here.json`), separate `datasources` & `dashboards` mounts (`admin@123`) | Lands directly on the unified "Start Here" dashboard with pre-provisioned datasources |
| **`loki`** | Receives logs via `promtail` (`3100:3100`) | Receives logs directly via OTel Collector (`otlp_http/loki`), `:ro` config mount | Unified OTLP log ingestion instead of separate log scraping |
| **`promtail`** | Tails `/var/lib/docker/containers` logs | *Removed* | Replaced by OpenTelemetry auto-instrumentation in `notes-app` -> `otel-collector` -> `loki` |
| **`tempo`** | *Not present* | `grafana/tempo:latest` (`expose: 3200, 4317`, `tempo_data` volume) | Added persistent distributed trace storage backend |
| **`otel-collector`** | Exposes `4317`, `4318`, `8889` to host; us

**Reflect and document:**

1. Map each observability concept to the day you learned it:

| Day | What You Built |
|-----|---------------|
| 73 | Prometheus, PromQL, metrics fundamentals |
| 74 | Node Exporter, cAdvisor, Grafana dashboards |
| 75 | Loki, Promtail, LogQL, log-metric correlation |
| 76 | OTEL Collector, traces, alerting rules |
| 77 | Full stack integration, unified dashboard |

2. What would you add for production?
   - Alertmanager for routing alerts to Slack/PagerDuty
   - Grafana Tempo for trace storage (replacing debug exporter)
   - HTTPS/TLS for all endpoints
   - Authentication on Grafana and Prometheus
   - Log retention policies and storage limits
   - High availability (multiple Prometheus/Loki replicas)

3. How does this stack compare to managed solutions like Datadog, New Relic, or AWS CloudWatch?
* **Cost:** Self-hosted costs only server/storage fees, while Datadog, New Relic, and CloudWatch charge per host and GB ingested—which gets expensive at scale.
* **Maintenance:** Managed tools work out of the box with zero upkeep; self-hosted requires managing upgrades, scaling, backups, and high availability yourself.
* **Control & Lock-in:** Self-hosted with OpenTelemetry keeps all data on your servers with zero vendor lock-in, whereas managed platforms tie you to proprietary agents and pricing.

**Clean up when done:**
```bash
docker compose down -v
```

The `-v` flag removes named volumes (Prometheus data, Grafana data, Loki data). Only use this if you are done exploring.

**Day-(73-76) - Obseravability devops link:** <https://github.com/AlfaizMansoor/90-DaysOfDevops/tree/main/observability-stack>

---