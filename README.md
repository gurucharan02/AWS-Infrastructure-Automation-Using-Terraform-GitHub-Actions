# Project-03: AWS Infrastructure Automation Using Terraform & GitHub Actions

Provisions AWS infrastructure in **us-west-2** with Terraform, and automates deployment through GitHub Actions with format, validate, plan, manual approval, and apply stages.

## What gets created

- **Networking module:** VPC, two public subnets in separate availability zones, internet gateway, route table and associations, and a web security group
- **Compute module:** EC2 instance running Nginx (installed through User Data), with an IAM role and instance profile
- **Elastic IP** attached to the web server
- **S3 bucket** for application data, with versioning, AES256 encryption, and public access blocked
- **State backend:** S3 bucket for remote state and a DynamoDB table for state locking

The landing page is served at the `application_url` output.

## Repository layout

```
.
├── .github/workflows/
│   ├── bootstrap.yml        # One-time: creates the state bucket and lock table
│   └── terraform.yml        # Format, validate, plan, approval, apply, outputs
├── modules/
│   ├── networking/          # VPC, subnets, gateway, routes, security group
│   └── compute/             # EC2 instance, IAM role, instance profile
├── main.tf                  # Root configuration, calls both modules
├── variables.tf             # Input variables
├── outputs.tf               # Deployment outputs
├── .gitignore               # Keeps state, plans, and tfvars out of Git
└── README.md
```

## Prerequisites

- An AWS account with access to us-west-2
- A GitHub repository with Actions enabled
- Terraform 1.5 or later (for local runs)
- AWS CLI v2 (for local runs)

## One-time setup

### 1. Create the GitHub OIDC identity provider

In AWS: **IAM → Identity providers → Add provider**

- Provider type: **OpenID Connect**
- Provider URL: `https://token.actions.githubusercontent.com`
- Audience: `sts.amazonaws.com`

### 2. Create the deploy role

In AWS: **IAM → Roles → Create role → Web identity**

- Identity provider: `token.actions.githubusercontent.com`
- Audience: `sts.amazonaws.com`
- Name: `github-terraform-deploy`

Then replace the trust policy with this, using your account ID and repository path:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": [
            "repo:<OWNER>/<REPO>:ref:refs/heads/main",
            "repo:<OWNER>/<REPO>:environment:production"
          ]
        }
      }
    }
  ]
}
```

Attach a permissions policy to the role that grants only the EC2, S3, DynamoDB, and IAM actions this project uses, scoped to the resource names it creates.

### 3. Add GitHub secrets

In the repository: **Settings → Secrets and variables → Actions → Repository secrets**

| Secret | Value |
|---|---|
| `AWS_ROLE_ARN` | `arn:aws:iam::<ACCOUNT_ID>:role/github-terraform-deploy` |
| `ALLOWED_SSH_CIDR` | Your public IP with `/32`, for example `203.0.113.10/32` |

### 4. Create the approval environment

In the repository: **Settings → Environments → New environment**

- Name: `production`
- Enable **Required reviewers** and add yourself
- Under **Deployment branches**, select **Selected branches** and add `main`

### 5. Bootstrap the state backend

Run this once, manually: **Actions → Bootstrap Terraform State → Run workflow**

It creates the S3 state bucket (`tf-state-project03-<ACCOUNT_ID>`) with versioning, encryption, and public access blocked, plus the `terraform-locks` DynamoDB table.

### 6. Set the backend bucket name

In `main.tf`, set the backend bucket to the name the bootstrap run printed:

```hcl
backend "s3" {
  bucket         = "tf-state-project03-<ACCOUNT_ID>"
  key            = "project03/terraform.tfstate"
  region         = "us-west-2"
  dynamodb_table = "terraform-locks"
  encrypt        = true
}
```

## Running the pipeline

The **Terraform CI/CD** workflow runs on every push to `main`, and can also be started by hand.

1. **plan job:** runs `terraform fmt -check`, `init`, `validate`, and `plan`, then uploads the plan as the `tfplan` artifact
2. **apply job:** waits for approval from the `production` environment, downloads the saved plan, applies it, and writes the outputs to the job summary

To approve, open the run, click **Review deployments**, select `production`, and click **Approve and deploy**.

## Local usage

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan -var="allowed_ssh_cidr=<YOUR_IP>/32" -out=tfplan
terraform apply tfplan
```

Local runs need AWS credentials. Use `aws configure` or an SSO profile. Never commit credentials.

## Outputs

| Output | Description |
|---|---|
| `vpc_id` | ID of the VPC |
| `public_subnet_ids` | IDs of the two public subnets |
| `security_group_id` | ID of the web security group |
| `iam_role_name` | Name of the EC2 IAM role |
| `instance_id` | ID of the EC2 instance |
| `elastic_ip` | Elastic IP address of the web server |
| `application_url` | URL of the landing page |
| `s3_bucket_name` | Name of the application S3 bucket |

View them with `terraform output`, or in the job summary of the apply run.

## Security notes

- No AWS credentials are stored in the repository. GitHub Actions uses OIDC to assume the deploy role.
- The SSH port accepts connections only from `ALLOWED_SSH_CIDR`. HTTP is open to the internet.
- Terraform state is stored encrypted in S3, versioned, and locked through DynamoDB. State files are excluded from Git.
- The S3 application bucket blocks all public access.
- Changes to infrastructure require approval before the apply job runs.

## Cleanup

To remove the infrastructure, run `terraform destroy` with the same `allowed_ssh_cidr` value. The state bucket and lock table are created outside Terraform, so delete them manually when the project is finished.

## Troubleshooting

- **`Not authorized to perform sts:AssumeRoleWithWebIdentity`:** the trust policy's `sub` value doesn't match the workflow's subject. Check the repository path and the `AWS_ROLE_ARN` secret.
- **`Bucket does not exist` during init:** run the bootstrap workflow first, and check that the bucket name in `main.tf` matches it.
- **Apply job doesn't pause:** the `production` environment is missing a required reviewer.
- **`AccessDenied` during plan or apply:** the deploy role is missing an action. The error names it. Add it to the role's permissions policy.