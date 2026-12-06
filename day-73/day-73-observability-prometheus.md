# Day 73 -- Introduction to Observability and Prometheus
## TASK-1
Research and write short notes on:
1. What is observability? How is it different from traditional monitoring?
    - Monitoring tells you when something is wrong (alerts, thresholds)
    - Observability tells you why something is wrong (explore, query, correlate)

2. The three pillars of observability:
    - Metrics -- numerical measurements over time (CPU usage, request count, error rate). Tools: Prometheus, Datadog, CloudWatch
    - Logs -- timestamped text records of events (application output, error messages).Tools: Loki, ELK Stack, Fluentd
    - Traces -- the journey of a single request across multiple services. Tools: OpenTelemetry, Jaeger, Zipkin

3. Why do DevOps engineers need all three?
    - Metrics tell you what is broken (high error rate on /api/users)
    - Logs tell you why it broke (stack trace showing a database timeout)
    - Traces tell you where it broke (the payment service call took 12 seconds)

Draw or describe this architecture -- this is what you will build over the next 5 days:
```shell
    [Your App] --> metrics --> [Prometheus] --> [Grafana Dashboards]
    [Your App] --> logs    --> [Promtail]   --> [Loki] --> [Grafana]
    [Your App] --> traces  --> [OTEL Collector] --> [Grafana/Debug]
    [Host]     --> metrics --> [Node Exporter] --> [Prometheus]
    [Docker]   --> metrics --> [cAdvisor] --> [Prometheus]
```

---

## TASK-2
1. Create a project directory for this entire observability block -- you will keep adding to it over the next 5 days.
```bash
mkdir observability-stack && cd observability-stack
```

2. Create a prometheus.yml configuration file:
```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

##This tells Prometheus to scrape its own metrics every 15 seconds.
```

3. Create a docker-compose.yml to run Prometheus:
```yaml
services:
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
    restart: unless-stopped

volumes:
  prometheus_data:
```

4. Start Prometheus:
```bash
docker compose up -d
```

I open http://localhost:9090 in my browser. You should see the Prometheus web UI.

#### Verify: Go to Status > Targets. You should see one target (prometheus) with state UP.
![alt text](<Screenshot From 2026-11-29 18-53-22.png>)

---

## TASK-3
Explore the Prometheus UI and understand these concepts:

1. **Scrape targets** -- endpoints that Prometheus pulls metrics from at regular intervals (pull-based model)
2. **Metrics types:**
    - `Counter` -- only goes up (total requests served, total errors)
    - `Gauge` -- goes up and down (current CPU usage, memory in use, active connections)
    - `Histogram` -- distribution of values in buckets (request duration: how many took <100ms, <500ms, <1s)
    - `Summary` -- similar to histogram but calculates percentiles on the client side
3. **Labels** -- key-value pairs that add dimensions to metrics (e.g., http_requests_total{method="GET", status="200"})
4. **Time series** -- a unique combination of metric name + labels

Go to the Prometheus UI graph page (http://localhost:9090/graph) and run these queries:

``` bash
# How many metrics is Prometheus collecting about itself?
count({__name__=~".+"})
```
![alt text](<Screenshot From 2026-11-29 20-36-58.png>)

```bash
# How much memory is Prometheus using?
process_resident_memory_bytes
```
![alt text](<Screenshot From 2026-11-29 20-38-41.png>)

```bash
# Total HTTP requests to the Prometheus server
http_requests_total
```
![alt text](<Screenshot From 2026-11-29 20-39-57.png>)

```bash
# Break it down by handler
http_requests_total{handler="/api/v1/query"}
```

#### What is the difference between a counter and a gauge? Give one real-world example of each.
* **`Counter`**: only goes up (total requests served, total errors)
* **`Gauge`**: goes up and down (current CPU usage, memory in use, active connections)

---

## TASK-4
PromQL (Prometheus Query Language) is how you ask questions about your metrics. Run these queries in the Prometheus UI:

1. Instant vector -- current value of a metric:
```
up
Load time: 5ms
Resolution: 14s
Total time series: 1
```
This returns 1 (up) for each scrape target.

2. Range vector -- values over a time window:
```
http_requests_total[5m]
http_requests_total{code="200",handler="label_values",instance="localhost:9090",job="prometheus",method="get"}	26 @1795954416.971
26 @1795954431.971
26 @1795954446.971
26 @1795954461.971
26 @1795954476.971
26 @1795954491.971
26 @1795954506.971
26 @1795954521.971
26 @1795954536.971
26 @1795954551.971
26 @1795954566.971
26 @1795954581.971
26 @1795954596.971
26 @1795954611.971
26 @1795954626.971
26 @1795954641.971
26 @1795954656.971
27 @1795954671.971
27 @1795954686.971
27 @1795954701.971
```
Returns all values from the last 5 minutes.

3. Rate -- per-second rate of a counter over a time window:
```
rate(http_requests_total[5m])
{code="200",handler="alerts",instance="localhost:9090",job="prometheus",method="get"}	0
{code="200",handler="query",instance="localhost:9090",job="prometheus",method="get"}	0.007017543859649122
{code="200",handler="label_values",instance="localhost:9090",job="prometheus",method="get"}	0.003508771929824561
{code="200",handler="static",instance="localhost:9090",job="prometheus",method="get"}	0.003508771929824561
{code="200",handler="config",instance="localhost:9090",job="prometheus",method="get"}	0
{code="200",handler="targets",instance="localhost:9090",job="prometheus",method="get"}	0
{code="200",handler="query_range",instance="localhost:9090",job="prometheus",method="get"}	0
{code="200",handler="graph",instance="localhost:9090",job="prometheus",method="get"}	0.003508771929824561
{code="200",handler="rules",instance="localhost:9090",job="prometheus",method="get"}	0
{code="200",handler="status",instance="localhost:9090",job="prometheus",method="get"}	0
{code="200",handler="flags",instance="localhost:9090",job="prometheus",method="get"}	0
{code="200",handler="prometheus",instance="localhost:9090",job="prometheus",method="get"}	0.06666666666666667
{code="400",handler="query_range",instance="localhost:9090",job="prometheus",method="get"}	0.003508771929824561
```
This is the most common function you will use. Counters always go up -- rate() converts them to a useful per-second speed.

4. Aggregation -- sum across all label combinations:
```
sum(rate(prometheus_http_requests_total[5m]))
{}	0.09122807017543859
```

5. Filter by label:
```
prometheus_http_requests_total{code="200"}
prometheus_http_requests_total{code!="200"}
```
6. Arithmetic:
```
process_resident_memory_bytes / 1024 / 1024
```
This converts bytes to megabytes.

7. Top-K:
```
topk(5, prometheus_http_requests_total)
topk(5, http_requests_total)
http_requests_total{code="200",handler="prometheus",instance="localhost:9090",job="prometheus",method="get"}	1407
http_requests_total{code="200",handler="static",instance="localhost:9090",job="prometheus",method="get"}	71
http_requests_total{code="200",handler="query_range",instance="localhost:9090",job="prometheus",method="get"}	46
http_requests_total{code="200",handler="targets",instance="localhost:9090",job="prometheus",method="get"}	39
http_requests_total{code="200",handler="label_values",instance="localhost:9090",job="prometheus",method="get"}	27
```

#### Try this exercise: Write a PromQL query that shows the per-second rate of non-200 HTTP requests to Prometheus over the last 5 minutes. (Hint: use rate() with a label filter on code!="200")
* **`rate(http_requests_total{code!="200"} [5m])`**
![alt text](<Screenshot From 2026-11-29 21-56-37.png>)

---

## TASK-5
Prometheus needs something to monitor. Add a simple metrics-generating service.

1. I Update my `docker-compose.yml` to include a sample app that exposes Prometheus metrics:
```yml
services:
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    ports:
      - "9091:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
    restart: unless-stopped

  notes-app:
    image: trainwithshubham/notes-app:latest
    container_name: notes-app
    ports:
      - "8000:8000"
    restart: unless-stopped

volumes:
  prometheus_data:
```

2. Update `prometheus.yml` to scrape the app:
```yml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  - job_name: "notes-app"
    static_configs:
      - targets: ["notes-app:8000"]
```

3. Restart the stack:
```bash
docker compose up -d
```
Go back to Status > Targets. You should now see two targets. Generate some traffic to the app:
![alt text](<Screenshot From 2026-11-29 19-24-56.png>)

```
curl http://localhost:8000
curl http://localhost:8000
curl http://localhost:8000
```
* Note: Not all applications expose Prometheus metrics natively. In later days you will learn how Node Exporter, cAdvisor, and OTEL Collector act as metric exporters for systems that do not have built-in Prometheus support.

---

## TASK-6
Understand how Prometheus stores data:

1. Check how much disk space Prometheus is using:
```bash
docker exec prometheus du -sh /prometheus
```
2. Prometheus stores data in a local time-series database (TSDB). Default retention is 15 days. You can change it:
```yml
command:
  - '--config.file=/etc/prometheus/prometheus.yml'
  - '--storage.tsdb.retention.time=30d'
  - '--storage.tsdb.retention.size=1GB'
```
3. Check the TSDB status in the UI: Status > TSDB Status.

#### What happens when retention is exceeded? Why is a volume mount important for Prometheus data?
* **When retention is exceeded:** Prometheus automatically deletes the oldest time-series data blocks to stay within your time.
* **Why a volume mount is important:** stores metrices as data, prevents historical metrics from being wiped when the container restarts or updates.

**Day-(73-76) - Obseravability devops link:** <https://github.com/AlfaizMansoor/90-DaysOfDevops/tree/main/observability-stack>

---