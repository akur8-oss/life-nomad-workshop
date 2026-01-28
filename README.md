## Setup

- AWS CloudFormation Access
- Node.js (for Slidev slides)

> **Note**: You can deploy both use cases at the same time, but use different **Name** parameter values for each stack to avoid resource naming conflicts.

## Slides

```bash
cd slides
npm install
npm run dev
```

## Use Case 1: Static cluster (server + client)

### Deploy

1. Open the AWS CloudFormation console.
2. Click **Create stack** → **With new resources (standard)**
3. Select **Upload a template file** and upload `cloudformation/static-cluster.yaml`
4. Enter a **Stack name** and fill in the parameters:
   - **Name**: Must be unique across your deployments (used in resource naming).
5. Acknowledge the IAM capabilities checkbox and create the stack.

### Access

Once the stack is complete, go to the **Outputs** tab to find:
- **ServerPublicIP**: Public IP of the Nomad server
- **ClientPublicIP**: Public IP of the Nomad client
- **NomadUIURL**: Direct link to the Nomad UI

Open the Nomad UI at `http://<ServerPublicIP>:4646`

> **Note**: To access Nomad and any services running on the clients, use their **public IPs**.

### Run the Job

1. In the Nomad UI, go to **Jobs** → **Run Job**
2. Paste the contents of `jobs/redis-simple.hcl`
3. Click **Plan** then **Run**

This starts two services on the client:
- **Redis** on port 6379
- **RedisInsight** (Redis web UI) on port 5540

Access RedisInsight at `http://<ClientPublicIP>:5540`

## Use Case 2: Autoscaling cluster (server + ASG)

### Deploy

1. Open the AWS CloudFormation console.
2. Click **Create stack** → **With new resources (standard)**
3. Select **Upload a template file** and upload `cloudformation/autoscaling-cluster.yaml`
4. Enter a **Stack name** and fill in the parameters:
   - **Name**: Must be unique across your deployments (used in resource naming).
5. Acknowledge the IAM capabilities checkbox and create the stack.

### Access

Once the stack is complete, go to the **Outputs** tab to find:
- **ServerPublicIP**: Public IP of the Nomad server
- **NomadUIURL**: Direct link to the Nomad UI
- **ASGName**: Name of the Auto Scaling Group

Open the Nomad UI at `http://<ServerPublicIP>:4646`

> **Note**: To access Nomad and any services running on the clients, use their **public IPs**. Client IPs can be found in the EC2 console for instances in the Auto Scaling Group.

### Run the Jobs

Before running, edit `jobs/autoscaler.hcl`:
- **Line 35**: Change the AWS region to match your deployment region.
- **Line 74**: Change the ASG name to match your stack's Name parameter (format: `nomad-<Name>-clients`).

1. In the Nomad UI, go to **Jobs** → **Run Job**
2. Paste the contents of `jobs/autoscaler.hcl` and run it. This starts the Nomad Autoscaler on the server.
3. Next, run `jobs/batch-job.hcl`. This creates 8 CPU-intensive batch allocations.

**What happens:**
- The batch job allocations will initially have "Placement Failures" due to the constraints (attribute and resource constraints).
- The Nomad Autoscaler detects the allocation resource (CPU) requirements and scales up the ASG to meet demand (total CPU available).
- Once new clients join the cluster, the allocations get placed.
- The batch job eventually completes successfully.

## Cleanup

1. Open the AWS CloudFormation console.
2. Select your stack.
3. Click **Delete** and confirm.
