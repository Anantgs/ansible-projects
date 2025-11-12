# How to Run the Elasticsearch Hot/Cold Cluster Ansible Module

## 🚀 Quick Start Guide

### Prerequisites
- AWS EC2 instances created with Terraform
- Node names: `staging-elk-hot-node-0` (master) and `staging-elk-cold-node-0` (data)
- SSM Session Manager connectivity configured
- Security groups allowing Elasticsearch ports (9200, 9300)

**Note:** Python 3.8/3.9 will be automatically installed by the playbook for SSM connectivity

### Step 1: Verify Infrastructure
```bash
# Check if instances are discoverable
ansible-inventory -i inventory/aws_ec2.yml --graph

# Should show:
# @app_monitoring:
# |--12.0.1.xx (hot node)
# |--12.0.1.xx (cold node)
```

### Step 2: Test Connectivity
```bash
# Test basic connectivity (Python will be auto-installed if missing)
ansible app_monitoring -m ping -i inventory/aws_ec2.yml

# Expected: SUCCESS responses from both nodes
```

### Step 3: Run Complete Deployment
```bash
# Single command deployment (Python 3.8 will be auto-installed)
ansible-playbook deploy-elasticsearch-fixed.yml -i inventory/aws_ec2.yml
```

### Step 4: Verify Cluster Health
```bash
# Check cluster status (run from any node)
ansible app_monitoring -m shell -a 'curl -s http://localhost:9200/_cluster/health' -i inventory/aws_ec2.yml

# Check node roles
ansible app_monitoring -m shell -a 'curl -s http://localhost:9200/_cat/nodes?v' -i inventory/aws_ec2.yml

# Check Kibana status (hot nodes only)
ansible app_monitoring -m shell -a 'curl -s http://localhost:5601/api/status' -i inventory/aws_ec2.yml --limit "*hot*"
```

### Step 5: Access Kibana (Hot Nodes Only)
```bash
# Get hot node IP for Kibana access
ansible-inventory -i inventory/aws_ec2.yml --host hot-node-0

# Kibana will be available at: http://<hot-node-ip>:5601
# Example: http://12.0.1.4:5601
```

## 📋 Command Reference

### Basic Operations
```bash
# WSL Environment (Windows)
cd /mnt/d/ALL-DEVOPS/NOTES/devops-notes-extended/ansible-projects/Ansible-elk-prometheus-grafana-alertmgr

# Linux/Mac Environment
cd /path/to/ansible-projects/Ansible-elk-prometheus-grafana-alertmgr
```

### Alternative Deployment Methods

#### Method 1: Direct Command
```bash
ansible-playbook deploy-elasticsearch-fixed.yml -i inventory/aws_ec2.yml
```

#### Method 2: Using the Script
```bash
./deploy-cluster.sh
```

### Environment Variables
```bash
export ANSIBLE_HOST_KEY_CHECKING=False
export ANSIBLE_PYTHON_INTERPRETER=/usr/bin/python3.8
```

## 🎯 Expected Results

### Successful Deployment Output:
```
PLAY RECAP ***********************************************************************************************************************************
12.0.1.46                  : ok=24   changed=X    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
12.0.1.141                 : ok=24   changed=X    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
```

### Cluster Health Check:
```json
{
  "cluster_name": "monitoring-cluster",
  "status": "green",
  "number_of_nodes": 2,
  "number_of_data_nodes": 2
}
```

### Node Information:
```
ip         heap.percent ram.percent cpu node.role master name
12.0.1.46            XX          XX   X hims      *      staging-elk-hot-node-0
12.0.1.141           XX          XX   X ci        -      staging-elk-cold-node-0
```

## 🔧 Configuration Details

### Node Roles Automatically Assigned:
- **Hot Node (staging-elk-hot-node-0)**: Master, data_hot, data_content, ingest
- **Cold Node (staging-elk-cold-node-0)**: data_cold, ingest

### Ports Configured:
- **HTTP**: 9200
- **Transport**: 9300

### Security Settings:
- SSL: Disabled (for testing)
- Authentication: Disabled (for testing)

## 📝 Notes
- Deployment is idempotent - safe to run multiple times
- Uses Terraform node names for role assignment
- Automatically handles cluster discovery and master election
- Requires all security group ports to be open between nodes