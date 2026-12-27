# AWS Multi-Environment Cloud Platform

An event-driven file processing platform on AWS. A user requests an upload, sends the file straight to S3, and a background worker computes its SHA-256 and size, creates a thumbnail and records the job status.

Built with Terraform, ECS Fargate, S3, SQS, DynamoDB, KMS and GitHub Actions (OIDC).

## Architecture

```mermaid
flowchart LR
  U[Client] -->|HTTPS| CF[CloudFront]
  CF -->|upload page| WEB[(S3 web bucket)]
  CF -->|/jobs, /health| ALB[Public ALB]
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
- **Limited deploy role.** The ECS roles it creates must carry a permissions boundary.
- **Manual, approved deploys.** Apply runs only when started and approved, to avoid surprise cost.

## CI/CD

| Trigger | What runs |
|---|---|
| Push to main, pull request | Unit tests, terraform fmt and validate |
| Change under app/ on main | Build images and push to ECR |
| Pull request | terraform plan with a read-only role |
| Manual, with approval | terraform apply to dev |

## Recovery drill

Run once each on the dev stack, with one API task and one worker task.

| Failure | Result |
|---|---|
| API task stopped | ECS replaced it automatically. `/health` returned 503 for about 30 seconds. |
| Worker scaled to zero, then a file uploaded | The job stayed PENDING and reached DONE 34 seconds after the worker was restored by hand. |

A single API task means a task failure causes an outage. Running two or more tasks is the next improvement to test.

## Status

- Working: end-to-end upload test on a CI-deployed ECS stack, CI apply to dev, dead-letter queue alarm (email tested with a manually set alarm state).
- Deployed and tested: S3 + CloudFront upload page (browser upload reached DONE).
- Defined and planned, not deployed: prod environment (separate state, point-in-time recovery). It has no permissions boundary or CI deploy yet.

## Known limitations

- The ALB serves plain HTTP. Use test files only.
- Task security groups allow all outbound traffic.
- The read-only plan role can read Terraform state.
