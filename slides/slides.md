---
title: HashiCorp Nomad Workshop
layout: cover
theme: default
---

# HashiCorp Nomad Workshop

Build, run, and scale jobs on AWS with Nomad

---

## Workshop goals

- Understand Nomad server and client roles
- Write and submit Nomad jobs using HCL
- Use the Nomad UI to operate a cluster
- Deploy a static cluster and an autoscaling cluster on AWS

---

## Agenda

1. Server & Client
2. Jobs and syntax
3. AWS Demo

---

# Basics

---

## What is Nomad?

- Single binary, lightweight scheduler
- Runs services, batch, and system jobs
- One control plane, mulitple clients

---

## Core components

- Server: control plane, consensus, scheduling decisions
- Client: runs tasks and reports status
- Job: the desired state for a workload
- Task group: set of tasks that run together on the same client
- Task: single unit of work (container, binary, etc.)
- Allocation: instance of a task group placed on a client

---

## Server quorum

- In production: 3 or 5 servers for Raft quorum
- `bootstrap_expect` controls initial quorum

---

## Client registration

- In clouds like AWS clients can auto-discover the server and register
- The following info is advertised:
- - Node ID, name, and IP addresses
- - Resources (CPU, memory, disk)
- - Enabled drivers and attributes (ex: docker)

---

## Server responsibilities

- Leader election (Raft)
- Job evaluation and scheduling
- Cluster state storage
- UI and API endpoints

---

## Client responsibilities

- Register with servers
- Run tasks and report allocations
- Provide resource availability (CPU, memory, disk)

---

## Client allocation patterns

- One client can run allocations from multiple jobs
- One job can spread across multiple clients
- Large jobs may need multiple clients to fit

---

## Allocation placement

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

## Leader election (Raft)

- Servers form a Raft cluster
- One leader, others are followers
- Leader handles scheduling and writes state

---

## Datacenters and regions

- Region: Failure domain for servers (usually 1 per cluster)
- Datacenter: Logical grouping of clients (dc1, dc2, ...)
- Jobs target datacenters

---

## Heartbeats and health

- Clients send heartbeats to server
- Missing heartbeats mark nodes as down
- Allocations can be rescheduled

---

## Ports to know

- 4646: HTTP API + UI
- 4647: RPC
- 4648: Serf gossip

---

## Port flows

```mermaid
flowchart LR
  CLI[CLI/UI] -->|4646| Server[Nomad Server]
  Client[Nomad Client] -->|4647 RPC| Server
  Client <--> |4648 Serf| Cluster[Gossip Mesh]
```

---

# Jobs and syntax

---

## HCL basics

- Human-friendly config language
- Blocks, attributes, and lists
- Comments use # or //

---

## Job structure

```hcl
job "example" {
  datacenters = ["dc1"]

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

- service: long-running services
- batch: finite work
- system: run on every eligible node

---

## Task groups

- Cohesive set of tasks
- Shared network and volumes
- Count controls scale

---

## Networking and ports

- Network blocks live at group level
- Ports can be static or dynamic
- Tasks reference ports by name

---

## Networking flow example

```mermaid
flowchart LR
  Group[Group network block] --> Port[Port db maps to 6379]
  Port --> Task[Task redis]
  Task --> Host[Host port dynamic]
  Host --> ClientIP[Client IP]
```

---

## Services and checks

- `service` block registers workloads
- Health checks are optional but useful
- UI surfaces service health

---

## Task drivers

- docker
- exec
- raw_exec
- java
- qemu

---

## Resources

- CPU and memory
- Soft and hard limits
- Scheduling depends on requested resources

---

## Updates and restarts

- `update` controls rollout strategy
- `restart` controls retry behavior
- `reschedule` handles failed allocations

---

## Custom attributes & Constraints/Affinities

- `node.class` for logical classes (infra, batch)
- `meta` for user-defined tags (role, zone)
- Constraints enforce placement
- Affinities express preference
- Jobs use constraints and affinities to control which clients the tasks land on

---

## Example: Client config & Job constraint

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

# AWS Demo

---

## UI overview

- Jobs, allocations, nodes
- Status and health indicators
- Built-in log viewer

---

## Two CloudFormation stacks

- Static cluster: server + client
- Autoscaling cluster: server + ASG

---

## Client auto-registration (AWS)

- Nomad supports auto-join on AWS via tag discovery
- Clients can find servers using `retry_join`
- Useful for scaling without hardcoded IPs

---

## Static cluster architecture

```mermaid
flowchart LR
  User --> Server[Nomad Server + UI + Job]
  Server --> C1[Client]
```

---

## Autoscaling cluster architecture

```mermaid
flowchart LR
  Job[Batch Job] --> Pending[Pending Allocations]
  Pending --> Autoscaler[Nomad Autoscaler]
  Autoscaler --> ASG[AWS Auto Scaling Group]
  ASG --> Clients[Nomad Clients]
```

---

## Autoscaling sequence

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

## Nomad Autoscaler pieces

- nomad-apm: reads Nomad metrics
- aws-asg: target plugin
- policy: connects metrics to scaling

---

## Autoscaler policy loop

- Read cluster utilization
- Decide desired capacity
- Update ASG via AWS API

---

## Scale down behavior

- Jobs finish
- Nodes drain gracefully
- ASG reduces desired capacity

---

## Live Demo

- Deploy clusters with CloudFormation
- Submit jobs via CLI and UI
- Observe autoscaling in action
- Inspect allocations and logs

---

## Questions?
