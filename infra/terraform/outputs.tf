output "public_ips" {
  value = { for name, address in aws_eip.server : name => address.public_ip }
}

output "private_ips" {
  value = { for name, server in aws_instance.server : name => server.private_ip }
}

output "registry_urls" {
  value = { for name, repo in aws_ecr_repository.images : name => repo.repository_url }
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "subnet_id" {
  value = aws_subnet.public.id
}

output "security_group_id" {
  value = aws_security_group.servers.id
}

output "instance_ids" {
  value = { for name, server in aws_instance.server : name => server.id }
}

output "deploy_role_arn" {
  value = aws_iam_role.github_deploy.arn
}
