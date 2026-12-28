variable "region" {
  type    = string
  default = "us-east-1"
}

variable "project" {
  type    = string
  default = "todo-devops"
}

variable "my_ip" {
  type        = string
  description = "Your public IP address. Only this address can reach the servers."
  validation {
    condition     = can(cidrnetmask("${var.my_ip}/32"))
    error_message = "my_ip must be a plain IPv4 address, such as 203.0.113.10."
  }
}

variable "public_key_path" {
  type        = string
  description = "Path to the SSH public key used to log in to the servers."
}

variable "servers" {
  type = map(object({ instance_type = string, disk_gb = number }))
  default = {
    app = { instance_type = "c7i-flex.large", disk_gb = 30 }
    ci  = { instance_type = "m7i-flex.large", disk_gb = 30 }
    db  = { instance_type = "t3.small", disk_gb = 20 } # database and monitoring
  }
}

# Shown by: gh api repos/OWNER/REPO/actions/oidc/customization/sub
variable "github_subject" {
  type    = string
  default = "repo:fizza-batool-066@192900440/devops-todo-app@1514274353"
}

variable "deploy_branches" {
  type        = list(string)
  description = "Only workflow runs on these branches may deploy."
  default     = ["main", "feature/devsecops-jenkins"]
}
