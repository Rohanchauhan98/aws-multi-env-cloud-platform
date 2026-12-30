# Design Decisions

This document records the main architecture, security, availability, and cost decisions for the Secure AWS Delivery Platform, along with known tradeoffs.

## 1. VPC endpoints instead of a NAT gateway

- Private ECS tasks run without public IPs or a NAT gateway.
- S3 and DynamoDB use **gateway endpoints** (no hourly charge).
- `ecr.api`, `ecr.dkr`, `logs`, and `sqs` use **interface endpoints**, controlled by `var.interface_endpoint_services` (empty by default).
- **Tradeoff:** slightly more teardown/setup discipline in test sessions, in exchange for avoiding always-on NAT gateway cost.

## 2. Network hardening (Block 3)

- **ALB ingress (dev):** restricted on TCP `80` to the AWS-managed CloudFront origin-facing prefix list (`pl-b8a742d1` in `ap-southeast-2`). Configured via optional `alb_ingress_prefix_list_id` in `modules/ecs` so `prod` (which does not yet have CloudFront) remains reachable for direct tests.
  - Verified live: `GET /health` via CloudFront returned `200`; direct ALB `GET /health` timed out.
  - Limit: the prefix list is shared by CloudFront distributions, so another distribution could point at this ALB. A secret origin header checked by an ALB listener rule would narrow this (not implemented).
- **Prod status:** prod was deployed and destroyed before this hardening. The new egress rules apply to prod through the shared module but have not been deployed or tested there.
- **Task egress:** replaced open `-1` to `0.0.0.0/0` rules on both API and worker task security groups with TCP `443` only to:
  - `var.vpc_cidr` (reaches interface endpoints without creating a dependency on the optional endpoint security group)
  - S3 gateway endpoint prefix list
  - DynamoDB gateway endpoint prefix list
- **Uploads S3 CORS (dev):** restricted `POST` uploads to the exact CloudFront HTTPS origin. Because `module.web` depends on `module.ecs` (ALB DNS) which depends on `module.pipeline` (bucket/table/queue), passing the CloudFront URL back into `module.pipeline` would create a Terraform cycle. Instead, `module.pipeline` exposes `manage_cors` (default `true`), `dev` sets `manage_cors = !var.enable_web`, and `envs/dev/web.tf` creates `aws_s3_bucket_cors_configuration.uploads_web`.
  - Verified live: browser upload via CloudFront reached `DONE` (`size_bytes: 2200354`, SHA-256 computed, thumbnail created).

## 3. Encryption, queueing, and failure handling

- S3 uploads, SQS/DLQ, and DynamoDB use a customer-managed KMS key.
- S3 `ObjectCreated:*` events under `uploads/` send messages to SQS (`receive_wait_time_seconds = 20`, `visibility_timeout_seconds = 60`).
- Messages move to a dead-letter queue after `maxReceiveCount = 3`, with a CloudWatch alarm notifying SNS email. (Email tested by manually setting the alarm state; automatic worker failure path is untested.)

## 4. CI/CD and IAM guardrails

- No long-lived AWS access keys in GitHub. Workflows authenticate via GitHub OIDC with separate roles for image push, read-only plan, dev deploy, and prod deploy.
- ECS roles created by deploy roles must carry an environment permissions boundary (`dev-role-boundary` / `prod-role-boundary`).
- Deploys are manual and require approval; the GitHub `prod` environment allows `main` only with a required reviewer and admin bypass disabled.

## 5. Availability (Block 2)

- `dev` runs `api_desired_count = 2` (worker `1`).
- Earlier 1-task API stop baseline: `/health` returned `503` for about 30 seconds (exact measuring command was not recorded, so methods may differ).
- 2-task API stop drill: stopping one `dev-api` task produced **no failed requests in 120 `/health` checks** at about one per second (2 s timeout; 120 x `200`). Post-drill counts were API `2/2` and worker `1/1`. (Not a claim of zero downtime.)

## 6. Cost controls

- Interface endpoints are off by default and enabled only during live test sessions.
- Targeted `dev` destroy removes billed runtime resources (`module.web`, `module.ecs`, interface endpoints, endpoint SG) while keeping free S3/DynamoDB gateway endpoints and ECR repos.
- `prod` was deployed once (59 resources), tested end-to-end, and destroyed (59 resources).
- **Still billed when idle:** customer-managed KMS keys bill monthly.

## 7. Known limitations and tradeoffs

- **Plain HTTP on the ALB.** CloudFront serves HTTPS to clients, but origin traffic to the ALB is HTTP. Use test files only.
- **Single AWS account.** Dev and prod deploy roles are not fully isolated: some EC2, ECS, load balancer, KMS, and log permissions can reach both.
- **Shared ECR repos.** Dev owns the ECR repositories (`force_delete = true`). A full dev destroy removes images that prod references (tag `f32d5f4`).
- **Prod uploads bucket protection.** `force_destroy = false`, so it must be emptied before destroying prod.
- **Plan role reads state.** The read-only CI plan role can read Terraform state from the state bucket.
- **Untested paths:** fork PRs cannot assume OIDC roles; end-to-end worker failure into the DLQ has not been triggered organically.