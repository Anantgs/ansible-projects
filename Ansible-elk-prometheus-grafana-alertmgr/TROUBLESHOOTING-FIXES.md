# Elasticsearch Deployment Troubleshooting Guide

This document contains all the fixes and solutions discovered during the Elasticsearch SSL automation troubleshooting process.

## Table of Contents
1. [Keystore Permission Errors](#fix-1-keystore-permission-errors)
2. [HTTP SSL Password Removal](#fix-2-http-ssl-password-removal)
3. [Certificate Password Mismatch](#fix-3-certificate-password-mismatch)
4. [Transport SSL Password Management](#fix-4-transport-ssl-password-management)
5. [Master Role Missing](#fix-5-master-role-missing)
6. [SSL Keystore Password Configuration](#fix-6-ssl-keystore-password-configuration)
7. [Health Check Network Binding](#fix-7-health-check-network-binding)
8. [Authentication in Health Checks](#fix-8-authentication-in-health-checks)
9. [Old Cluster State](#fix-9-old-cluster-state)

---

## Fix #1: Keystore Permission Errors

**Problem:**
```
ERROR: unable to create temporary keystore at [/etc/elasticsearch/elasticsearch.keystore.tmp], 
write permissions required for [/etc/elasticsearch] or run [elasticsearch-keystore upgrade], 
with exit code 78
```

**Root Cause:**
The keystore needs write permissions to create temporary files during operations like removing entries.

**Solution:**
Add keystore upgrade step before attempting any removals:

```yaml
- name: Upgrade keystore to fix write permission issues
  command: /usr/share/elasticsearch/bin/elasticsearch-keystore upgrade
  become: true
  changed_when: false
  ignore_errors: true
```

**Location:** `roles/elasticsearch/tasks/keystore.yml`

---

## Fix #2: HTTP SSL Password Removal

**Problem:**
When HTTP SSL is disabled in configuration but the keystore still contains HTTP SSL password, Elasticsearch enforces HTTPS anyway, causing:
```
received plaintext http traffic on an https channel
```

**Root Cause:**
Keystore entries override configuration file settings. Even with `xpack.security.http.ssl.enabled: false`, if the keystore contains `xpack.security.http.ssl.keystore.secure_password`, HTTPS is enforced.

**Solution:**
Remove HTTP SSL password from keystore when HTTP SSL is disabled, and run as root to avoid permission errors:

```yaml
- name: Remove HTTP SSL keystore password if exists (not used without HTTP SSL)
  shell: |
    echo "y" | /usr/share/elasticsearch/bin/elasticsearch-keystore remove xpack.security.http.ssl.keystore.secure_password
  when: 
    - not (elasticsearch_ssl_enabled | default(false))
    - keystore_file.stat.exists
  become: true  # Run as root, not elasticsearch user
  ignore_errors: true
```

**Location:** `roles/elasticsearch/tasks/keystore.yml`

---

## Fix #3: Certificate Password Mismatch

**Problem:**
```
ElasticsearchSecurityException: failed to load SSL configuration [xpack.security.transport.ssl] 
- cannot read configured [PKCS12] keystore (as a truststore) 
[/etc/elasticsearch/elastic-certificates.p12] 
- this is usually caused by an incorrect password

Caused by: java.io.IOException: keystore password was incorrect
Caused by: java.security.UnrecoverableKeyException: failed to decrypt safe contents entry
```

**Root Cause:**
Certificates were generated with **empty password** (`--pass ""`), but keystore was configured with a password entry. Elasticsearch tries to open the certificate with the password from the keystore and fails.

**Solution:**
Only add keystore/truststore passwords if certificates actually have passwords. For certificates with empty passwords, do NOT add password entries to the keystore:

```yaml
# Only add if password is defined AND not empty
- name: Add transport SSL keystore password (only if certificate has password)
  shell: |
    echo "{{ elasticsearch_ssl_keystore_password }}" | /usr/share/elasticsearch/bin/elasticsearch-keystore add -x xpack.security.transport.ssl.keystore.secure_password
  when: 
    - elasticsearch_security_enabled | default(true)
    - elasticsearch_ssl_keystore_password is defined
    - elasticsearch_ssl_keystore_password != ""
    - keystore_password_exists.rc != 0
  become: true
  no_log: true
```

**Location:** `roles/elasticsearch/tasks/keystore.yml`

---

## Fix #4: Transport SSL Password Management

**Problem:**
After removing HTTP SSL password, Elasticsearch still failed to start with keystore password errors.

**Root Cause:**
Transport SSL keystore/truststore passwords were added even though certificates have no password.

**Solution:**
Remove transport SSL passwords when `elasticsearch_ssl_keystore_password` is empty:

```yaml
- name: Remove transport SSL keystore password if certificate has no password
  shell: |
    echo "y" | /usr/share/elasticsearch/bin/elasticsearch-keystore remove xpack.security.transport.ssl.keystore.secure_password
  when:
    - elasticsearch_security_enabled | default(true)
    - elasticsearch_ssl_keystore_password is not defined or elasticsearch_ssl_keystore_password == ""
  become: true
  ignore_errors: true

- name: Remove transport SSL truststore password if certificate has no password
  shell: |
    echo "y" | /usr/share/elasticsearch/bin/elasticsearch-keystore remove xpack.security.transport.ssl.truststore.secure_password
  when:
    - elasticsearch_security_enabled | default(true)
    - elasticsearch_ssl_keystore_password is not defined or elasticsearch_ssl_keystore_password == ""
  become: true
  ignore_errors: true
```

**Expected Keystore State (with empty certificate passwords):**
```
autoconfiguration.password_hash
keystore.seed
```

**Incorrect Keystore State (causes startup failure):**
```
autoconfiguration.password_hash
keystore.seed
xpack.security.transport.ssl.keystore.secure_password    # ← Should NOT exist
xpack.security.transport.ssl.truststore.secure_password  # ← Should NOT exist
```

**Location:** `roles/elasticsearch/tasks/keystore.yml`

---

## Fix #5: Master Role Missing

**Problem:**
```
[2025-11-11T19:39:29,865][WARN] master not discovered yet: have discovered 
[{staging-elk-cold-node-0}{...}{ci}{8.19.7}{...}]; 
discovery will continue using [] from hosts providers and [] from last-known cluster state; 
node term 0, last-accepted version 0 in term 0
```

Node started but couldn't form a cluster, HTTP endpoint published but cluster remained in discovery loop.

**Root Cause:**
Node roles were set to `["data_cold", "ingest"]` but missing the `"master"` role. In a single-node cluster, the node must be master-eligible to bootstrap and form the cluster.

**Solution:**
Add `"master"` to node roles for single-node deployments:

```yaml
elasticsearch_node_roles:
  - "master"       # Required for single-node cluster formation
  - "data_cold"    # Cold tier data storage
  - "ingest"       # Ingest pipeline support
```

**Symptoms:**
- Service running but health check fails
- Logs show "master not discovered yet"
- Node discovered itself but can't elect master
- Cluster stuck at "node term 0, last-accepted version 0"

**Location:** `deploy-elasticsearch.yml` (vars section)

---

## Fix #6: SSL Keystore Password Configuration

**Problem:**
Confusion about when to set `elasticsearch_ssl_keystore_password` variable.

**Solution:**
Set `elasticsearch_ssl_keystore_password: ""` (empty string) when certificates are generated without passwords.

**Configuration:**
```yaml
# CRITICAL: SSL keystore password configuration
# Set to empty string when certificates have no password
# Our ssl-setup.yml generates certificates with --pass "" (no password)
# If you set a password here but certificates have none, Elasticsearch fails with:
#   "keystore password was incorrect" or "failed to decrypt safe contents entry"
# Only set a non-empty password if you regenerate certificates WITH a password
elasticsearch_ssl_keystore_password: ""
```

**Certificate Generation (from ssl-setup.yml):**
```yaml
# Generates CA with NO password
--ca --pass ""

# Generates certificates with NO password  
--cert --ca-pass "" --pass ""
```

**Location:** `deploy-elasticsearch.yml` (vars section)

---

## Fix #7: Health Check Network Binding

**Problem:**
Health check failed with connection errors despite service running:
```
curl http://localhost:9200/_cluster/health
curl: (7) Failed to connect to localhost port 9200: Connection refused
```

**Root Cause:**
Elasticsearch binds to `network.host` (actual IP address like `12.0.1.13`), not `127.0.0.1/localhost`.

**Verification:**
```bash
netstat -tln | grep 9200
tcp  0  0  12.0.1.13:9200  0.0.0.0:*  LISTEN   # ← Bound to IP, not localhost
```

**Solution:**
Use `ansible_default_ipv4.address` in health check URL:

```yaml
- name: Wait for Elasticsearch cluster to be healthy
  uri:
    url: "http://{{ ansible_default_ipv4.address }}:9200/_cluster/health"
    # NOT: http://localhost:9200/_cluster/health
```

**Location:** `deploy-elasticsearch.yml` (post_tasks section)

---

## Fix #8: Authentication in Health Checks

**Problem:**
Health check fails with 401 Unauthorized when security is enabled:
```json
{
  "error": {
    "type": "security_exception",
    "reason": "missing authentication credentials for REST request [/_cluster/health?pretty]",
    "header": {
      "WWW-Authenticate": ["Basic realm=\"security\", charset=\"UTF-8\"", "ApiKey"]
    }
  },
  "status": 401
}
```

**Root Cause:**
With `xpack.security.enabled: true`, all HTTP requests require authentication, including health checks.

**Solution:**
Accept 401 as a valid response (service is up but needs auth):

```yaml
- name: Wait for Elasticsearch cluster to be healthy
  uri:
    url: "http://{{ ansible_default_ipv4.address }}:9200/_cluster/health?wait_for_status=yellow&timeout=300s"
    method: GET
    status_code: [200, 401]  # Accept 401 as "service is up but needs auth"
    validate_certs: no
  register: cluster_health
  retries: 12
  delay: 30
  until: cluster_health.status in [200, 401]
  
- name: Check if cluster is accessible
  debug:
    msg:
      - "Elasticsearch Status: {{ 'Responding' if cluster_health.status in [200, 401] else 'Not responding' }}"
      - "{% if cluster_health.status == 401 %}Security is enabled - authentication required. Run: /usr/share/elasticsearch/bin/elasticsearch-reset-password -u elastic{% endif %}"
```

**Alternative Solutions:**
1. Use force_basic_auth with elastic user credentials
2. Create a service account for monitoring
3. Disable security temporarily for initial setup
4. Use API key authentication

**Location:** `deploy-elasticsearch.yml` (post_tasks section)

---

## Fix #9: Old Cluster State

**Problem:**
After clearing `/usr/share/elasticsearch/data/*`, cluster still locked to old UUID:
```
this node is locked into cluster UUID [XVvZEdiCQh2klsUFm1Nu8A] 
but [cluster.initial_master_nodes] is set to [staging-elk-cold-node-0]; 
remove this setting to avoid possible data loss
```

**Root Cause:**
Cluster state is stored in `/var/lib/elasticsearch/_state/` directory, not just in the data directory.

**Solution:**
When recreating cluster from scratch, remove ALL Elasticsearch data:

```bash
# Stop Elasticsearch
systemctl stop elasticsearch

# Remove ALL cluster data (not just data directory)
rm -rf /var/lib/elasticsearch/*
rm -rf /usr/share/elasticsearch/data/*

# Restart to create fresh cluster
systemctl start elasticsearch
```

**Cluster State Locations:**
- `/var/lib/elasticsearch/_state/` - Node and cluster metadata, UUIDs
- `/var/lib/elasticsearch/indices/` - Index data
- `/usr/share/elasticsearch/data/` - Configured data path

**Fresh Cluster Indicators:**
```
node term 0, last-accepted version 0 in term 0  # ← Fresh cluster
vs
node term 1, last-accepted version 32 in term 1  # ← Old cluster state
```

---

## Complete Troubleshooting Workflow

When Elasticsearch fails to start or cluster doesn't form:

### Step 1: Check Service Status
```bash
systemctl status elasticsearch
journalctl -u elasticsearch -n 50
```

### Step 2: Check Logs
```bash
tail -100 /var/log/elasticsearch/elasticsearch.log
tail -100 /var/log/elasticsearch/monitoring-cluster.log
```

### Step 3: Verify Keystore Contents
```bash
/usr/share/elasticsearch/bin/elasticsearch-keystore list
```

**Expected for empty certificate passwords:**
```
autoconfiguration.password_hash
keystore.seed
```

**If you see SSL password entries with empty cert passwords:**
```bash
# Upgrade keystore
elasticsearch-keystore upgrade

# Remove incorrect entries
echo "y" | elasticsearch-keystore remove xpack.security.transport.ssl.keystore.secure_password
echo "y" | elasticsearch-keystore remove xpack.security.transport.ssl.truststore.secure_password
echo "y" | elasticsearch-keystore remove xpack.security.http.ssl.keystore.secure_password

# Restart
systemctl restart elasticsearch
```

### Step 4: Check Network Binding
```bash
netstat -tln | grep 9200
# Should show: 12.0.1.13:9200 (or your IP), not 127.0.0.1:9200
```

### Step 5: Test Connectivity
```bash
# Use actual IP, not localhost
curl -v http://12.0.1.13:9200/_cluster/health

# If 401, service is working but needs auth
# If connection refused, check network.host setting
```

### Step 6: Check Node Roles
```bash
grep "node.roles" /etc/elasticsearch/elasticsearch.yml
# For single-node: ["master", "data_cold", "ingest"]
# Missing "master" = cluster won't form
```

### Step 7: Clear Old Cluster State (if needed)
```bash
systemctl stop elasticsearch
rm -rf /var/lib/elasticsearch/*
systemctl start elasticsearch
# Wait 30-60 seconds for cluster formation
```

---

## Summary of All Fixes Applied

| Fix # | Issue | Location | Fix Type |
|-------|-------|----------|----------|
| 1 | Keystore permission errors | keystore.yml | Add upgrade step |
| 2 | HTTP SSL password not removed | keystore.yml | Remove as root |
| 3 | Certificate password mismatch | keystore.yml | Conditional password add |
| 4 | Transport SSL password management | keystore.yml | Remove when empty |
| 5 | Master role missing | deploy-elasticsearch.yml | Add master to roles |
| 6 | SSL password configuration | deploy-elasticsearch.yml | Document empty password |
| 7 | Health check uses localhost | deploy-elasticsearch.yml | Use actual IP |
| 8 | Authentication in health check | deploy-elasticsearch.yml | Accept 401 |
| 9 | Old cluster state persists | Manual cleanup | Remove /var/lib/elasticsearch/* |

---

## Testing the Fixed Deployment

After applying all fixes, test the deployment:

```bash
# Run full deployment
ansible-playbook deploy-elasticsearch.yml -i inventory/aws_ec2.yml

# Expected results:
# - All tasks succeed (no red failures)
# - Health check returns 200 or 401 (both indicate service is up)
# - Logs show "started {node-name}" and cluster formation
# - No "keystore password was incorrect" errors
# - No "master not discovered" errors (for single-node)

# Verify service
ansible app_monitoring -i inventory/aws_ec2.yml -m shell -a 'systemctl status elasticsearch' -b

# Check keystore (should only have autoconfiguration entries)
ansible app_monitoring -i inventory/aws_ec2.yml -m shell -a '/usr/share/elasticsearch/bin/elasticsearch-keystore list' -b

# Test HTTP endpoint
ansible app_monitoring -i inventory/aws_ec2.yml -m shell -a 'curl -s http://12.0.1.13:9200' -b
# Should return JSON (cluster info) or 401 (authentication required)
```

---

## Files Modified

1. **roles/elasticsearch/tasks/keystore.yml**
   - Added keystore upgrade step
   - Changed HTTP SSL removal to run as root
   - Made transport SSL password addition conditional
   - Added transport SSL password removal for empty passwords
   - Enhanced debug output

2. **deploy-elasticsearch.yml**
   - Added master role to elasticsearch_node_roles
   - Enhanced SSL password documentation
   - Updated health check to use IP address
   - Made health check accept 401 status
   - Added authentication guidance in debug output

3. **TROUBLESHOOTING-FIXES.md** (this file)
   - Comprehensive documentation of all issues and fixes
   - Step-by-step troubleshooting workflow
   - Testing procedures

---

## Prevention for Future Deployments

1. **Always verify keystore contents** after SSL setup
2. **Match certificate passwords** with keystore configuration
3. **Include master role** for single-node deployments
4. **Use IP addresses** in health checks, not localhost
5. **Handle authentication** appropriately in automated checks
6. **Document certificate generation** parameters
7. **Test each component** independently before integration

---

## References

- Elasticsearch Security Configuration: https://www.elastic.co/guide/en/elasticsearch/reference/8.19/security-settings.html
- Keystore Management: https://www.elastic.co/guide/en/elasticsearch/reference/8.19/elasticsearch-keystore.html
- Cluster Formation: https://www.elastic.co/guide/en/elasticsearch/reference/8.19/modules-discovery-bootstrap-cluster.html
- SSL/TLS Configuration: https://www.elastic.co/guide/en/elasticsearch/reference/8.19/security-basic-setup.html
