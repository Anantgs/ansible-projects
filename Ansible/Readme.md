# Test your AWS credentials
aws sts get-caller-identity

# Test direct AWS query (to verify instances exist)
aws ec2 describe-instances \
  --region us-east-1 \
  --filters "Name=instance-state-name,Values=running" "Name=tag:applications,Values=elasticsearch" \
  --query 'Reservations[*].Instances[*].[InstanceId,Tags[?Key==`Name`].Value|[0],PublicIpAddress,PrivateIpAddress]' \
  --output table

# To get ip_address and hostname
ansible-inventory --list | jq -r '._meta.hostvars | to_entries[] | "\(.value.instance_name): \(.value.private_ip)"'


# 🧾 Ansible AWS Dynamic Inventory – Troubleshooting & Resolution Notes

## 🧩 Context

We were trying to run an Ansible playbook using the **AWS EC2 dynamic inventory plugin** via:

```bash
ansible-playbook -i inventory/aws_ec2.yml 03-setup-inventory.yml -vvv
```

The goal was to dynamically pull EC2 instances from AWS and use them in Ansible.

---

## 🚨 The Problems Encountered

### 1. **Inventory Parsing Failures**

Initial output showed multiple errors:

```
Failed to parse inventory/aws_ec2.yml with auto plugin
Failed to import the required Python library (botocore and boto3)
```

and

```
Exec format error: '/mnt/d/.../inventory/aws_ec2.yml'
```

**Symptoms:**

* Ansible could not load the `aws_ec2` plugin.
* Inventory defaulted to localhost.
* Several plugins (`script`, `yaml`, `ini`) failed to parse the file.

---

### 2. **Wrong Python Environment**

Output showed:

```
ansible python module location = /usr/lib/python3/dist-packages/ansible
python version = /usr/bin/python3
```

This indicated that even though a **virtual environment** existed, Ansible was being executed from the **system Python**, not the venv.

Thus, `boto3` and `botocore` (installed in the venv) weren’t being found by system Ansible.

---

### 3. **Incorrect Ansible Binary Used**

Running:

```bash
which ansible-playbook
```

showed:

```
/usr/bin/ansible-playbook
```

even while inside the venv.

This confirmed that Ansible was **still using the system binary**, not the venv’s `/root/ansible-venv/bin/ansible-playbook`.

---

### 4. **Failed Python Package Installation**

When trying to install AWS plugin:

```bash
pip install amazon.aws
```

resulted in:

```
ERROR: No matching distribution found for amazon.aws
```

That happened because `amazon.aws` is **not a PyPI package** — it’s an **Ansible Galaxy collection**.

---

### 5. **Global Configuration File Used**

Even after fixing the environment, `ansible --version` showed:

```
config file = /etc/ansible/ansible.cfg
```

and:

```
Ansible is being run in a world writable directory, ignoring it as an ansible.cfg source
```

This meant the project’s `ansible.cfg` file was being **ignored** because WSL mounts the Windows directory as **world-writable** (permissions `0777`).
Ansible security rules prevent loading configs from such directories.

---

## 🧠 Root Causes Summary

| Category              | Root Cause                                    | Impact                      |
| --------------------- | --------------------------------------------- | --------------------------- |
| 🐍 Python Environment | System Ansible used instead of venv           | Missing `boto3`, `botocore` |
| 📦 Wrong Package      | Tried installing `amazon.aws` from PyPI       | Installation failed         |
| ⚙️ Permissions        | `/mnt/d/.../Ansible` was world-writable       | `ansible.cfg` ignored       |
| 🧾 Config Path        | Default `/etc/ansible/ansible.cfg` used       | Wrong paths and behavior    |
| ☁️ AWS Plugin         | Plugin couldn’t find libraries or credentials | Empty inventory             |

---

## ✅ The Solutions (Step-by-Step)

### **Step 1 — Remove System Ansible**

```bash
sudo apt remove ansible -y
sudo apt remove ansible-core -y
sudo apt autoremove -y
```

Then confirm:

```bash
which ansible
which ansible-playbook
```

➡️ Both should return nothing (system binaries removed).

---

### **Step 2 — Reinstall Ansible in the Virtual Environment**

```bash
# Activate venv
source /root/ansible-venv/bin/activate

# Upgrade pip
pip install --upgrade pip

# Install Ansible and AWS dependencies
pip install ansible boto3 botocore
```

Then verify:

```bash
which ansible
which ansible-playbook
ansible --version
```

✅ Output should show:

```
executable location = /root/ansible-venv/bin/ansible-playbook
python version = /root/ansible-venv/bin/python3
```

---

### **Step 3 — Install AWS Dynamic Inventory Collection**

Use `ansible-galaxy` (not pip):

```bash
ansible-galaxy collection install amazon.aws
```

Confirm installation:

```bash
ls ~/.ansible/collections/ansible_collections/amazon/aws/plugins/inventory/aws_ec2.py
```

---

### **Step 4 — Verify Inventory Plugin Works**

Run:

```bash
ansible-inventory -i inventory/aws_ec2.yml --graph -vvv
```

✅ Output:

```
Parsed ...inventory source with auto plugin
@all:
  |--@ungrouped:
  |--@aws_ec2:
```

This shows the plugin loaded successfully — even if no EC2 instances were found yet.

---

### **Step 5 — Fix `ansible.cfg` Loading Issue**

**Problem:**

```
Ansible is being run in a world writable directory, ignoring it as an ansible.cfg source
config file = /etc/ansible/ansible.cfg
```

**Solutions:**

Option 1 (Recommended):

```bash
export ANSIBLE_CONFIG=/mnt/d/ALL-DEVOPS/NOTES/devops-notes-extended/Ansible/ansible.cfg
```

Then verify:

```bash
ansible --version
```

✅ Should now show your project’s config file path.

---

### **Step 6 — Confirm AWS Credentials**

Make sure your environment has valid credentials:

```bash
aws sts get-caller-identity
```

If not configured:

```bash
export AWS_ACCESS_KEY_ID="your-key"
export AWS_SECRET_ACCESS_KEY="your-secret"
export AWS_DEFAULT_REGION="us-east-1"
```

---

### **Step 7 — Test Full Inventory Output**

Run:

```bash
ansible-inventory -i inventory/aws_ec2.yml --list
```

✅ You should now see your EC2 instances listed in JSON format under `@aws_ec2`.

---

## 📘 Key Learnings

| Area                        | Lesson Learned                                                                                  |
| --------------------------- | ----------------------------------------------------------------------------------------------- |
| 🧱 **Virtual Environments** | Always ensure Ansible runs from the venv to load correct Python packages (`boto3`, `botocore`). |
| 📦 **Ansible Collections**  | AWS plugin (`amazon.aws`) must be installed via **ansible-galaxy**, not pip.                    |
| ⚙️ **Configuration File**   | Ansible ignores configs in **world-writable** directories (e.g., Windows WSL mounts).           |
| ☁️ **AWS Integration**      | Dynamic inventory depends on valid credentials and `boto3`/`botocore`.                          |
| 🔍 **Troubleshooting Tip**  | Use `-vvv` and `ansible-inventory --graph` to isolate parsing and environment problems.         |

---

## ✅ Final State

| Component        | Status                                                       |
| ---------------- | ------------------------------------------------------------ |
| Python Env       | `/root/ansible-venv`                                         |
| Ansible Version  | 2.19.3 (from pip)                                            |
| Python Version   | `/root/ansible-venv/bin/python3`                             |
| AWS Plugin       | Installed via `ansible-galaxy collection install amazon.aws` |
| Config File      | `/mnt/d/.../Ansible/ansible.cfg`                             |
| Inventory Plugin | Working (`aws_ec2`)                                          |
| Result           | EC2 dynamic inventory loads correctly 🎉                     |

```
## This is how we get the hosts from inventory 

```
(ansible-venv) root@DESKTOP-CL9FNGA:Ansible# ansible-inventory -i inventory/aws_ec2.yml --graph
[WARNING]: Deprecation warnings can be disabled by setting `deprecation_warnings=False` in ansible.cfg.
[DEPRECATION WARNING]: Passing `disable_lookups` to `template` is deprecated. This feature will be removed from ansible-core version 2.23.
@all:
  |--@ungrouped:
  |--@aws_ec2:
  |  |--staging-elk-cold-node-0
  |--@es_cold:
  |  |--staging-elk-cold-node-0
(ansible-venv) root@DESKTOP-CL9FNGA:Ansible# 

```

## es_cold is inventory 

