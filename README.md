# Secure AWS Delivery Platform

An event-driven file processing platform on AWS. A user requests an upload, sends the file straight to S3, and a background worker computes its SHA-256 and size, creates a thumbnail and records the job status.

Built with Terraform, ECS Fargate, S3, SQS, DynamoDB, KMS and GitHub Actions (OIDC).

## Architecture

```mermaid
flowchart LR
  U[Client] -->|HTTPS| CF[CloudFront]
  CF -->|upload page| WEB[(S3 web bucket)]
  CF -->|/jobs, /health over HTTP| ALB["Public ALB (dev: CloudFront ranges only)"]
  ALB --> API[API on Fargate, private subnet]
  API --> DB[(DynamoDB)]
  U -->|presigned POST| S3[(S3 uploads)]
  S3 -->|event| Q[SQS]
  Q --> W[Worker on Fargate, private subnet]
  Q -->|after 3 receives| DLQ[Dead-letter queue]
  W --> S3
  W --> DB
  DLQ --> AL[CloudWatch alarm]
  AL --> SNS[SNS email]
```

## Design decisions

- **No NAT gateway.** Private tasks reach AWS through VPC endpoints. Interface endpoints are off by default and enabled for test sessions.
- **Encryption.** S3, SQS and DynamoDB use a customer-managed KMS key.
- **No stored AWS keys in CI.** GitHub Actions uses OIDC with separate roles for image push, plan and deploy.
- **Separate deploy roles for dev and prod.** Each has its own state key, and the ECS roles it creates must carry that environment's permissions boundary.
- **Manual, approved deploys.** Apply runs only when started and approved, to avoid surprise cost.

See [docs/design-decisions.md](docs/design-decisions.md) for full details and tradeoffs.

## CI/CD

| Trigger | What runs |
|---|---|
| Push to main, pull request | Unit tests, terraform fmt and validate |
| Change under app/ on main | Build images and push to ECR |
| Pull request | terraform plan for dev and prod with a read-only role |
| Manual, with approval | terraform apply to dev or prod (prod: main branch only) |

Unit tests (pytest) for the API and worker live in [`app/api/tests/`](app/api/tests/) and [`app/worker/tests/`](app/worker/tests/).

## Recovery drill

Run on the dev stack. The first two rows used one API task and one worker task; the third row used two API tasks and one worker task.

| Failure | Result |
|---|---|
| API task stopped (1 API task) | ECS replaced it automatically. `/health` returned 503 for about 30 seconds. The exact measuring command was not recorded, so methods may differ from the 2-task drill below. |
| Worker scaled to zero, then a file uploaded | The job stayed PENDING and reached DONE 34 seconds after the worker was restored by hand. |
| API task stopped (2 API tasks) | No failed requests in 120 `/health` checks at about one per second (2 s timeout; 120 × 200). Counts after the drill were API 2/2 and worker 1/1. |

Running two API tasks avoided failed health checks during a single-task stop in this test, unlike the earlier single-task baseline.

## Status

- Working: end-to-end upload test on a CI-deployed ECS stack, CI apply to dev, dead-letter queue alarm (email tested with a manually set alarm state).
- Deployed and tested: S3 + CloudFront upload page (browser upload reached DONE).
- Security hardening (dev): ALB ingress restricted to the CloudFront origin-facing prefix list (pl-b8a742d1), task egress narrowed to TCP 443 for the VPC CIDR plus S3/DynamoDB gateway endpoint prefix lists, and uploads CORS restricted to the CloudFront origin. Verified live: CloudFront /health returned 200, direct ALB /health timed out, and a browser upload reached DONE.
- Prod: deployed once through the approved workflow (59 resources). An upload reached DONE and the alarm email arrived (alarm state set manually). All 59 resources were destroyed afterwards. It has no upload page. This was before the security hardening: the narrower task egress is in the shared ECS module but has not been deployed or tested in prod.

## Cost

- **When running (test sessions):** ECS Fargate tasks, ALB, 4 interface VPC endpoints, and CloudFront (dev).
- **When destroyed (idle):** targeted dev destroy removes billed runtime resources; S3 and DynamoDB gateway endpoints remain (no hourly charge). Customer-managed KMS keys bill monthly.

## Known limitations

- The ALB serves plain HTTP. Use test files only.
- The dev ALB admits CloudFront origin-facing servers in general, not only this distribution. A secret origin header checked by the ALB would narrow this (not implemented).
- The prod ALB still allows HTTP from any address, because prod has no CloudFront.
- Dev and prod share one AWS account, and the deploy roles are not fully isolated: some EC2, ECS, load balancer, KMS and log permissions reach both.
- Prod reuses the container images in the dev ECR repositories.
- The read-only plan role can read Terraform state.
