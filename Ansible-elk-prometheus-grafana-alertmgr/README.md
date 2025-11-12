# Elasticsearch Hot/Cold Cluster Ansible Module# Elasticsearch Cold Storage Deployment with Ansible



🚀 **Automated deployment of 2-node Elasticsearch hot/cold cluster using Terraform node names**This project provides a comprehensive Ansible automation solution for deploying Elasticsearch cold storage nodes on AWS EC2 instances. It uses dynamic inventory to automatically discover and configure instances based on tags.



## 📚 Documentation## 🏗️ Architecture Overview



| Document | Description |- **Dynamic Inventory**: Automatically discovers EC2 instances with `application=monitoring` tag and `cold` in the name

|----------|-------------|- **Cold Storage Optimization**: Configured specifically for long-term data retention with compression

| [01-HOW-TO-RUN.md](01-HOW-TO-RUN.md) | **Quick start guide and command reference** |- **Production Ready**: Security-enabled, monitoring-ready, and scalable configuration

| [02-TROUBLESHOOTING.md](02-TROUBLESHOOTING.md) | **Common issues and solutions** |  

| [03-HOW-IT-WORKS.md](03-HOW-IT-WORKS.md) | **Technical architecture and internals** |## 📋 Prerequisites



## ⚡ Quick Start### System Requirements

- Ansible 2.14+ installed on control machine

```bash- Python 3.8+ with boto3 library

# Deploy complete cluster- AWS CLI configured with appropriate permissions

ansible-playbook deploy-elasticsearch-fixed.yml -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8- SSH access to target EC2 instances

```

### AWS Permissions Required

## 🎯 What This Module DoesThe control machine needs the following AWS IAM permissions:

```json

- ✅ **Auto-discovers** EC2 instances via Terraform tags{

- ✅ **Assigns roles** based on node names (hot-node-0 = master)    "Version": "2012-10-17",

- ✅ **Installs** Java 11 + Elasticsearch 8.12.0    "Statement": [

- ✅ **Configures** hot/cold data tiers automatically        {

- ✅ **Forms cluster** with proper master election            "Effect": "Allow",

- ✅ **Validates** deployment success            "Action": [

                "ec2:DescribeInstances",

## 📋 Prerequisites                "ec2:DescribeInstanceStatus",

                "ec2:DescribeTags"

- AWS EC2 instances with names: `staging-elk-hot-node-0`, `staging-elk-cold-node-0`            ],

- Python 3.8 on target instances            "Resource": "*"

- SSM connectivity configured        }

- Security groups allowing ports 9200, 9300    ]

}

## 🎉 Expected Result```



```### EC2 Instance Requirements

Cluster: monitoring-cluster | Status: GREEN | Nodes: 2- **Minimum Resources**: 2 vCPUs, 4GB RAM, 50GB storage

- staging-elk-hot-node-0: Master + Hot data storage- **Recommended**: 4+ vCPUs, 8GB+ RAM, 100GB+ storage

- staging-elk-cold-node-0: Cold data storage- **OS**: Amazon Linux 2, CentOS 7/8, RHEL 7/8, or Ubuntu 18.04+

```- **Tags**: Must have `application=monitoring` and name containing `cold`



---## 🚀 Quick Start

**Start with [01-HOW-TO-RUN.md](01-HOW-TO-RUN.md) for detailed instructions** 📖
### 1. Clone and Setup
```bash
cd Ansible-elk-prometheus-grafana-alertmgr
```

### 2. Install Required Collections
```bash
ansible-galaxy collection install -r requirements.yml
```

### 3. Configure AWS Credentials
```bash
# Option 1: Using AWS CLI
aws configure

# Option 2: Using environment variables
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="us-east-1"
```

### 4. Update SSH Key Path
Edit `ansible.cfg` and update the SSH key path:
```ini
private_key_file = ~/.ssh/your-monitoring-key.pem
```

### 5. Test Dynamic Inventory
```bash
# List all discovered instances
ansible-inventory --list

# List only cold storage nodes
ansible-inventory --list | grep -A 10 "elasticsearch_cold_nodes"

# Test connectivity
ansible elasticsearch_cold_nodes -m ping
```

### 6. Deploy Elasticsearch
```bash
# Dry run first
ansible-playbook deploy-elasticsearch.yml --check

# Full deployment
ansible-playbook deploy-elasticsearch.yml
```

## 📁 Project Structure

```
Ansible-elk-prometheus-grafana-alertmgr/
├── ansible.cfg                          # Ansible configuration
├── requirements.yml                     # Required collections
├── deploy-elasticsearch.yml             # Main deployment playbook
│
├── inventory/
│   └── aws_ec2.yml                     # Dynamic inventory configuration
│
├── group_vars/
│   ├── all.yml                         # Global variables
│   └── elasticsearch_cold_nodes.yml    # Cold node specific variables
│
└── roles/
    └── elasticsearch/
        ├── defaults/main.yml           # Default variables
        ├── tasks/main.yml              # Installation tasks
        ├── handlers/main.yml           # Service handlers
        └── templates/
            ├── elasticsearch.yml.j2    # Main ES configuration
            ├── jvm.options.j2          # JVM settings
            └── log4j2.properties.j2    # Logging configuration
```

## 🔧 Configuration

### Dynamic Inventory Groups
The inventory automatically creates these groups:
- `elasticsearch_cold_nodes`: Instances with `application=monitoring` tag and `cold` in name
- `monitoring_nodes`: All instances with `application=monitoring` tag
- `app_monitoring`: Grouped by application tag
- `type_*`: Grouped by instance type

### Key Variables
Edit `group_vars/elasticsearch_cold_nodes.yml`:

```yaml
# Cluster configuration
elasticsearch_cluster_name: "monitoring-cluster"
elasticsearch_version: "8.11.0"

# Memory settings (automatically calculated as 50% of RAM)
elasticsearch_heap_size: "{{ (ansible_memtotal_mb * 0.5) | int }}m"

# Cold storage optimization
elasticsearch_node_roles:
  - "data_cold"
  - "ingest"
```

### Security Configuration
```yaml
# Enable security features
elasticsearch_security_enabled: true

# SSL/TLS (update paths as needed)
elasticsearch_ssl_enabled: false
```

## 🏃‍♂️ Usage Examples

### Deploy to Specific Instance Types
```bash
# Deploy only to t3.large instances
ansible-playbook deploy-elasticsearch.yml --limit "type_t3_large"

# Deploy to specific availability zone
ansible-playbook deploy-elasticsearch.yml --limit "az_us_east_1a"
```

### Check Cluster Health
```bash
# Check all cold nodes
ansible elasticsearch_cold_nodes -m uri -a "url=http://{{ ansible_default_ipv4.address }}:9200/_cluster/health"

# Check specific node
ansible specific-hostname -m uri -a "url=http://{{ ansible_default_ipv4.address }}:9200/_nodes/_local"
```

### Rolling Updates
```bash
# Update configuration with rolling restart
ansible-playbook deploy-elasticsearch.yml --tags "config" --serial 1
```

## 🔍 Monitoring and Maintenance

### Health Checks
```bash
# Cluster health
curl "http://cold-node-ip:9200/_cluster/health?pretty"

# Node information
curl "http://cold-node-ip:9200/_nodes/_local?pretty"

# Index information
curl "http://cold-node-ip:9200/_cat/indices?v"
```

### Log Locations
- Main logs: `/var/log/elasticsearch/monitoring-cluster.log`
- Slow logs: `/var/log/elasticsearch/monitoring-cluster_index_search_slowlog.log`
- GC logs: `/var/log/elasticsearch/gc.log`

### Performance Tuning
For production environments, consider adjusting:
- `elasticsearch_heap_size`: Based on available memory
- JVM garbage collection settings in `templates/jvm.options.j2`
- Index refresh intervals for better performance
- Shard allocation settings

## 🚨 Troubleshooting

### Comprehensive Troubleshooting Guide

📖 **See [TROUBLESHOOTING-FIXES.md](./TROUBLESHOOTING-FIXES.md)** for detailed solutions to all deployment issues discovered during testing, including:
- Keystore permission errors and password mismatches
- Cluster formation failures (master role, old cluster state)
- Health check connectivity issues (network binding, authentication)
- SSL certificate configuration problems

### Quick Troubleshooting Steps

1. **Service Won't Start - Check Keystore**
   ```bash
   # Verify keystore contents
   ansible app_monitoring -i inventory/aws_ec2.yml -m shell \
     -a '/usr/share/elasticsearch/bin/elasticsearch-keystore list' -b
   
   # Expected output (for empty certificate passwords):
   # autoconfiguration.password_hash
   # keystore.seed
   
   # If you see xpack.security.*.ssl.*.secure_password entries with empty cert passwords,
   # remove them and restart
   ```

2. **Cluster Won't Form - Check Node Roles**
   ```bash
   # Verify master role is present for single-node deployments
   ansible app_monitoring -i inventory/aws_ec2.yml -m shell \
     -a 'grep "node.roles" /etc/elasticsearch/elasticsearch.yml' -b
   
   # Should show: ["master", "data_cold", "ingest"]
   ```

3. **Health Check Fails - Use Correct URL**
   ```bash
   # Don't use localhost - use actual IP
   ansible app_monitoring -i inventory/aws_ec2.yml -m shell \
     -a 'curl -s http://{{ ansible_default_ipv4.address }}:9200/_cluster/health' -b
   
   # 401 = Service is up, authentication required (success!)
   # 200 = Service is up, health data returned
   # Connection refused = Check network.host binding
   ```

### Common Issues

1. **Permission Denied on SSH**
   ```bash
   chmod 400 ~/.ssh/your-key.pem
   ```

2. **AWS Inventory Not Working**
   ```bash
   # Test AWS credentials
   aws ec2 describe-instances --region us-east-1
   
   # Check boto3 installation
   python3 -c "import boto3; print(boto3.__version__)"
   ```

3. **Elasticsearch Won't Start**
   ```bash
   # Check logs
   ansible cold-node -m shell -a "journalctl -u elasticsearch -f"
   
   # Check memory
   ansible cold-node -m shell -a "free -h"
   ```

4. **Firewall Issues**
   ```bash
   # Check firewall status
   ansible cold-node -m shell -a "firewall-cmd --list-all"
   ```

### Debug Mode
```bash
# Run with verbose output
ansible-playbook deploy-elasticsearch.yml -vvv

# Check specific tasks
ansible-playbook deploy-elasticsearch.yml --start-at-task "Install Elasticsearch"
```

## 🔒 Security Best Practices

1. **SSH Keys**: Use dedicated SSH keys for automation
2. **IAM Roles**: Use EC2 instance roles instead of access keys when possible
3. **Network Security**: Restrict security groups to necessary ports
4. **Elasticsearch Security**: Enable authentication and SSL/TLS for production
5. **Regular Updates**: Keep Elasticsearch and system packages updated

## 📈 Scaling Considerations

- **Horizontal Scaling**: Add more cold nodes by tagging additional EC2 instances
- **Storage**: Use EBS volumes with appropriate IOPS for better performance
- **Network**: Ensure sufficient bandwidth between nodes
- **Memory**: Monitor heap usage and adjust as needed

## 🤝 Contributing

1. Test changes in a development environment
2. Follow Ansible best practices
3. Update documentation for any configuration changes
4. Validate with `ansible-lint` and `yamllint`

## 📄 License

This project is licensed under the MIT License.

## 📞 Support

For issues and questions:
1. Check the troubleshooting section
2. Review Elasticsearch documentation
3. Check Ansible AWS collection documentation