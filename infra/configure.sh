#!/usr/bin/env bash
# Configures the servers with Ansible. Ansible cannot run on Windows, so this
# installs it on the ci server and runs the playbook from there.
# Usage (Git Bash, from anywhere): bash infra/configure.sh
set -euo pipefail

cd "$(dirname "$0")/.."
STATE="${TF_STATE:-$HOME/.devops-todo/terraform.tfstate}"
KEY="${SSH_KEY:-$HOME/.ssh/devops-todo}"
SSH=(ssh -i "$KEY" -o StrictHostKeyChecking=accept-new -o BatchMode=yes)

# Addresses come from Terraform's record of what it built.
address() {
  python -c 'import json,sys; print(json.load(open(sys.argv[1]))["outputs"][sys.argv[2]]["value"][sys.argv[3]])' \
    "$(cygpath -m "$STATE" 2>/dev/null || echo "$STATE")" "$1" "$2" | tr -d '\r'
}
CI="ubuntu@$(address public_ips ci)"

echo "== Installing Ansible on the ci server"
"${SSH[@]}" "$CI" 'cloud-init status --wait >/dev/null
  command -v ansible-playbook >/dev/null || { sudo apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ansible >/dev/null; }
  test -f ~/.ssh/ansible || ssh-keygen -q -t ed25519 -N "" -f ~/.ssh/ansible'

echo "== Letting the ci server log in to the others"
PUBLIC_KEY="$("${SSH[@]}" "$CI" 'cat ~/.ssh/ansible.pub')"
for name in app ci monitoring; do
  "${SSH[@]}" "ubuntu@$(address public_ips "$name")" \
    "grep -qF '$PUBLIC_KEY' ~/.ssh/authorized_keys || echo '$PUBLIC_KEY' >> ~/.ssh/authorized_keys"
done

echo "== Copying the committed code to the ci server"
git archive HEAD | "${SSH[@]}" "$CI" 'rm -rf ~/project && mkdir ~/project && tar -x -C ~/project'

{
  for name in app ci monitoring; do
    printf '[%s]\n%s ansible_host=%s\n' "$name" "$name-server" "$(address private_ips "$name")"
  done
  printf '[all:vars]\nansible_user=ubuntu\nansible_ssh_private_key_file=~/.ssh/ansible\nansible_ssh_common_args=-o StrictHostKeyChecking=accept-new\n'
} | "${SSH[@]}" "$CI" 'cat > ~/project/infra/ansible/inventory.ini'

echo "== Running the playbook"
"${SSH[@]}" "$CI" 'cd ~/project/infra/ansible && ansible-playbook site.yml'
