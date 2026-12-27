output "public_ips" {
  value = { for name, server in aws_instance.server : name => server.public_ip }
}

output "private_ips" {
  value = { for name, server in aws_instance.server : name => server.private_ip }
}

output "registry_urls" {
  value = { for name, repo in aws_ecr_repository.images : name => repo.repository_url }
}
