---
title: HashiCorp Nomad Workshop
layout: cover
theme: default
---

# HashiCorp Nomad Workshop

An open-source, flexible, and easy-to-use workload orchestrator.

---

## Agenda

1. Nomad Overview
2. Jobs & Scheduling
3. Autoscaling & AWS
4. Demo/Workshop

---
layout: center
---

# Basics

---

## What is Nomad?

- **Single binary, lightweight scheduler** 
  - Nomad ships as one binary with no external dependencies. Minimal container images are also provided.
- **Runs services, batch, and system jobs** 
  - Nomad handles long-running services (web apps, APIs), finite batch jobs (data processing, ETL), and system jobs (monitoring agents on every node).
- **One control plane, multiple clients**
  - A small set of one or more servers handles all scheduling decisions while many client nodes execute the actual workloads.
- [Intro to Nomad - Video - 12m13s](https://www.youtube.com/watch?v=s_Fm9UtL4YU)
  - Great high-level introduction presented by HashiCorp's CTO

---

## Comparison to Kubernetes

| **Dimension** | **Nomad** | **Kubernetes** |
|------|-------|------------|
| Core goal | General-purpose workload orchestrator | Container-first orchestration platform |
| Architecture | Client/server, single binary/container | Multi-component control plane (API server, etcd, controllers) |
| Service discovery | Built-in service registration & health checks; optional Consul for DNS/mesh | Built-in via Services + DNS |
| Autoscaling | Supported via Nomad Autoscaler | Supported via HPA/VPA; node scaling via Cluster Autoscaler |
| Networking model | Simple, pluggable | Advanced, opinionated, sometimes complex |
| Service mesh | Via integrations (ex: Consul service mesh) | Via external projects (Istio, Linkerd, etc.) |
| Multi-cluster / region | Native multi-region federation | Multi-cluster via external tooling/patterns |
| Extensibility | Limited but clean | Extremely extensible (CRDs, controllers) |
| Vendor lock-in risk | Moderate (HashiCorp ecosystem) | Low (widely supported, many vendors) |

<style>
td {
  font-size: .6em;
}
</style>

---

## Why Slope chose Nomad

- Simple, standalone deployment
  - All orchestration functionality we needed comes essentially out-of-the-box
- Layer of abstraction between application and hardware
  - Allows easy orchestration of multiple types of containers for a single job
- Fast scalability
  - [1 million container challenge](https://www.hashicorp.com/en/c1m)
    - _1,000,000 Docker containers on 5,000 hosts in 1 AWS region in under 5 minutes_
  - [2 million container challenge](https://www.hashicorp.com/en/c2m)
    - _2,000,000 Docker containers on 6,100 hosts in 10 AWS regions in 22 minutes_
  - AWS Batch could easily take 15-30 mins to spin up just 1,000 containers.

---

## Core components

- **Server** — Servers form a cluster that handles job scheduling, maintains cluster state via Raft consensus, and exposes the API/UI. It's common to run 3 or 5 servers for high availability.
- **Client** — The worker nodes that execute tasks. Clients register with servers, advertise available resources, and run task drivers (Docker, exec, etc.).
- **Job** — A declarative specification of your desired workload state, written in HCL. Jobs define what to run, how many instances, and where.
- **Task group** — A set of tasks that must run together on the same client node. Tasks in a group share networking and can share volumes.
- **Allocation** — A concrete instance of a task group placed on a specific client. If your job has `count = 3`, Nomad creates 3 allocations.
- **Task** — The smallest unit of work: a single container, binary, or script to execute.

---

## Server quorum

- **Raft quorum** — Raft consensus requires a majority to make progress. With 3 servers, you can tolerate 1 failure; with 5 servers, you can tolerate 2 failures. More than 5 adds latency without significant benefit. One server works for local development or for testing, but for production 3 or 5 is recommended.
- **One leader** — Only the leader accepts writes (job submissions, state changes). Followers replicate the leader's log and serve read requests.
- **Leader handles scheduling and writes state** — When the leader fails, a new election occurs automatically. Clients reconnect to the new leader with minimal disruption.

---

## Client registration

- **Advertised information** — When a client registers, it shares:
  - **Node ID, name, and IP addresses** — Unique identifier and network location for the scheduler
  - **Resources (CPU, memory, disk)** — Available capacity that Nomad uses for bin-packing allocations
  - **Enabled drivers and attributes** — Which task drivers are available (Docker, exec, Java) and node metadata for constraint matching

---

## Server responsibilities

- **Leader election (Raft)** — Servers use the Raft protocol to elect a leader who handles all writes and scheduling decisions. Followers replicate state and can become the leader if needed.
- **Job evaluation and scheduling** — When you submit a job, the leader evalutes the job requirements (an evaluation), runs the scheduler to find optimal placement, and creates allocations.
- **Cluster state storage** — All jobs, allocations, and node states are stored and replicated across servers.
- **UI and API endpoints** — Servers expose HTTP endpoints for the web UI, CLI, and API access.

---

## Client responsibilities

- **Register with servers** — On startup, clients connect to servers via RPC (port 4647), share their capabilities, and join the cluster's gossip network (port 4648).
- **Provide resource availability** — Clients advertise total and available CPU, memory, and disk. The scheduler uses this for bin-packing decisions to maximize resource utilization.
- **Run tasks and report allocations** — Clients execute allocations using the appropriate task driver (Docker, exec, etc.) and continuously report status back to servers.

---

## Client allocation patterns

- **One client can run allocations from multiple jobs** — Nomad bin-packs allocations onto clients to maximize utilization. A single client might run parts of your web app, a monitoring agent, and a batch job simultaneously.
- **One job can spread across multiple clients** — For high availability and parallelism, a job with `count = 10` will place allocations across available clients, respecting constraints and resource limits.
- **Large jobs may need multiple clients to fit** — If your job requests more resources than a single client has, Nomad distributes allocations accordingly. Jobs can also use `spread` stanzas to ensure even distribution.
- **Nodes drain gracefully** — Before termination, Nomad drains the node: it stops accepting new allocations and migrates existing ones to other clients. This avoids sudden workload terminations.

---

## Allocation placement example

```mermaid
flowchart TB
  subgraph Jobs
    J1[Job A: count=2]
    J2[Job B: count=1]
    J3[Job C: count=3]
  end
  subgraph Clients
    C1[Client 1]
    C2[Client 2]
  end
  J1 -->|alloc 1| C1
  J1 -->|alloc 2| C2
  J2 -->|alloc 1| C1
  J3 -->|alloc 1| C1
  J3 -->|alloc 2| C2
  J3 -->|alloc 3| C2
```

---

## Server <-> client flow

```mermaid
flowchart LR
  User[User / CLI / UI] --> API[Nomad Server API]
  API --> Eval[Scheduler]
  Eval --> Alloc[Allocation]
  Alloc --> Client[Nomad Client]
  Client --> Task[Task Driver]
```

---

## Datacenters and regions

- **Region** — A failure domain for servers, typically one Nomad cluster per region. Regions can federate for cross-region job management, but each region operates independently.
- **Datacenter** — A logical grouping of clients within a region (e.g., `dc1`, `us-east-1a`). Datacenters usually map to availability zones or physical locations.
- **Jobs target datacenters** — In your job spec, `datacenters = ["dc1", "dc2"]` controls where allocations can be placed.

---

## Heartbeats and health

- **Heartbeats** — Clients periodically ping the server to prove they're alive.
- **Down nodes** — If a client misses too many heartbeats, the server marks it as `down` and its allocations as `lost`.
- **Allocations can be rescheduled** — When a node goes down, Nomad evaluates affected jobs and reschedules allocations to healthy clients based on the job's `reschedule` policy.

---

## Ports to know

- **4646: HTTP API + UI** — All user-facing traffic: web dashboard, CLI commands, and API calls.
- **4647: RPC** — Internal communication between servers and clients. Clients use this to register, send heartbeats, and receive allocation instructions.
- **4648: Serf gossip** — Peer-to-peer protocol for cluster membership and failure detection. Servers and clients use this to discover each other.

---
layout: center
---

# Jobs & Scheduling

---

## HCL basics

- **Human-friendly config language** — HCL (HashiCorp Configuration Language). It's used across Terraform, Vault, Consul, and Nomad.
- **Syntax** — Uses nested blocks (`job { }`, `group { }`), key-value attributes (`driver = "docker"`), and lists (`datacenters = ["dc1", "dc2"]`). Single-line comments start with `#` or `//`. Multi-line comments use `/* */`.

---

## Job structure

```hcl
job "example" {
  datacenters = ["dc1"]
  
  # Example comment.
  group "group" {
    task "task" {
      driver = "docker"
    }
  }
}
```

---

## Job lifecycle

```mermaid
flowchart LR
  Submit[Job submission] --> Eval[Evaluation]
  Eval --> Plan[Plan]
  Plan --> Alloc[Allocation]
  Alloc --> Run[Running]
  Run --> Done[Complete/Failed]
  Done --> Resched[Reschedule if needed]
```

---

## Job types

- **service** — Long-running workloads like web servers, APIs, and databases. Nomad keeps them running indefinitely, restarts on failure, and supports rolling updates.
- **batch** — Finite work that runs to completion (data pipelines, ETL jobs, report generation, etc). Nomad tracks their success/failure and can retry failed tasks.
- **system** — Runs one instance on every eligible client node. Useful for log collectors or monitoring agents.

---

## Task groups

- **Co-located** — Tasks in a group are co-located on the same client.
- **Shared network and volumes** — All tasks in a group share the same network namespace and can mount the same ephemeral or host volumes.
- **Count controls scale** — The `count` attribute determines how many instances of the entire group to run. `count = 3` means 3 allocations, each running all tasks in the group.

---

## Networking and ports

- **Network blocks** — Define `network { }` inside your group to configure networking for all tasks. This sets the network mode (host, bridge, etc) and port mappings.
- **Ports can be static or dynamic** — Static ports (`static = 8080`) reserve a specific port. Dynamic ports let Nomad pick an available port, which is then exposed via environment variables.
- **Tasks reference ports by name** — Define ports with labels (`port "http" { }`), then reference them in tasks and service checks. This decouples configuration from specific port numbers.

---

## Services and checks

- **`service` block** — Define a service to register with Nomad's built-in service discovery or Consul. Other jobs can discover your service by name.
- **Health checks** — Add `check` blocks to define HTTP, TCP, or script-based health checks. Failed checks can trigger restarts.

---

## Task drivers

- **docker** — The most common driver. Runs containers from any Docker registry. Supports all Docker features: volumes, networking, resource limits.
- **exec** — Runs binaries in an isolated environment using cgroups and chroot.
- **raw_exec** — Runs commands with no isolation, as the Nomad client user.
- **java** — Runs Java JARs directly without Docker.
- **qemu** — Runs full virtual machines.

---

## Resources

- **CPU and memory** — Every task must declare resource requirements. CPU is measured in MHz (e.g., `cpu = 500` for 500 MHz). Memory is in MB (e.g., `memory = 256`).
- **Soft and hard limits** — `memory` is a hard limit; exceeding it may kill the task. `memory_max` sets a soft limit for burstable workloads. CPU is soft; tasks can burst if capacity is available.

---

## Updates and restarts

- **`update` controls rollout strategy** — Configure rolling updates with `max_parallel`, `health_check`, `min_healthy_time`, and `canary` settings. Supports blue-green and canary deployment patterns.
- **`restart` controls retry behavior** — When a task crashes, Nomad can automatically restart it based on `attempts`, `interval`, and `delay` settings. Prevents restart loops with configurable backoff.
- **`reschedule` handles failed allocations** — If an allocation repeatedly fails on a node, Nomad can move it to a different client. Configured via `attempts`, `interval`, and `unlimited`.

---

## Client attributes, constraints and affinities

- **Client attributes** - Clients can have custom attributes which jobs can use to express scheduling requirements and preferences. Constraints enforce placement while affinities express preference.

```hcl
client {
  node_class = "batch"
  meta {
    zone = "us-east-1a"
    gpu  = "true"
  }
}
```

```hcl
constraint {
  attribute = "${node.class}"
  value     = "batch"
}

affinity {
  attribute = "${meta.zone}"
  value     = "us-east-1a"
  weight    = 50
}
```

---
layout: center
---

# Autoscaling & AWS

---

## Client auto-registration

- **Nomad supports auto-join on AWS via tag discovery** — Clients use the `provider = "aws"` auto-join feature to discover servers by EC2 tags.
- **Clients can find servers using `retry_join`** — Configure `retry_join = ["provider=aws tag_key=nomad-role tag_value=server"]` and clients automatically find and connect to servers.

---

## UI overview

- **Jobs, allocations, nodes** — The dashboard is organized in a hierarchical way: see all jobs, drill into a job's allocations, and inspect which nodes are running what.
- **Status and health indicators** — Status badges show running/pending/failed states at every level.
- **Built-in log viewer** — stdout/stderr can be streamed from any allocation directly in the browser without needing SSH setup.

---

## Nomad Autoscaler

- **Overview** - Nomad Autoscaler is a nomad-compatible autoscaling service that monitors and automatically scales cloud resources.
- **Plugin system** - The Nomad Autoscaler has user-configurable plugins that are used to determine what to monitor (Nomad metrics, Prometheus, etc) and how to apply scaling decisions.
- **Scaling policies** - Scaling policies are user-defined policies that describe how scaling should be done.
- **AWS Auto Scaling Groups (ASG)** - For AWS, the Nomad Autoscaler has an auto scaling group (ASG) plugin that allows it to update the desired capacity on the ASG.

---

## Autoscaler policy loop

- **Read cluster utilization** — At every evaluation interval (default 10s), Nomad Autoscaler queries the monitoring source (ex: Nomad resource usage) for changes.
- **Decide desired capacity** — Based on the scaling policy (ex: "maintain enough capacity for pending allocations + 20% buffer"), it calculates the target instance count.
- **Update ASG via AWS API** — If the desired count is higher than the current count, the Autoscaler calls `SetDesiredCapacity` on the ASG. If unused client nodes need to be terminated, Nomad will call `TerminateInstanceInAutoScalingGroup` to atomically remove instances from the ASG while at the same time decrementing the desired capacity on the ASG.

---

## Disable AZRebalance for Nomad ASGs

**Problem:** AWS Auto Scaling Groups have a built-in `AZRebalance` process that automatically terminates instances to maintain even distribution across Availability Zones. This can kill Nomad clients running active workloads without warning.

**Solution:** Suspend the `AZRebalance` process for ASGs running Nomad clients:

```bash
aws autoscaling suspend-processes \
  --auto-scaling-group-name nomad-clients-asg \
  --scaling-processes AZRebalance
```

---

## Autoscaling Sequence

```mermaid
sequenceDiagram
  participant User
  participant Nomad
  participant Autoscaler
  participant ASG
  participant Clients
  User->>Nomad: submit batch job
  Nomad-->>Autoscaler: pending allocations
  Autoscaler->>ASG: set desired capacity
  ASG->>Clients: launch instances
  Clients->>Nomad: register
  Nomad->>Clients: place allocations
```

---
layout: center
---

# Demo

---

## Two CloudFormation stacks

- **Static cluster: server + client** — One server instance handles scheduling and one client runs the jobs.
- **Autoscaling cluster: server + ASG** — A dynamic cluster where client count scales based on demand. The Nomad Autoscaler watches pending allocations and adjusts the AWS Auto Scaling Group accordingly.

---
layout: center
---

## Questions?
