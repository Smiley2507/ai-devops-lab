# TechStream Self-Healing — Glossary

**Golden Signals** — The four health views of the service: Latency, Traffic, Errors, Saturation.

**Latency** — Time the service takes to answer a request, seen by the load balancer.

**Traffic** — Number of requests reaching the service per minute.

**Error Rate** — Share of requests answered with a server error (5xx), as a percentage of all requests in the same minute.

**Saturation** — How close the compute fleet is to its capacity, read as CPU utilisation.

**Fault mode** — A deliberately injected misbehaviour (error injection or CPU burn) that lives only in the running process; it disappears when the process restarts.

**Chaos run** — One execution of the chaos script: switch a fault mode on, then send traffic so the fault becomes visible.

**Incident** — The period during which the Error Rate stays above 5%.

**Self-heal** — The automatic reaction to an Incident: restart the service on every instance and add one instance to the fleet.

**Escalation** — Notifying the on-call engineer because an Incident outlived the Self-heal window (10 minutes).

**Insight** — A machine-generated finding that groups related anomalies and suggests a probable root cause.
