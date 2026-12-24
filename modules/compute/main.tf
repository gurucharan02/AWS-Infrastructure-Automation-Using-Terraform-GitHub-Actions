data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "web" {
  name               = "${var.name_prefix}-web-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

data "aws_iam_policy_document" "web_s3" {
  statement {
    sid       = "ListAppPrefixOnly"
    actions   = ["s3:ListBucket"]
    resources = [var.s3_bucket_arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["app/*"]
    }
  }

  statement {
    sid       = "ReadAppObjectsOnly"
    actions   = ["s3:GetObject"]
    resources = ["${var.s3_bucket_arn}/app/*"]
  }
}

resource "aws_iam_role_policy" "web_s3" {
  name   = "${var.name_prefix}-web-s3-access"
  role   = aws_iam_role.web.id
  policy = data.aws_iam_policy_document.web_s3.json
}

resource "aws_iam_instance_profile" "web" {
  name = "${var.name_prefix}-web-profile"
  role = aws_iam_role.web.name
}

resource "aws_instance" "web" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  iam_instance_profile        = aws_iam_instance_profile.web.name
  user_data_replace_on_change = true

  # Installs Nginx on Ubuntu and publishes a landing page on first boot
  user_data = <<-EOF
    #!/bin/bash
    apt-get update -y
    apt-get install -y nginx
    cat > /var/www/html/index.html <<HTML
    <!DOCTYPE html>
    <html>
    <head><title>${var.project_name}</title></head>
    <body>
      <h1>${var.project_name} web server is running</h1>
      <p>Environment: ${var.environment}</p>
    </body>
    </html>
    HTML
    systemctl enable --now nginx
  EOF

  tags = { Name = "${var.name_prefix}-web" }
}

# Fixed public IP that stays the same across instance restarts
resource "aws_eip" "web" {
  domain   = "vpc"
  instance = aws_instance.web.id

  tags = { Name = "${var.name_prefix}-web-eip" }
}