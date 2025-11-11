# 📚 Elasticsearch SSL Automation - Documentation Index

## 🎯 Start Here

**New to this automation?** → Read [QUICK-REFERENCE.md](QUICK-REFERENCE.md)

**Ready to deploy?** → Run the command below:
```bash
ansible-playbook -i inventory/aws_ec2.yml deploy-elasticsearch.yml
```

**Something broken?** → Check [TROUBLESHOOTING.md](TROUBLESHOOTING.md)

---

## 📖 Documentation Files

| Document | Purpose | When to Read |
|----------|---------|--------------|
| [QUICK-REFERENCE.md](QUICK-REFERENCE.md) | Quick commands and common scenarios | ⭐ Start here for TL;DR |
| [AUTOMATION-SUMMARY.md](AUTOMATION-SUMMARY.md) | What was automated and why | Understanding the automation |
| [SSL-SETUP-README.md](roles/elasticsearch/SSL-SETUP-README.md) | Complete SSL architecture & setup | Deep dive into certificates |
| [VISUAL-FLOW.md](VISUAL-FLOW.md) | Diagrams and flowcharts | Visual learners |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Common issues and solutions | When things go wrong |
| This file | Documentation index | Finding the right doc |

---

## 🚀 Quick Start Guide

### 1. Prerequisites
- ✅ Ansible 2.18+ installed
- ✅ AWS credentials configured
- ✅ EC2 instances tagged with `Application: monitoring`
- ✅ SSM access configured (or SSH)

### 2. Configuration
Edit `deploy-elasticsearch.yml`:
```yaml
# Enable security with SSL transport
elasticsearch_security_enabled: true

# SSL password (empty for no password)
elasticsearch_ssl_keystore_password: ""

# HTTP SSL (disable for dev/internal use)
elasticsearch_ssl_enabled: false
```

### 3. Deploy
```bash
cd ansible-projects/Ansible-elk-prometheus-grafana-alertmgr
ansible-playbook -i inventory/aws_ec2.yml deploy-elasticsearch.yml
```

### 4. Verify
```bash
# Check cluster health
ansible app_monitoring -i inventory/aws_ec2.yml \
  -m shell -a "curl -s http://localhost:9200/_cluster/health?pretty" -b
```

---

## 🗂️ File Structure

```
ansible-projects/Ansible-elk-prometheus-grafana-alertmgr/
├── deploy-elasticsearch.yml              # Main playbook
├── inventory/
│   ├── aws_ec2.yml                      # Dynamic inventory
│   └── group_vars/
│       └── all.yml                       # Global variables
├── roles/
│   └── elasticsearch/
│       ├── tasks/
│       │   ├── main.yml                 # Task orchestration
│       │   ├── directories.yml          # 📁 NEW: Directory setup
│       │   ├── ssl-setup.yml            # 🔐 NEW: Certificate generation
│       │   ├── keystore.yml             # 🔑 NEW: Keystore management
│       │   ├── prerequisites.yml        # System checks
│       │   └── ...
│       ├── templates/
│       │   ├── elasticsearch.yml.j2     # ✏️ UPDATED: SSL settings
│       │   ├── jvm.options.j2           # ✏️ UPDATED: gc.log path
│       │   └── log4j2.properties.j2     # Logging config
│       ├── handlers/
│       │   └── main.yml                 # Service handlers
│       └── SSL-SETUP-README.md          # 📖 Detailed SSL docs
├── QUICK-REFERENCE.md                   # 📖 Quick commands
├── AUTOMATION-SUMMARY.md                # 📖 What was automated
├── VISUAL-FLOW.md                       # 📖 Diagrams
├── TROUBLESHOOTING.md                   # 📖 Problem solving
└── DOCUMENTATION-INDEX.md               # 📖 This file
```

---

## 🎓 Learning Path

### Beginner: Just want to deploy
1. Read [QUICK-REFERENCE.md](QUICK-REFERENCE.md) (5 min)
2. Update `deploy-elasticsearch.yml` with your settings
3. Run the playbook
4. Use [TROUBLESHOOTING.md](TROUBLESHOOTING.md) if issues arise

### Intermediate: Want to understand
1. Read [AUTOMATION-SUMMARY.md](AUTOMATION-SUMMARY.md) (10 min)
2. Review [VISUAL-FLOW.md](VISUAL-FLOW.md) for architecture
3. Check the task files to see implementation
4. Read [SSL-SETUP-README.md](roles/elasticsearch/SSL-SETUP-README.md)

### Advanced: Want to customize
1. Understand all documentation above
2. Review manual process in SSL-SETUP-README.md
3. Modify task files in `roles/elasticsearch/tasks/`
4. Test with `--check` and `--diff` flags
5. Use tags to run specific sections

---

## 🔍 Common Scenarios

### Scenario 1: Fresh deployment
**Read:** QUICK-REFERENCE.md → Run playbook → Done

**Time:** ~5 minutes

### Scenario 2: Service won't start
**Read:** TROUBLESHOOTING.md → Service Won't Start section

**Common cause:** Permission issues (now automated)

### Scenario 3: Adding nodes to cluster
**Read:** VISUAL-FLOW.md → Multi-Node Scaling

**Action:** Update inventory → Run playbook

### Scenario 4: Understanding certificates
**Read:** SSL-SETUP-README.md → Certificate Generation Flow

**Visual:** VISUAL-FLOW.md → Certificate Generation & Distribution Flow

### Scenario 5: Changing security settings
**Read:** QUICK-REFERENCE.md → Configuration section

**Action:** Update `elasticsearch_security_enabled` → Re-run playbook

---

## ✅ What This Automation Solves

| Manual Problem | Automation Solution | Time Saved |
|----------------|---------------------|------------|
| 15-30 min per node setup | 3-5 min all nodes | ~80-85% |
| Manual SCP between nodes | Automatic distribution | ~10 min/node |
| Forgotten permissions | Enforced by tasks | Prevents errors |
| Inconsistent configs | Template-based | Zero variance |
| Wrong paths (gc.log) | Fixed in template | Prevents failures |
| Manual keystore mgmt | Automated with cleanup | ~5 min/node |
| Certificate errors | Proper generation/movement | Prevents failures |

**Total time saved per 5-node cluster:** ~2-3 hours → ~5 minutes

---

## 🎯 Key Features

### 1. Idempotent
- ✅ Safe to run multiple times
- ✅ Only changes what's needed
- ✅ Won't regenerate existing certs

### 2. Multi-node Aware
- ✅ Detects single vs multi-node automatically
- ✅ Generates certs on first node only
- ✅ Distributes to all others

### 3. Comprehensive
- ✅ Directories with correct permissions
- ✅ SSL certificate generation
- ✅ Keystore configuration
- ✅ Service management
- ✅ Health checks

### 4. Production Ready
- ✅ Supports Ansible Vault for passwords
- ✅ Configurable security levels
- ✅ Proper error handling
- ✅ Detailed logging

---

## 🔧 Customization Points

### Variable Override Locations

**1. Inventory level** (`inventory/group_vars/all.yml`):
```yaml
elasticsearch_heap_size: "4g"
```

**2. Playbook level** (`deploy-elasticsearch.yml`):
```yaml
vars:
  elasticsearch_security_enabled: true
```

**3. Command line**:
```bash
ansible-playbook deploy-elasticsearch.yml -e "elasticsearch_security_enabled=false"
```

### Adding Custom Tasks

**Before SSL setup:**
```yaml
# In roles/elasticsearch/tasks/main.yml
- name: Custom pre-SSL task
  ...
- include_tasks: ssl-setup.yml  # SSL setup runs after
```

**After SSL setup:**
```yaml
# In roles/elasticsearch/tasks/main.yml
- include_tasks: ssl-setup.yml
- name: Custom post-SSL task  # Runs after SSL setup
  ...
```

---

## 🆘 Getting Help

### Quick Answers
1. Check [QUICK-REFERENCE.md](QUICK-REFERENCE.md) for commands
2. Check [TROUBLESHOOTING.md](TROUBLESHOOTING.md) for error messages

### Deep Understanding
1. Read [SSL-SETUP-README.md](roles/elasticsearch/SSL-SETUP-README.md)
2. Review [VISUAL-FLOW.md](VISUAL-FLOW.md) diagrams

### Still Stuck?
1. Run playbook with `-vvv` for debug output
2. Check Elasticsearch logs: `journalctl -u elasticsearch -n 100`
3. Verify certificates: `ls -la /etc/elasticsearch/*.p12`
4. Check keystore: `elasticsearch-keystore list`

---

## 📊 Comparison: Before vs After

### Before (Manual Process)

```bash
# Node 1
ssh node1
sudo elasticsearch-certutil ca --out elastic-stack-ca.p12 --pass ""
sudo elasticsearch-certutil cert --ca elastic-stack-ca.p12 --pass ""
sudo mv elastic-*.p12 /etc/elasticsearch/
sudo chown root:elasticsearch /etc/elasticsearch/*.p12
sudo mkdir /var/log/elasticsearch
sudo chown elasticsearch:elasticsearch /var/log/elasticsearch
# ... 20 more commands

# Node 2
scp elastic-*.p12 node2:/tmp/
ssh node2
sudo mv /tmp/elastic-*.p12 /etc/elasticsearch/
sudo chown root:elasticsearch /etc/elasticsearch/*.p12
# ... 15 more commands

# Node 3, 4, 5...
# Repeat for each node
```

**Time:** 15-30 minutes per node

**Error prone:** Yes, manual steps easy to forget

### After (Ansible Automation)

```bash
ansible-playbook -i inventory/aws_ec2.yml deploy-elasticsearch.yml
```

**Time:** 3-5 minutes for all nodes

**Error prone:** No, consistent and repeatable

---

## 🎉 Success Checklist

After deployment, verify:

- [ ] All nodes show in cluster: `curl localhost:9200/_cat/nodes`
- [ ] Cluster status is green: `curl localhost:9200/_cluster/health`
- [ ] Certificates exist: `ls /etc/elasticsearch/*.p12`
- [ ] Keystore configured: `elasticsearch-keystore list`
- [ ] Directories have correct permissions
- [ ] Service is active: `systemctl status elasticsearch`
- [ ] No errors in logs: `journalctl -u elasticsearch`
- [ ] GC logs being written: `ls /var/log/elasticsearch/gc.log*`

---

## 📝 Version Information

**Created:** Based on manual setup process from October 2025

**Elasticsearch Version:** 8.19.6

**Ansible Version:** 2.18+

**Last Updated:** November 2025

---

## 🔗 Related Documentation

- [Elasticsearch Official Docs](https://www.elastic.co/guide/en/elasticsearch/reference/current/index.html)
- [Security Setup Guide](https://www.elastic.co/guide/en/elasticsearch/reference/current/security-basic-setup.html)
- [TLS/SSL Settings](https://www.elastic.co/guide/en/elasticsearch/reference/current/security-settings.html)
- [Ansible Best Practices](https://docs.ansible.com/ansible/latest/user_guide/playbooks_best_practices.html)

---

## 📄 License

This automation is part of the internal DevOps toolkit. Use and modify as needed for your infrastructure.

---

**Made with ❤️ to eliminate manual SSL setup pain**
