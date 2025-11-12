# Elasticsearch Ansible Module Troubleshooting Guide

## 🚨 Common Issues and Solutions

### 1. Inventory Discovery Issues

#### Problem: "provided hosts list is empty"
```
[WARNING]: provided hosts list is empty, only localhost is available
```

**Solution:**
```bash
# Check AWS credentials
aws sts get-caller-identity

# Verify inventory configuration
ansible-inventory -i inventory/aws_ec2.yml --list

# Check EC2 instances have correct tags
aws ec2 describe-instances --filters "Name=tag:application,Values=monitoring"
```

### 2. Python Interpreter Issues

#### Problem: "sh: /usr/bin/python3.8: No such file or directory"
```
fatal: [12.0.1.xx]: FAILED! => {"msg": "sh: /usr/bin/python3.8: No such file or directory"}
```

**Solution:**
This should be automatically handled by the playbook, but if it fails:
```bash
# Manual Python 3.8 installation
ansible app_monitoring -m raw -a 'sudo amazon-linux-extras install -y python3.8' -i inventory/aws_ec2.yml

# Verify installation
ansible app_monitoring -m raw -a 'python3.8 --version' -i inventory/aws_ec2.yml
```

**Note:** The main deployment playbook now automatically installs Python 3.8/3.9 at the beginning.

### 3. SSM Connectivity Issues

#### Problem: Connection timeouts or unreachable hosts
```
fatal: [12.0.1.xx]: UNREACHABLE! => {"msg": "EXEC command timeout"}
```

**Solutions:**
```bash
# Check SSM agent status
aws ssm describe-instance-information

# Test SSM connection manually
aws ssm start-session --target i-xxxxxxxxx

# Verify IAM roles and policies
aws iam list-attached-role-policies --role-name your-ec2-role
```

### 4. Elasticsearch Cluster Issues

#### Problem: "master_not_discovered_exception"
```json
{"error":{"type":"master_not_discovered_exception"},"status":503}
```

**Solutions:**
```bash
# Check node configurations
ansible app_monitoring -m shell -a 'sudo cat /etc/elasticsearch/elasticsearch.yml | grep -E "node.name|node.roles|initial_master"' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Clear cluster state and restart
ansible app_monitoring -m shell -a 'sudo systemctl stop elasticsearch && sudo rm -rf /var/lib/elasticsearch/* && sudo systemctl start elasticsearch' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Check service status
ansible app_monitoring -m shell -a 'sudo systemctl status elasticsearch' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8
```

### 5. Network Connectivity Issues

#### Problem: Nodes can't communicate
```
curl: (7) Failed to connect to 12.0.1.xx port 9200
```

**Solutions:**
```bash
# Check security groups
aws ec2 describe-security-groups --group-ids sg-xxxxxxxxx

# Test port connectivity between nodes
ansible 12.0.1.46 -m shell -a 'nc -zv 12.0.1.141 9300' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Check firewall rules
ansible app_monitoring -m shell -a 'sudo iptables -L' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8
```

### 6. Package Installation Issues

#### Problem: DNF backend detection errors
```
msg: ["Could not detect which major revision of dnf is in use"]
```

**Solution:**
Use shell commands instead of package modules:
```yaml
- name: Install Java using shell
  shell: |
    yum install -y java-11-amazon-corretto-headless
```

### 7. Configuration Template Issues

#### Problem: Jinja2 template errors
```
TemplateSyntaxError: unexpected end of template
```

**Solution:**
Check template syntax in `elasticsearch-simple.yml.j2`:
```bash
# Validate template
ansible app_monitoring -m template -a 'src=elasticsearch-simple.yml.j2 dest=/tmp/test-config.yml' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8
```

## 🔍 Diagnostic Commands

### Check Current Cluster State
```bash
# Node information
curl -s http://12.0.1.46:9200/_cat/nodes?v

# Cluster health
curl -s http://12.0.1.46:9200/_cluster/health

# Node stats
curl -s http://12.0.1.46:9200/_nodes/stats

# Index information
curl -s http://12.0.1.46:9200/_cat/indices?v
```

### Log Analysis
```bash
# Elasticsearch logs
ansible app_monitoring -m shell -a 'sudo tail -f /var/log/elasticsearch/monitoring-cluster.log' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# System logs
ansible app_monitoring -m shell -a 'sudo journalctl -u elasticsearch -n 50' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8
```

### Service Management
```bash
# Restart services
ansible app_monitoring -m shell -a 'sudo systemctl restart elasticsearch' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Check service status
ansible app_monitoring -m shell -a 'sudo systemctl status elasticsearch' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Check listening ports
ansible app_monitoring -m shell -a 'sudo netstat -tlnp | grep :920' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8
```

## 🛠️ Recovery Procedures

### Complete Cluster Reset
```bash
# Stop all services
ansible app_monitoring -m shell -a 'sudo systemctl stop elasticsearch' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Clear all data
ansible app_monitoring -m shell -a 'sudo rm -rf /var/lib/elasticsearch/*' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Restart services
ansible app_monitoring -m shell -a 'sudo systemctl start elasticsearch' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8

# Wait and check health
sleep 60
curl -s http://12.0.1.46:9200/_cluster/health
```

### Node-Specific Reset
```bash
# Reset specific node (replace IP)
ansible 12.0.1.141 -m shell -a 'sudo systemctl stop elasticsearch && sudo rm -rf /var/lib/elasticsearch/* && sudo systemctl start elasticsearch' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8
```

## 📞 Getting Help

### Enable Debug Mode
```bash
# Run with verbose output
ansible-playbook deploy-elasticsearch-fixed.yml -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8 -vvv
```

### Log Collection
```bash
# Collect all relevant logs
ansible app_monitoring -m shell -a 'sudo tar -czf /tmp/elasticsearch-logs.tar.gz /var/log/elasticsearch/' -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8
```

### 6. Kibana Issues (Hot Nodes Only)

#### Problem: Kibana not accessible on port 5601
```
curl: (7) Failed to connect to 12.0.1.4:5601: Connection refused
```

**Solution:**
```bash
# Check if Kibana is installed on hot nodes
ansible app_monitoring -m shell -a 'rpm -qa | grep kibana' -i inventory/aws_ec2.yml --limit "*hot*"

# Check Kibana service status
ansible app_monitoring -m shell -a 'sudo systemctl status kibana' -i inventory/aws_ec2.yml --limit "*hot*"

# Restart Kibana service
ansible app_monitoring -m shell -a 'sudo systemctl restart kibana' -i inventory/aws_ec2.yml --limit "*hot*"

# Check Kibana logs
ansible app_monitoring -m shell -a 'sudo tail -f /var/log/kibana/kibana.log' -i inventory/aws_ec2.yml --limit "*hot*"
```

#### Problem: Kibana installed on cold nodes (should not happen)
**Expected:** Kibana should only be installed on nodes with "hot" in their name.

**Verification:**
```bash
# Verify Kibana is only on hot nodes
ansible app_monitoring -m shell -a 'which kibana || echo "Not installed"' -i inventory/aws_ec2.yml
```

## ⚡ Quick Fixes

### Most Common Fix
```bash
# 90% of issues are resolved by this sequence:
ansible app_monitoring -m shell -a 'sudo systemctl stop elasticsearch && sudo rm -rf /var/lib/elasticsearch/* && sudo systemctl start elasticsearch' -i inventory/aws_ec2.yml

# For Kibana issues on hot nodes:
ansible app_monitoring -m shell -a 'sudo systemctl restart kibana' -i inventory/aws_ec2.yml --limit "*hot*"

# Wait 60 seconds then check:
curl -s http://localhost:9200/_cluster/health
curl -s http://localhost:5601/api/status  # Only on hot nodes
```