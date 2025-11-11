# Elasticsearch Troubleshooting Guide

## Common Issues from Manual Setup (Now Automated)

### ❌ Issue 1: Permission denied on gc.log

**Error Message:**
```
[error][logging] Error opening log file 'gc.log': Permission denied
[error][logging] Initialization of output 'file=gc.log' using options 'filecount=32,filesize=64m'
Invalid -Xlog option
Could not create the Java Virtual Machine
ERROR: Elasticsearch died while starting up, with exit code 1
```

**Root Cause:**
- gc.log was being created in current directory (no permissions)
- Path wasn't specified, defaulting to working directory

**Manual Fix:**
```bash
sudo mkdir -p /var/log/elasticsearch
sudo chown elasticsearch:elasticsearch /var/log/elasticsearch
sudo chmod 755 /var/log/elasticsearch

# Edit jvm.options
vim /etc/elasticsearch/jvm.options
# Add:
-Xlog:gc*,gc+age=trace,safepoint:file=/var/log/elasticsearch/gc.log:utctime,level,pid,tags:filecount=32,filesize=64m
```

**Automation Fix:**
- ✅ `directories.yml` creates `/var/log/elasticsearch` with correct permissions
- ✅ `jvm.options.j2` template includes full path: `file=/var/log/elasticsearch/gc.log`

---

### ❌ Issue 2: Unable to create logs directory

**Error Message:**
```
ERROR: Unable to create logs dir [/usr/share/elasticsearch/logs], with exit code 78
```

**Root Cause:**
- Directory doesn't exist
- Wrong ownership/permissions

**Manual Fix:**
```bash
mkdir -p /usr/share/elasticsearch/logs
chown -R elasticsearch:elasticsearch /usr/share/elasticsearch/logs
chmod 755 /usr/share/elasticsearch/logs
```

**Automation Fix:**
- ✅ `directories.yml` creates all required directories before service starts

---

### ❌ Issue 3: HTTP SSL keystore password error

**Error Message:**
```
[xpack.security.http.ssl.enabled] is not set, but the following settings have been configured:
[xpack.security.http.ssl.keystore.secure_password]
```

**Root Cause:**
- Keystore contains HTTP SSL password
- But HTTP SSL is disabled in elasticsearch.yml
- Elasticsearch requires consistency

**Manual Fix:**
```bash
/usr/share/elasticsearch/bin/elasticsearch-keystore remove xpack.security.http.ssl.keystore.secure_password
systemctl restart elasticsearch
```

**Automation Fix:**
- ✅ `keystore.yml` automatically removes unused HTTP SSL password when `elasticsearch_ssl_enabled: false`

---

### ❌ Issue 4: SSL certificate not found

**Error Message:**
```
org.elasticsearch.ElasticsearchSecurityException: failed to load SSL configuration
cannot read configured [PKCS12] keystore [.../certs/transport.p12]
```

**Root Cause:**
- Certificates generated in `/usr/share/elasticsearch/`
- Config references `/etc/elasticsearch/`
- Certificates not moved

**Manual Fix:**
```bash
mv /usr/share/elasticsearch/elastic-certificates.p12 /etc/elasticsearch/
mv /usr/share/elasticsearch/elastic-stack-ca.p12 /etc/elasticsearch/
chown root:elasticsearch /etc/elasticsearch/*.p12
chmod 660 /etc/elasticsearch/*.p12
```

**Automation Fix:**
- ✅ `ssl-setup.yml` moves certificates to correct location
- ✅ Sets proper ownership and permissions

---

### ❌ Issue 5: Incorrect keystore password

**Error Message:**
```
org.elasticsearch.ElasticsearchSecurityException: failed to load SSL configuration
cannot read configured [PKCS12] keystore - this is usually caused by an incorrect password
```

**Root Cause:**
- Certificate generated with empty password
- Keystore configured with non-empty password
- Mismatch

**Manual Fix:**
```bash
# Regenerate cert with no password
/usr/share/elasticsearch/bin/elasticsearch-certutil cert --ca elastic-stack-ca.p12 --ca-pass "" --pass ""

# Add empty password to keystore
echo "" | /usr/share/elasticsearch/bin/elasticsearch-keystore add -x xpack.security.transport.ssl.keystore.secure_password
```

**Automation Fix:**
- ✅ `ssl-setup.yml` generates certs with `{{ elasticsearch_ssl_keystore_password }}` (default: empty)
- ✅ `keystore.yml` adds same password to keystore
- ✅ Consistent configuration

---

### ❌ Issue 6: Failed to bind service

**Error Message:**
```
[ERROR] fatal exception while booting Elasticsearch
org.elasticsearch.ElasticsearchException: Failed to bind service
```

**Root Cause:**
- Data directory doesn't exist
- Wrong permissions on data directory

**Manual Fix:**
```bash
mkdir -p /usr/share/elasticsearch/data
chown -R elasticsearch:elasticsearch /usr/share/elasticsearch/data
chmod -R 750 /usr/share/elasticsearch/data
```

**Automation Fix:**
- ✅ `directories.yml` creates data directory with correct permissions (750)

---

### ❌ Issue 7: UnknownHostException for seed hosts

**Error Message:**
```
[WARN] failed to resolve host [i-02aa659692223a1d0]
java.net.UnknownHostException: i-02aa659692223a1d0
```

**Root Cause:**
- `discovery.seed_hosts` contains instance IDs instead of IP addresses
- Inventory using wrong variable (`ansible_host` vs `ansible_default_ipv4.address`)

**Manual Fix:**
```yaml
# In elasticsearch.yml
discovery.seed_hosts: ["12.0.1.176", "12.0.2.249"]  # Use IPs, not instance IDs
```

**Automation Fix:**
- ✅ `deploy-elasticsearch.yml` uses `ansible_default_ipv4.address` for seed hosts
- ✅ Automatically resolves to actual IP addresses

---

### ❌ Issue 8: Index-level settings in node config

**Error Message:**
```
node settings must not contain any index level settings

index.search.slowlog.threshold.query.warn: 10s
index.search.slowlog.threshold.query.info: 5s
...
```

**Root Cause:**
- Slowlog settings are index-level
- Cannot be in elasticsearch.yml (node-level config)
- Must be applied via API after cluster starts

**Manual Fix:**
```bash
# Remove from elasticsearch.yml
sed -i '/index.search.slowlog/d' /etc/elasticsearch/elasticsearch.yml
sed -i '/index.indexing.slowlog/d' /etc/elasticsearch/elasticsearch.yml

# Apply after cluster is up
curl -XPUT 'http://localhost:9200/_all/_settings' -d '{
  "index.search.slowlog.threshold.query.warn": "10s"
}'
```

**Automation Fix:**
- ✅ `elasticsearch.yml.j2` template has slowlog settings removed
- ✅ Comment added explaining they must be applied via API

---

## Service Won't Start - Diagnostic Steps

### Step 1: Check service status
```bash
systemctl status elasticsearch
```

**Look for:**
- "Active: failed" - startup error
- "Active: inactive (dead)" - not started
- Exit code in logs

### Step 2: Check journalctl
```bash
journalctl -u elasticsearch -n 100 --no-pager
```

**Common patterns:**
- "Permission denied" → Directory permissions issue
- "Could not create" → Missing directory
- "Cannot read keystore" → Certificate/password issue
- "node settings must not contain" → Config issue

### Step 3: Check Elasticsearch logs
```bash
tail -100 /var/log/elasticsearch/monitoring-cluster.log
# or
tail -100 /usr/share/elasticsearch/logs/monitoring-cluster.log
```

**Look for:**
- Last ERROR or WARN before shutdown
- Stack traces
- Config validation errors

### Step 4: Verify configuration
```bash
# Check syntax
grep -v "^#" /etc/elasticsearch/elasticsearch.yml | grep -v "^$"

# Check SSL settings
grep "xpack.security" /etc/elasticsearch/elasticsearch.yml

# Check discovery settings
grep "discovery\|initial_master" /etc/elasticsearch/elasticsearch.yml
```

### Step 5: Verify certificates
```bash
# Check they exist
ls -la /etc/elasticsearch/*.p12

# Check permissions
# Should be: -rw-rw---- 1 root elasticsearch
```

### Step 6: Verify keystore
```bash
# List entries
/usr/share/elasticsearch/bin/elasticsearch-keystore list

# Should show (if security enabled):
# xpack.security.transport.ssl.keystore.secure_password
# xpack.security.transport.ssl.truststore.secure_password

# Should NOT show (if HTTP SSL disabled):
# xpack.security.http.ssl.keystore.secure_password
```

### Step 7: Verify directories
```bash
ls -ld /var/log/elasticsearch
# Should be: drwxr-xr-x elasticsearch elasticsearch

ls -ld /usr/share/elasticsearch/logs
# Should be: drwxr-xr-x elasticsearch elasticsearch

ls -ld /usr/share/elasticsearch/data
# Should be: drwxr-x--- elasticsearch elasticsearch
```

---

## Cluster Formation Issues

### Symptom: Master not discovered

**Log Message:**
```
[WARN] master not discovered yet: have discovered [{node-0}...]
discovery will continue using [] from hosts providers
```

**Possible Causes:**

1. **Wrong seed hosts**
   ```bash
   # Check configuration
   grep "discovery.seed_hosts" /etc/elasticsearch/elasticsearch.yml
   
   # Should be IP addresses, not hostnames/instance IDs
   # Correct: ["12.0.1.176", "12.0.2.249"]
   # Wrong: ["i-02aa659692223a1d0", "i-0123456789"]
   ```

2. **Missing initial_master_nodes**
   ```bash
   grep "initial_master_nodes" /etc/elasticsearch/elasticsearch.yml
   
   # Should exist for cluster bootstrap
   # Example: ["node-0", "node-1", "node-2"]
   ```

3. **Single node not configured properly**
   ```bash
   # For single node, both should reference itself
   discovery.seed_hosts: ["12.0.1.176"]
   cluster.initial_master_nodes: ["node-0"]
   ```

4. **Firewall blocking port 9300**
   ```bash
   # Check if port 9300 is open (transport)
   # On AWS, check Security Group allows 9300 from cluster IPs
   ```

---

## Performance Issues

### High Memory Usage

**Check:**
```bash
# JVM heap size
grep "^-Xms\|^-Xmx" /etc/elasticsearch/jvm.options

# Should be:
# -Xms: same as -Xmx (to avoid resizing)
# -Xmx: 50% of RAM, max 31GB
```

**Fix via Ansible:**
```yaml
# In deploy-elasticsearch.yml
elasticsearch_heap_size: "{{ (ansible_memtotal_mb * 0.5) | int }}m"
```

### Slow Queries

**Enable slow logs via API (not in config):**
```bash
curl -XPUT 'http://localhost:9200/_all/_settings' -H 'Content-Type: application/json' -d '{
  "index.search.slowlog.threshold.query.warn": "10s",
  "index.search.slowlog.threshold.query.info": "5s",
  "index.search.slowlog.threshold.query.debug": "2s",
  "index.search.slowlog.threshold.query.trace": "500ms"
}'
```

---

## Security Issues

### Cannot authenticate

**If you've enabled security but haven't set passwords:**
```bash
# Set built-in user passwords
/usr/share/elasticsearch/bin/elasticsearch-setup-passwords interactive
```

### Certificate expired

**Check certificate validity:**
```bash
# Need to extract and check with keytool
# Elasticsearch certificates don't expire by default unless you specified it
```

---

## Ansible-Specific Debugging

### Playbook fails on SSL tasks

**Check if first node is accessible:**
```bash
ansible groups['app_monitoring'][0] -i inventory/aws_ec2.yml -m ping
```

**Run with increased verbosity:**
```bash
ansible-playbook deploy-elasticsearch.yml -vvv
```

### Certificates not distributed

**Check control machine has certs:**
```bash
ls -la /tmp/elasticsearch-certs/
```

**Manually fetch if needed:**
```bash
ansible groups['app_monitoring'][0] -i inventory/aws_ec2.yml \
  -m fetch \
  -a "src=/etc/elasticsearch/elastic-certificates.p12 dest=/tmp/test-fetch/" \
  -b
```

### Keystore tasks fail

**Check elasticsearch user can run commands:**
```bash
ansible app_monitoring -i inventory/aws_ec2.yml \
  -m shell \
  -a "sudo -u elasticsearch /usr/share/elasticsearch/bin/elasticsearch-keystore list" \
  -b
```

---

## Quick Health Check Script

Save as `check-es-health.sh`:
```bash
#!/bin/bash

echo "=== Service Status ==="
systemctl status elasticsearch | head -5

echo -e "\n=== Cluster Health ==="
curl -s http://localhost:9200/_cluster/health?pretty

echo -e "\n=== Node Info ==="
curl -s http://localhost:9200/_nodes/_local/name,roles

echo -e "\n=== Certificate Files ==="
ls -lah /etc/elasticsearch/*.p12 2>/dev/null || echo "No certificates found"

echo -e "\n=== Keystore Entries ==="
/usr/share/elasticsearch/bin/elasticsearch-keystore list

echo -e "\n=== Directory Permissions ==="
ls -ld /var/log/elasticsearch /usr/share/elasticsearch/{logs,data}

echo -e "\n=== Recent Errors ==="
journalctl -u elasticsearch -n 20 --no-pager | grep -i error || echo "No recent errors"
```

Run with Ansible:
```bash
ansible app_monitoring -i inventory/aws_ec2.yml \
  -m script \
  -a check-es-health.sh \
  -b
```

---

## When to Re-run Ansible vs Manual Fix

### Re-run Ansible if:
- ✅ Configuration change needed across all nodes
- ✅ Adding new nodes to cluster
- ✅ Changing security settings
- ✅ Updating certificates
- ✅ Changing JVM settings

### Manual fix if:
- ⚠️ Quick test of a config value
- ⚠️ Emergency restart needed
- ⚠️ Investigating a specific node issue
- ⚠️ Setting user passwords (one-time)
- ⚠️ Applying index-level settings

---

## Getting Help

### Check Elasticsearch logs
```bash
tail -f /var/log/elasticsearch/monitoring-cluster.log
```

### Enable debug logging temporarily
```bash
curl -XPUT 'http://localhost:9200/_cluster/settings' -H 'Content-Type: application/json' -d '{
  "transient": {
    "logger.org.elasticsearch.discovery": "DEBUG"
  }
}'
```

### Check Ansible playbook in check mode
```bash
ansible-playbook deploy-elasticsearch.yml --check --diff
```

### Useful Ansible ad-hoc commands
```bash
# Check all facts
ansible app_monitoring -i inventory/aws_ec2.yml -m setup

# Run single task file
ansible-playbook deploy-elasticsearch.yml --tags directories

# Start from specific task
ansible-playbook deploy-elasticsearch.yml --start-at-task="Generate Elasticsearch configuration"
```
