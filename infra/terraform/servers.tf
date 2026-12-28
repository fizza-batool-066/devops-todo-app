resource "aws_ecr_repository" "images" {
  for_each     = toset(["todo-backend", "todo-frontend"])
  name         = each.key
  force_delete = true
  image_scanning_configuration {
    scan_on_push = true
  }
}

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

locals {
  registry_access = {
    ci  = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
    app = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  }
}

# Servers get registry access through a role, so no AWS keys are stored on them.
# The ci server pushes images; the app server only pulls.
resource "aws_iam_role" "server" {
  for_each           = local.registry_access
  name               = "${var.project}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ecr" {
  for_each   = local.registry_access
  role       = aws_iam_role.server[each.key].name
  policy_arn = each.value
}

resource "aws_iam_instance_profile" "server" {
  for_each = aws_iam_role.server
  name     = each.value.name
  role     = each.value.name
}

resource "aws_key_pair" "deployer" {
  key_name   = var.project
  public_key = file(var.public_key_path)
}

# The third server now holds the database. This keeps the existing machine instead of replacing it.
moved {
  from = aws_instance.server["monitoring"]
  to   = aws_instance.server["db"]
}

# Fixed public addresses that survive a stop and start.
resource "aws_eip" "server" {
  for_each   = var.servers
  instance   = aws_instance.server[each.key].id
  domain     = "vpc"
  tags       = { Name = "${var.project}-${each.key}" }
  depends_on = [aws_internet_gateway.main]
}

resource "aws_instance" "server" {
  for_each               = var.servers
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = each.value.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.servers.id]
  key_name               = aws_key_pair.deployer.key_name
  iam_instance_profile   = try(aws_iam_instance_profile.server[each.key].name, null)

  root_block_device {
    volume_size = each.value.disk_gb
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # lets containers use the server's role
  }

  tags = { Name = "${var.project}-${each.key}" }

  lifecycle {
    ignore_changes = [ami] # a newer Ubuntu image must not replace a configured server
  }
}
