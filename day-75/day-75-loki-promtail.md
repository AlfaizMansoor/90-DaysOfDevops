# Day 75 -- Log Management with Loki and Promtail
## TASK-1: Understand the Logging Pipeline
Before writing any config, understand how the pieces fit together:

```
[Docker Containers]
       |
       | (write JSON logs to /var/lib/docker/containers/)
       v
  [Promtail]
       |
       | (reads log files, adds labels, pushes to Loki)
       v
    [Loki]
       |
       | (stores logs, indexes by labels)
       v
   [Grafana]
       |
       | (queries Loki with LogQL, displays logs)
       v
   [You]
```

Key differences from the ELK stack:
- Loki does **not** index the full text of logs -- it only indexes labels (like container name, job, filename)
- This makes Loki much cheaper to run and simpler to operate
- Think of it as "Prometheus, but for logs" -- same label-based approach

#### Why does Loki only index labels instead of full text? What is the trade-off?
* Indexing only metadata labels (app, container) instead of every word keeps the index 10x–100x smaller, lowers storage costs, and log ingestion is faster.
* **Trade-off**Full-text keyword searches (|= "error") are slower over large time ranges because Loki must decompress and scan raw log chunks on the fly rather than looking up pre-indexed words.

---

## TASK-2: Add Loki to the Stack
1. I create the Loki configuration file.

```bash
mkdir -p loki
```

2. I create **`loki/loki-config.yml`**:
```yaml
auth_enabled: false

server:
  http_listen_port: 3100

common:
  ring:
    instance_addr: 127.0.0.1
    kvstore:
      store: inmemory
  replication_factor: 1
  path_prefix: /loki

schema_config:
  configs:
    - from: 2020-10-24
      store: tsdb
      object_store: filesystem
      schema: v13
      index:
        prefix: index_
        period: 24h

storage_config:
  filesystem:
    directory: /loki/chunks
```

**What this config does:**
- `auth_enabled: false` -- single-tenant mode, no authentication needed
- `store: tsdb` -- uses Loki's time-series database for indexing
- `object_store: filesystem` -- stores log chunks on local disk
- `replication_factor: 1` -- single instance, no replication (fine for learning)

3. I added Loki to my **`docker-compose.yml`**:
```yaml
  loki:
    image: grafana/loki:latest
    container_name: loki
    ports:
      - "3100:3100"
    volumes:
      - ./loki/loki-config.yml:/etc/loki/loki-config.yml
      - loki_data:/loki
    command: -config.file=/etc/loki/loki-config.yml
    restart: unless-stopped
```

4. I added **`loki_data`** to your volumes section:
```yaml
volumes:
  prometheus_data:
  grafana_data:
  loki_data:
```

5. Start Loki:
```bash
docker compose up -d loki
```

6. Verify ki is running:
```bash
curl http://localhost:3100/ready
```

You should see `ready`.
![alt text](<Screenshot From 2026-12-01 11-28-07.png>)

---

## TASK-3: Add Promtail to Collect Container Logs
Promtail is the log collection agent. It reads Docker container log files from the host and pushes them to Loki.

```bash
mkdir -p promtail
```

1. I create **`promtail/promtail-config.yml`**:
```yaml
server:
  http_listen_port: 9080
  grpc_listen_port: 0

positions:
  filename: /tmp/positions.yaml

clients:
  - url: http://loki:3100/loki/api/v1/push

scrape_configs:
  - job_name: docker
    static_configs:
      - targets:
          - localhost
        labels:
          job: docker
          __path__: /var/lib/docker/containers/*/*-json.log
    pipeline_stages:
      - docker: {}
```

**What this config does:**
- `positions` -- tracks which log lines have already been shipped (like a bookmark)
- `clients` -- where to send logs (Loki endpoint)
- `__path__` -- the glob pattern to find Docker JSON log files on the host
- `pipeline_stages: docker: {}` -- parses the Docker JSON log format and extracts timestamp, stream (stdout/stderr), and the log message

2. Add Promtail to your **`docker-compose.yml`**:
```yaml
  promtail:
    image: grafana/promtail:latest
    container_name: promtail
    volumes:
      - ./promtail/promtail-config.yml:/etc/promtail/promtail-config.yml
      - /var/lib/docker/containers:/var/lib/docker/containers:ro
      - /var/run/docker.sock:/var/run/docker.sock
    command: -config.file=/etc/promtail/promtail-config.yml
    restart: unless-stopped
```

**Why these volume mounts?**
- `/var/lib/docker/containers` -- where Docker stores container log files (read-only)
- `/var/run/docker.sock` -- lets Promtail discover container metadata (names, labels)

3. Restart the stack:
```bash
docker compose up -d
```

Generate some logs by hitting the notes app:
```bash
for i in $(seq 1 20); do curl -s http://localhost:8000 > /dev/null; done
```

---

## TASK-4: Add Loki as a Grafana Datasource
You can add it manually through the UI or auto-provision it with YAML.

**Provision via YAML:**

1. I update my **`grafana/provisioning/datasources/datasources.yml`** (from day-74):
```yaml
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: false

  - name: Loki
    type: loki
    access: proxy
    url: http://loki:3100
    editable: false
```

2. Restart Grafana to pick up the new datasource:
```bash
docker compose restart grafana
```
![alt text](<Screenshot From 2026-12-01 12-04-44.png>)

---

## TASK-5: Query Logs with LogQL
LogQL is Loki's query language -- similar to PromQL but for logs.

Go to Grafana > Explore (compass icon). Select Loki as the datasource.

1. **Stream selector** -- filter logs by labels:
```logql
{job="docker"}
```
This shows all Docker container logs.
![alt text](<Screenshot From 2026-12-01 12-53-14.png>)


2. **Filter by container name:**
```logql
{container_name="prometheus"}
```

3. **Keyword search** -- filter log lines by content:
```logql
{job="docker"} |= "error"
```
`|=` means "line contains". This finds all log lines with the word "error".
![alt text](<Screenshot From 2026-12-01 12-54-55.png>)


4. **Negative filter:**
```logql
{job="docker"} != "health"
```
Excludes lines containing "health" (useful to filter out health check noise).
![alt text](<Screenshot From 2026-12-01 12-55-19.png>)


5. **Regex filter:**
```logql
{job="docker"} |~ "status=[45]\\d{2}"
```
Finds lines with HTTP 4xx or 5xx status codes.
![alt text](<Screenshot From 2026-12-01 12-55-54.png>)


6. **Log metric queries** -- count log lines over time:
```logql
count_over_time({job="docker"}[5m])
```
![alt text](<Screenshot From 2026-12-01 12-56-31.png>)


7. **Rate of logs per second:**
```logql
rate({job="docker"}[5m])
```

8. **Top containers by log volume:**
```logql
topk(5, sum by (container_name) (rate({job="docker"}[5m])))
```
![alt text](<Screenshot From 2026-12-01 12-59-09.png>)


**Exercise:** Write a LogQL query that finds all error logs from the notes-app container in the last 1 hour. Then write another query that counts how many error lines per minute.
![alt text](<Screenshot From 2026-12-01 13-58-00.png>)
![alt text](<Screenshot From 2026-12-01 14-18-03.png>)


---

## TASK-6: Correlate Metrics and Logs in Grafana
The real power of observability is correlation -- seeing metrics and logs together.

1. **Add a logs panel to your dashboard:**
   - Open the dashboard you built on Day 74
   - Add a new panel
   - Select Loki as the datasource
   - Query: `{job="docker"}`
   - Visualization: Logs
   - Title: "Container Logs"

2. **Use the Explore split view:**
   - Go to Explore
   - Click the split button (two panels side by side)
   - Left panel: Prometheus -- `rate(container_cpu_usage_seconds_total{name="notes-app"}[5m])`
   - Right panel: Loki -- `{container_name="notes-app"}`
   - Now you can see CPU spikes and the corresponding log output at the same time

![alt text](<Screenshot From 2026-12-01 13-20-07.png>)



3. **Time sync:** Click on a spike in the metrics graph and both panels will zoom to that time range. This is how you debug in production -- you see a metric anomaly and immediately check the logs from that exact moment.

#### How does having metrics and logs in the same tool (Grafana) help during incident response compared to checking separate systems?
*Note: notes-app container is not generating log and metrices.

**Day-(73-76) - Obseravability devops link:** <https://github.com/AlfaizMansoor/90-DaysOfDevops/tree/main/observability-stack>


---