terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Latest Ubuntu 24.04 LTS AMI
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109947"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# ECR repository for CareerConnect Docker images
resource "aws_ecr_repository" "careerconnect" {
  name                 = var.project_name
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# Security group allowing HTTP (80), App (8000), and SSH (22)
resource "aws_security_group" "web_sg" {
  name        = "${var.project_name}-sg"
  description = "Allow HTTP, Django/Gunicorn port 8000, and SSH access"

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "CareerConnect App"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Grafana Dashboard"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Prometheus UI"
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    cidr_blocks = [var.monitoring_allowed_cidr]
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.ssh_allowed_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-sg"
  }
}

# IAM Role & Instance Profile so EC2 can pull images from ECR
resource "aws_iam_role" "ec2_ecr_role" {
  name = "${var.project_name}-ec2-ecr-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecr_readonly" {
  role       = aws_iam_role.ec2_ecr_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.ec2_ecr_role.name
}

# EC2 instance running CareerConnect container
resource "aws_instance" "careerconnect_server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  key_name               = var.key_pair_name
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name

  user_data = <<-EOF
              #!/bin/bash
              set -e
              apt-get update -y
              apt-get install -y docker.io awscli
              systemctl enable --now docker

              mkdir -p /opt/careerconnect/media
              mkdir -p /opt/careerconnect/monitoring/grafana/provisioning/datasources

              cat << 'PROMCFG' > /opt/careerconnect/monitoring/prometheus.yml
              global:
                scrape_interval: 15s
              scrape_configs:
                - job_name: "prometheus"
                  static_configs:
                    - targets: ["localhost:9090"]
                - job_name: "careerconnect-django"
                  metrics_path: "/metrics"
                  static_configs:
                    - targets: ["careerconnect:8000"]
              PROMCFG

              cat << 'GRAFDS' > /opt/careerconnect/monitoring/grafana/provisioning/datasources/prometheus.yml
              apiVersion: 1
              datasources:
                - name: Prometheus
                  uid: prometheus
                  type: prometheus
                  access: proxy
                  url: http://prometheus:9090
                  isDefault: true
              GRAFDS

              docker network create careerconnect-net || true

              aws ecr get-login-password --region ${var.aws_region} | \
                docker login --username AWS --password-stdin ${aws_ecr_repository.careerconnect.repository_url}

              docker pull ${var.app_image != "" ? var.app_image : "${aws_ecr_repository.careerconnect.repository_url}:latest"}

              docker rm -f careerconnect prometheus grafana || true

              docker run -d \
                --name careerconnect \
                --network careerconnect-net \
                --restart unless-stopped \
                -p 80:8000 \
                -p 8000:8000 \
                -e DEBUG=False \
                -e SECRET_KEY='${var.django_secret_key}' \
                -e ALLOWED_HOSTS="*" \
                -v /opt/careerconnect/media:/app/media \
                ${var.app_image != "" ? var.app_image : "${aws_ecr_repository.careerconnect.repository_url}:latest"}

              docker run -d \
                --name prometheus \
                --network careerconnect-net \
                --restart unless-stopped \
                -p 9090:9090 \
                -v /opt/careerconnect/monitoring/prometheus.yml:/etc/prometheus/prometheus.yml:ro \
                prom/prometheus:latest

              docker run -d \
                --name grafana \
                --network careerconnect-net \
                --restart unless-stopped \
                -p 3000:3000 \
                -e GF_SECURITY_ADMIN_USER=admin \
                -e GF_SECURITY_ADMIN_PASSWORD='${var.grafana_admin_password}' \
                -v /opt/careerconnect/monitoring/grafana/provisioning:/etc/grafana/provisioning:ro \
                grafana/grafana:latest
              EOF

  tags = {
    Name = "${var.project_name}-server"
  }
}
