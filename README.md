## Slides

```bash
cd slides
npm install
npm run dev
```

## Setup

- AWS CLI configured with credentials and a default region
- An EC2 KeyPair name for SSH access
- Node.js 18+ (for Slidev slides)

## Use Case 1: Static cluster (server + client)

### Deploy

```bash
aws cloudformation deploy --stack-name nomad-static \
  --template-file cloudformation/static-cluster.yaml \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides KeyName=<your-keypair>
```

### Get outputs

```bash
aws cloudformation describe-stacks --stack-name nomad-static \
  --query 'Stacks[0].Outputs'
```

Open the UI at:

```
http://<ServerPublicIP>:4646
```

## Use Case 2: Autoscaling cluster (server + ASG)

### Deploy

```bash
aws cloudformation deploy --stack-name nomad-autoscaling \
  --template-file cloudformation/autoscaling-cluster.yaml \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides KeyName=<your-keypair>
```

### Get outputs

```bash
aws cloudformation describe-stacks --stack-name nomad-autoscaling \
  --query 'Stacks[0].Outputs'
```

Open the UI at:

```
http://<ServerPublicIP>:4646
```

## Cleanup

```bash
aws cloudformation delete-stack --stack-name nomad-static
aws cloudformation delete-stack --stack-name nomad-autoscaling
```
