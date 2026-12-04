output "ecr_repository_url" {
  description = "ECR repository URL for pushing CareerConnect Docker images"
  value       = aws_ecr_repository.careerconnect.repository_url
}

output "server_public_ip" {
  description = "Public IP address of the CareerConnect EC2 server"
  value       = aws_instance.careerconnect_server.public_ip
}

output "application_url" {
  description = "Live URL for CareerConnect"
  value       = "http://${aws_instance.careerconnect_server.public_ip}"
}

output "prometheus_url" {
  description = "Prometheus UI URL"
  value       = "http://${aws_instance.careerconnect_server.public_ip}:9090"
}

output "grafana_url" {
  description = "Grafana Dashboard URL"
  value       = "http://${aws_instance.careerconnect_server.public_ip}:3000"
}
