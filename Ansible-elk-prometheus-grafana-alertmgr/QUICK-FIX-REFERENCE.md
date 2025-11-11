# Quick Troubleshooting Reference Card

## 🚨 Emergency Fixes - Top 3 Issues

### Issue #1: Service Won't Start - "keystore password was incorrect"
```bash
# CHECK KEYSTORE
/usr/share/elasticsearch/bin/elasticsearch-keystore list

# IF YOU SEE SSL PASSWORD ENTRIES WITH EMPTY CERT PASSWORDS, REMOVE THEM:
elasticsearch-keystore upgrade
echo "y" | elasticsearch-keystore remove xpack.security.transport.ssl.keystore.secure_password
echo "y" | elasticsearch-keystore remove xpack.security.transport.ssl.truststore.secure_password
echo "y" | elasticsearch-keystore remove xpack.security.http.ssl.keystore.secure_password
systemctl restart elasticsearch
```

### Issue #2: Cluster Won't Form - "master not discovered"
```bash
# CHECK NODE ROLES
grep "node.roles" /etc/elasticsearch/elasticsearch.yml

# SHOULD BE: ["master", "data_cold", "ingest"]
# IF MASTER IS MISSING, ADD IT:
sed -i 's/node.roles: .*/node.roles: ["master", "data_cold", "ingest"]/' /etc/elasticsearch/elasticsearch.yml
systemctl restart elasticsearch
```

### Issue #3: Health Check Fails - Connection Refused
```bash
# DON'T USE LOCALHOST - USE ACTUAL IP
# WRONG:
curl http://localhost:9200/_cluster/health

# CORRECT:
curl http://12.0.1.13:9200/_cluster/health

# 401 = SUCCESS (service up, needs auth)
# 200 = SUCCESS (service up, data returned)
# Connection refused = Check network.host binding
```

---

## 📊 Quick Diagnostic Commands

### Check Service Status
```bash
systemctl status elasticsearch
journalctl -u elasticsearch -n 50
```

### Check Logs
```bash
tail -100 /var/log/elasticsearch/elasticsearch.log
tail -100 /var/log/elasticsearch/monitoring-cluster.log
```

### Verify Keystore (Expected State)
```bash
/usr/share/elasticsearch/bin/elasticsearch-keystore list
# Expected output (for empty cert passwords):
# autoconfiguration.password_hash
# keystore.seed
```

### Check Network Binding
```bash
netstat -tln | grep 9200
# Should show: IP:9200 (e.g., 12.0.1.13:9200)
```

### Test HTTP Endpoint
```bash
# Replace with your actual IP
curl -v http://12.0.1.13:9200/_cluster/health
```

---

## ✅ Expected Successful State

### Keystore Contents (Empty Cert Passwords)
```
autoconfiguration.password_hash
keystore.seed
```

### Service Status
```
Active: active (running)
```

### Logs Show
```
[INFO] started {node-name}
publish_address {IP:9200}, bound_addresses {IP:9200}
```

### HTTP Response
```json
// 200 OK (no auth) or 401 Unauthorized (auth enabled)
{
  "error": {
    "type": "security_exception",
    "reason": "missing authentication credentials"
  }
}
```

---

## 🔧 Configuration Checklist

- [ ] `elasticsearch_ssl_keystore_password: ""` (empty for certs with no password)
- [ ] `elasticsearch_node_roles:` includes `"master"` for single-node
- [ ] Health check uses `{{ ansible_default_ipv4.address }}` not `localhost`
- [ ] Health check accepts `[200, 401]` status codes
- [ ] Keystore has NO SSL password entries for empty cert passwords

---

## 📖 Full Documentation

For detailed explanations and additional troubleshooting:
- **TROUBLESHOOTING-FIXES.md** - Complete guide (600+ lines)
- **FIXES-APPLIED.md** - Summary of changes (280+ lines)
- **README.md** - Quick start and common issues

---

## 🆘 Still Having Issues?

1. Check keystore contents (should only have 2 entries for empty passwords)
2. Verify master role is present in node.roles
3. Confirm health check uses IP address, not localhost
4. Check `/var/log/elasticsearch/` for specific error messages
5. Verify Elasticsearch is bound to IP (not 127.0.0.1)
6. For fresh start: `rm -rf /var/lib/elasticsearch/*` then restart

---

**Last Updated:** November 12, 2025
**Status:** All 9 critical issues fixed and documented
