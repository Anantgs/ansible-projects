# Elasticsearch SSL/TLS Setup with Ansible

This Ansible role automates the complete SSL/TLS certificate setup for Elasticsearch clusters, replicating the manual process documented below.

## Overview

The automation handles:
1. ✅ Directory structure creation with proper permissions
2. ✅ CA and node certificate generation
3. ✅ Certificate distribution to all nodes
4. ✅ Keystore configuration
5. ✅ SSL configuration in elasticsearch.yml
6. ✅ Proper file permissions and ownership
7. ✅ Service restart with new configuration

## Architecture

### Certificate Generation Flow
```
First Node (groups['app_monitoring'][0]):
  1. Generate CA certificate (elastic-stack-ca.p12)
  2. Generate node certificates (elastic-certificates.p12)
  3. Fetch to control machine (/tmp/elasticsearch-certs/)
  
Other Nodes:
  1. Receive certificates from control machine
  2. Place in /etc/elasticsearch/
  3. Configure keystore with passwords
```

### Directory Structure
```
/var/log/elasticsearch/          # Log files, gc.log
  ├── gc.log                      # GC logs (owner: elasticsearch)
  └── monitoring-cluster.log      # Main logs

/usr/share/elasticsearch/
  ├── logs/                       # Application logs
  └── data/                       # Data storage (mode: 0750)

/etc/elasticsearch/
  ├── elasticsearch.yml           # Main config
  ├── jvm.options                 # JVM settings
  ├── log4j2.properties          # Logging config
  ├── elasticsearch.keystore     # Secure settings
  ├── elastic-stack-ca.p12       # CA certificate
  └── elastic-certificates.p12   # Node certificate
```

## Configuration Variables

### In deploy-elasticsearch.yml:

```yaml
# Enable security (SSL/TLS for transport layer)
elasticsearch_security_enabled: true

# SSL keystore password (empty for no password)
elasticsearch_ssl_keystore_password: ""

# Enable SSL for HTTP API (Kibana, Logstash, etc.)
# false = HTTP only, true = HTTPS
elasticsearch_ssl_enabled: false
```

### Variable Behavior:

| Variable | True | False |
|----------|------|-------|
| `elasticsearch_security_enabled` | Transport SSL enabled, certificates generated | Transport SSL disabled, no certificates |
| `elasticsearch_ssl_enabled` | HTTP uses HTTPS | HTTP uses plain HTTP |

## Task Execution Order

The role executes in this sequence:

1. **directories.yml** - Create all required directories with permissions
2. **ssl-setup.yml** - Generate and distribute certificates (if security enabled)
3. **keystore.yml** - Configure keystore with SSL passwords (if security enabled)
4. **Configuration** - Generate elasticsearch.yml with SSL settings
5. **Service** - Start/restart Elasticsearch

## SSL Certificate Details

### CA Certificate (elastic-stack-ca.p12)
- Generated on first node only
- No password (empty passphrase)
- Used to sign node certificates
- Copied to all nodes

### Node Certificates (elastic-certificates.p12)
- Generated on first node only
- Password: `{{ elasticsearch_ssl_keystore_password }}` (default: empty)
- Contains both public and private keys
- Used for both keystore and truststore
- Copied to all nodes

### Keystore Configuration

The keystore stores secure passwords for:
- `xpack.security.transport.ssl.keystore.secure_password`
- `xpack.security.transport.ssl.truststore.secure_password`

**Auto-cleanup**: The playbook removes `xpack.security.http.ssl.keystore.secure_password` if HTTP SSL is disabled.

## Usage

### Basic Deployment (Security Enabled, HTTP Plain)

```bash
ansible-playbook -i inventory/aws_ec2.yml deploy-elasticsearch.yml
```

This deploys with:
- ✅ Transport layer encrypted (node-to-node)
- ✅ HTTP API on port 9200 (plain HTTP)
- ✅ Certificates auto-generated and distributed

### Enable HTTPS for API

Set in `deploy-elasticsearch.yml`:
```yaml
elasticsearch_ssl_enabled: true
```

Then you'll need additional HTTP certificates (not covered by current automation).

### Disable Security (Development Only)

Set in `deploy-elasticsearch.yml`:
```yaml
elasticsearch_security_enabled: false
```

This skips:
- Certificate generation
- Keystore configuration
- Transport SSL

## Manual Process (Reference)

The automation replicates this manual process:

### Node 1: Generate Certificates

```bash
# Generate CA
/usr/share/elasticsearch/bin/elasticsearch-certutil ca \
  --out elastic-stack-ca.p12 --pass ""

# Generate node certs
/usr/share/elasticsearch/bin/elasticsearch-certutil cert \
  --ca elastic-stack-ca.p12 --ca-pass "" \
  --out elastic-certificates.p12 --pass ""

# Move to config directory
mv elastic-*.p12 /etc/elasticsearch/
chown root:elasticsearch /etc/elasticsearch/elastic-*.p12
chmod 660 /etc/elasticsearch/elastic-*.p12
```

### All Nodes: Configure Keystore

```bash
# Add keystore passwords
/usr/share/elasticsearch/bin/elasticsearch-keystore add \
  xpack.security.transport.ssl.keystore.secure_password

/usr/share/elasticsearch/bin/elasticsearch-keystore add \
  xpack.security.transport.ssl.truststore.secure_password

# Remove HTTP SSL password if not used
/usr/share/elasticsearch/bin/elasticsearch-keystore remove \
  xpack.security.http.ssl.keystore.secure_password
```

### All Nodes: Fix Permissions

```bash
# Create directories
mkdir -p /var/log/elasticsearch /usr/share/elasticsearch/{logs,data}

# Set ownership
chown -R elasticsearch:elasticsearch /var/log/elasticsearch
chown -R elasticsearch:elasticsearch /usr/share/elasticsearch/logs
chown -R elasticsearch:elasticsearch /usr/share/elasticsearch/data

# Set permissions
chmod 755 /var/log/elasticsearch /usr/share/elasticsearch/logs
chmod 750 /usr/share/elasticsearch/data
```

### Node 2+: Copy Certificates

```bash
# From node 1
scp elastic-stack-ca.p12 ec2-user@node2:/tmp/
scp elastic-certificates.p12 ec2-user@node2:/tmp/

# On node 2+
sudo mv /tmp/elastic-*.p12 /etc/elasticsearch/
sudo chown root:elasticsearch /etc/elasticsearch/elastic-*.p12
sudo chmod 660 /etc/elasticsearch/elastic-*.p12
```

## Troubleshooting

### Issue: Permission denied on gc.log

**Error:**
```
[error][logging] Error opening log file 'gc.log': Permission denied
```

**Fix:** The automation sets:
```jinja
-Xlog:gc*:file=/var/log/elasticsearch/gc.log:...
```

### Issue: Unable to create logs dir

**Error:**
```
ERROR: Unable to create logs dir [/usr/share/elasticsearch/logs]
```

**Fix:** The `directories.yml` task creates this with proper ownership.

### Issue: Keystore password error

**Error:**
```
[xpack.security.http.ssl.enabled] is not set, but [...keystore.secure_password] configured
```

**Fix:** The `keystore.yml` task removes unused HTTP SSL keystore password.

### Issue: Certificate not found

**Error:**
```
cannot read configured [PKCS12] keystore [.../elastic-certificates.p12]
```

**Fix:** The `ssl-setup.yml` task ensures certificates are in `/etc/elasticsearch/`.

## Files Created by Automation

| File | Task | Purpose |
|------|------|---------|
| `roles/elasticsearch/tasks/directories.yml` | Directory setup | Creates all required directories with permissions |
| `roles/elasticsearch/tasks/ssl-setup.yml` | Certificate management | Generates and distributes SSL certificates |
| `roles/elasticsearch/tasks/keystore.yml` | Keystore config | Manages secure password storage |
| `roles/elasticsearch/templates/elasticsearch.yml.j2` | Config template | SSL settings in main config |
| `roles/elasticsearch/templates/jvm.options.j2` | JVM config | gc.log path fixed |

## Security Considerations

### Production Recommendations

1. **Use Ansible Vault** for passwords:
   ```yaml
   elasticsearch_ssl_keystore_password: !vault |
     $ANSIBLE_VAULT;1.1;AES256...
   ```

2. **Enable HTTP SSL** for production:
   ```yaml
   elasticsearch_ssl_enabled: true
   ```

3. **Restrict file permissions**:
   - Certificates: 660 (root:elasticsearch)
   - Keystore: 660 (elasticsearch:elasticsearch)

4. **Use unique certificates** per cluster

### Development Shortcuts

- Empty keystore password (`""`) - acceptable for dev
- HTTP plain (port 9200) - acceptable for dev
- Self-signed CA - acceptable for dev

## Testing

### Verify Certificate Installation

```bash
ansible app_monitoring -i inventory/aws_ec2.yml -m shell \
  -a "ls -la /etc/elasticsearch/elastic-*.p12" -b
```

### Verify Keystore Contents

```bash
ansible app_monitoring -i inventory/aws_ec2.yml -m shell \
  -a "/usr/share/elasticsearch/bin/elasticsearch-keystore list" -b
```

### Verify SSL Configuration

```bash
ansible app_monitoring -i inventory/aws_ec2.yml -m shell \
  -a "grep -A5 'xpack.security' /etc/elasticsearch/elasticsearch.yml" -b
```

### Test Cluster Health

```bash
# Plain HTTP (default)
curl http://localhost:9200/_cluster/health?pretty

# With HTTPS (if enabled)
curl -k https://localhost:9200/_cluster/health?pretty
```

## Integration with Existing Playbook

The SSL setup integrates seamlessly:

```yaml
# deploy-elasticsearch.yml includes the role
roles:
  - elasticsearch  # Automatically runs all task files in order
```

Task flow with tags:
```bash
# Run only SSL setup
ansible-playbook deploy-elasticsearch.yml --tags ssl,certificates

# Skip SSL setup
ansible-playbook deploy-elasticsearch.yml --skip-tags ssl

# Run only keystore configuration
ansible-playbook deploy-elasticsearch.yml --tags keystore
```

## References

- [Elasticsearch Security Basics](https://www.elastic.co/guide/en/elasticsearch/reference/current/security-basic-setup.html)
- [TLS/SSL Settings](https://www.elastic.co/guide/en/elasticsearch/reference/current/security-settings.html#transport-tls-ssl-settings)
- [elasticsearch-certutil](https://www.elastic.co/guide/en/elasticsearch/reference/current/certutil.html)
