# Day 74 -- Node Exporter, cAdvisor, and Grafana Dashboards
## TASK-1
Node Exporter exposes Linux system metrics (CPU, memory, disk, filesystem, network) in Prometheus format.

1. I update my **`docker-compose.yml`** from Day 73 -- add the Node Exporter service:
```yaml
  node-exporter:
    image: prom/node-exporter:latest
    container_name: node-exporter
    ports:
      - "9100:9100"
    volumes:
      - /proc:/host/proc:ro
      - /sys:/host/sys:ro
      - /:/rootfs:ro
    command:
      - '--path.procfs=/host/proc'
      - '--path.sysfs=/host/sys'
      - '--path.rootfs=/rootfs'
      - '--collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)($$|/)'
    restart: unless-stopped
```

**Why these volume mounts?**
- `/proc` -- kernel and process information (CPU stats, memory info)
- `/sys` -- hardware and driver details
- `/` -- filesystem usage (disk space)

All mounted read-only (`ro`) -- Node Exporter only reads, never modifies.

2. Added it as a scrape target in **`prometheus.yml`**:
```yaml
scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  - job_name: "node-exporter"
    static_configs:
      - targets: ["node-exporter:9100"]
```

3. Restart the stack:
```bash
docker compose up -d
```

Verify Node Exporter is healthy:
```bash
curl http://localhost:9100/metrics | head -20
curl http://localhost:9100/metrics | head -20
  % Total    % Received % Xferd  Average Speed  Time    Time    Time   Current
                                 Dload  Upload  Total   Spent   Left   Speed
  0      0   0      0   0      0      0      0                              0# HELP go_gc_duration_seconds A summary of the wall-time pause (stop-the-world) duration in garbage collection cycles.
# TYPE go_gc_duration_seconds summary
go_gc_duration_seconds{quantile="0"} 1.5339e-05
go_gc_duration_seconds{quantile="0.25"} 2.2151e-05
go_gc_duration_seconds{quantile="0.5"} 2.642e-05
go_gc_duration_seconds{quantile="0.75"} 3.2381e-05
go_gc_duration_seconds{quantile="1"} 4.1758e-05
go_gc_duration_seconds_sum 0.00027674
go_gc_duration_seconds_count 10
# HELP go_gc_gogc_percent Heap size target percentage configured by the user, otherwise 100. This value is set by the GOGC environment variable, and the runtime/debug.SetGCPercent function. Sourced from /gc/gogc:percent.
# TYPE go_gc_gogc_percent gauge
go_gc_gogc_percent 100
# HELP go_gc_gomemlimit_bytes Go runtime memory limit configured by the user, otherwise math.MaxInt64. This value is set by the GOMEMLIMIT environment variable, and the runtime/debug.SetMemoryLimit function. Sourced from /gc/gomemlimit:bytes.
# TYPE go_gc_gomemlimit_bytes gauge
go_gc_gomemlimit_bytes 9.223372036854776e+18
# HELP go_goroutines Number of goroutines that currently exist.
# TYPE go_goroutines gauge
go_goroutines 9
# HELP go_info Information about the Go environment.
# TYPE go_info gauge
```

Check Prometheus Targets page -- `node-exporter` should show as `UP`.

Run these queries in Prometheus to see host metrics:
```promql
# CPU: percentage of time spent idle (per core)
node_cpu_seconds_total{mode="idle"}

node_cpu_seconds_total{cpu="0", instance="node-exporter:9100", job="node-exporter", mode="idle"}	45353.53
node_cpu_seconds_total{cpu="1", instance="node-exporter:9100", job="node-exporter", mode="idle"}	48302
node_cpu_seconds_total{cpu="10", instance="node-exporter:9100", job="node-exporter", mode="idle"}	47058.68
node_cpu_seconds_total{cpu="11", instance="node-exporter:9100", job="node-exporter", mode="idle"}	49227.59
node_cpu_seconds_total{cpu="2", instance="node-exporter:9100", job="node-exporter", mode="idle"}	41233
node_cpu_seconds_total{cpu="3", instance="node-exporter:9100", job="node-exporter", mode="idle"}	44932.64
```

```promql
# Memory: total vs available
node_memory_MemTotal_bytes
node_memory_MemAvailable_bytes

{instance="node-exporter:9100", job="node-exporter"}	72.16425309815473
```

```promql
# Memory usage percentage
(1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100
```

```promql
# Disk: filesystem usage percentage
(1 - node_filesystem_avail_bytes / node_filesystem_size_bytes) * 100
```

```promql
# Network: bytes received per second
rate(node_network_receive_bytes_total[5m])

{device="eth0", instance="node-exporter:9100", job="node-exporter"}	50.86666666666666
{device="lo", instance="node-exporter:9100", job="node-exporter"}	0```

```

---

## TASK-2
cAdvisor (Container Advisor) monitors resource usage and performance of running Docker containers.

1. I add it to my **`docker-compose.yml`**:
```yaml
  cadvisor:
    image: gcr.io/cadvisor/cadvisor:latest
    container_name: cadvisor
    ports:
      - "8081:8080"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - /sys:/sys:ro
      - /var/lib/docker/:/var/lib/docker:ro
    restart: unless-stopped
```

**Why these volume mounts?**
- Docker socket (`docker.sock`) -- lets cAdvisor discover and query running containers
- `/sys` -- kernel-level container stats (cgroups)
- `/var/lib/docker/` -- container filesystem information

2. Add cAdvisor as a Prometheus scrape target to **`prometheus.yml`**:
```yaml
  - job_name: "cadvisor"
    static_configs:
      - targets: ["cadvisor:8080"]
```

3. Restart and verify:
```bash
docker compose up -d
```

Open `http://localhost:8080` to see the cAdvisor web UI. Click on Docker Containers to see per-container stats.

I run these queries in Prometheus:
```promql
# CPU usage per container (in seconds)
rate(container_cpu_usage_seconds_total{name!=""}[5m])

# Memory usage per container
container_memory_usage_bytes{name!=""}

# Network received bytes per container
rate(container_network_receive_bytes_total{name!=""}[5m])

# Which container is using the most memory?
topk(3, container_memory_usage_bytes{name!=""})
```

The `{name!=""}` filter removes aggregated/system-level entries and shows only named containers.

#### What is the difference between Node Exporter and cAdvisor? When would you use each?
* 
| Node-Exporter | Cadvisor | 
| :---: | :---: | 
| Shows Total CPU, RAM, Disk Usage and Network Traffic of Linux server | Shows Total CPU, RAM, Disk Usage and Network Traffic of a specific Docker Container |  
| We can check the load on servers and disk Usage in production | To check the Load on multiple servers | 

---

## TASK-3
Grafana is the visualization layer. It connects to Prometheus (and later Loki) and lets you build dashboards, set alerts, and share views with your team.

1. Add Grafana to my **`docker-compose.yml`**:
```yaml
  grafana:
    image: grafana/grafana-enterprise:latest
    container_name: grafana
    ports:
      - "3000:3000"
    volumes:
      - grafana_data:/var/lib/grafana
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=admin123
    restart: unless-stopped
```

2. Added the volume at the bottom of my compose file:
```yaml
volumes:
  prometheus_data:
  grafana_data:
```

3. Restart:
```bash
docker compose up -d
```

Open `http://localhost:3000`. Log in with `admin` / `admin123`.

**Add Prometheus as a datasource:**
1. Go to Connections > Data Sources > Add data source
2. Select Prometheus
3. Set URL to `http://prometheus:9090` (use the container name, not localhost -- they are on the same Docker network)
4. Click Save & Test -- you should see "Successfully queried the Prometheus API"

---

## TASK-4
Create a dashboard that shows the health of your system at a glance.

1. Go to Dashboards > New Dashboard > Add Visualization
2. Select Prometheus as the datasource

**Panel 1 -- CPU Usage (Gauge):**
```promql
100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```
- Visualization: Gauge
- Title: "CPU Usage %"
- Set thresholds: green < 60, yellow < 80, red >= 80

**Panel 2 -- Memory Usage (Gauge):**
```promql
(1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100
```
- Visualization: Gauge
- Title: "Memory Usage %"

**Panel 3 -- Container CPU Usage (Time Series):**
```promql
rate(container_cpu_usage_seconds_total{name!=""}[5m]) * 100
```
- Visualization: Time series
- Title: "Container CPU Usage"
- Legend: `{{name}}`

**Panel 4 -- Container Memory Usage (Bar Chart):**
```promql
container_memory_usage_bytes{name!=""} / 1024 / 1024
```
- Visualization: Bar chart
- Title: "Container Memory (MB)"
- Legend: `{{name}}`

**Panel 5 -- Disk Usage (Stat):**
```promql
(1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) * 100
```
- Visualization: Stat
- Title: "Disk Usage %"

Save the dashboard as "DevOps Observability Overview".

![alt text](<Screenshot From 2026-11-30 22-17-04.png>)
![alt text](<Screenshot From 2026-11-30 20-56-14.png>)

---

## TASK-5
In production, you do not click through the UI to add datasources. You provision them with configuration files so the setup is repeatable.

1. Create the provisioning directory structure:
```bash
mkdir -p grafana/provisioning/datasources
mkdir -p grafana/provisioning/dashboards
```

2. Create **`grafana/provisioning/datasources/datasources.yml`**:
```yaml
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: false
```

3. Update the Grafana service in **`docker-compose.yml`** to mount the provisioning directory:
```yaml
  grafana:
    image: grafana/grafana-enterprise:latest
    container_name: grafana
    ports:
      - "3000:3000"
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=admin123
    restart: unless-stopped
```

4. Restart Grafana:
```bash
docker compose up -d grafana
```

Check Connections > Data Sources -- Prometheus should already be there without any manual setup.

#### Why is provisioning datasources via YAML better than configuring them manually through the UI?
* Datasource provisioning automatically configures the datasource(prometheus, loki and etc.) to the Grafana so we no need to add them manually on web UI.

---

## TASK-6
The Grafana community maintains thousands of pre-built dashboards. Import one for Node Exporter:

1. Go to Dashboards > New > Import
2. Enter dashboard ID: **1860** (Node Exporter Full)
3. Select your Prometheus datasource
4. Click Import

![alt text](<Screenshot From 2026-11-30 20-57-36.png>)

Explore the imported dashboard. It has dozens of panels covering CPU, memory, disk, network, and more -- all built on the same Node Exporter metrics you queried manually.

**Try another one:** Import dashboard ID **193** (Docker monitoring via cAdvisor). Select Prometheus as the datasource and explore container-level stats.

**Your full `docker-compose.yml` should now have these services:**
- `prometheus`
- `node-exporter`
- `cadvisor`
- `grafana`
- `notes-app` (from Day 73)

Verify all are running:
```bash
docker compose ps
```
![alt text](<Screenshot From 2026-11-30 20-59-54.png>)


**Running Containers on 4 different ports:**
![alt text](<Screenshot From 2026-11-30 23-01-00.png>)
*Note: container "notes-app" does not supports Prometheus that's why container is down.

**Day-(73-76) - Obseravability devops link:** <https://github.com/AlfaizMansoor/90-DaysOfDevops/tree/main/observability-stack>

---