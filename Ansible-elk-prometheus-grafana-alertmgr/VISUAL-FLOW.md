# Elasticsearch SSL Automation - Visual Flow

## 🔄 Certificate Generation & Distribution Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                    Ansible Control Machine                          │
│                                                                      │
│  1. ansible-playbook deploy-elasticsearch.yml                       │
│                                                                      │
└────────────────┬────────────────────────────────────────────────────┘
                 │
                 ├──────────────────────────────────────────┐
                 │                                          │
                 ▼                                          ▼
┌────────────────────────────────┐         ┌────────────────────────────────┐
│   Node 1 (First Node)          │         │   Node 2, 3, 4... (Others)    │
│   groups['app_monitoring'][0]  │         │                                │
├────────────────────────────────┤         ├────────────────────────────────┤
│                                │         │                                │
│ 2. Create directories          │         │ 2. Create directories          │
│    /var/log/elasticsearch      │         │    /var/log/elasticsearch      │
│    /usr/share/elasticsearch/   │         │    /usr/share/elasticsearch/   │
│      - logs/                   │         │      - logs/                   │
│      - data/                   │         │      - data/                   │
│                                │         │                                │
│ 3. Generate CA certificate     │         │                                │
│    elastic-stack-ca.p12        │         │                                │
│                                │         │                                │
│ 4. Generate node certificates  │         │                                │
│    elastic-certificates.p12    │         │                                │
│                                │         │                                │
└────────────┬───────────────────┘         └────────────┬───────────────────┘
             │                                          │
             │ 5. Fetch certs                           │
             └────────────►┌──────────────┐             │
                          │ /tmp/        │             │
                          │ elasticsearch│             │
                          │ -certs/      │◄────────────┘
                          └──────┬───────┘  6. Distribute
                                 │             certs
             ┌───────────────────┴──────────────────────┐
             ▼                                          ▼
┌────────────────────────────────┐         ┌────────────────────────────────┐
│   Node 1                       │         │   Node 2, 3, 4...             │
│                                │         │                                │
│ 7. Move certs to               │         │ 7. Copy certs to               │
│    /etc/elasticsearch/         │         │    /etc/elasticsearch/         │
│                                │         │                                │
│ 8. Configure keystore          │         │ 8. Configure keystore          │
│    - Add transport.keystore    │         │    - Add transport.keystore    │
│    - Add transport.truststore  │         │    - Add transport.truststore  │
│    - Remove http.keystore      │         │    - Remove http.keystore      │
│                                │         │                                │
│ 9. Deploy elasticsearch.yml    │         │ 9. Deploy elasticsearch.yml    │
│    with SSL settings           │         │    with SSL settings           │
│                                │         │                                │
│ 10. Start Elasticsearch        │         │ 10. Start Elasticsearch        │
│                                │         │                                │
└────────────────────────────────┘         └────────────────────────────────┘
             │                                          │
             └──────────────┬───────────────────────────┘
                            │
                            ▼
                ┌───────────────────────┐
                │  Elasticsearch Cluster │
                │  with SSL Transport    │
                └───────────────────────┘
```

## 📊 Task Dependency Graph

```
System Prerequisites
        │
        ├─► Java Installation
        │
        ├─► Elasticsearch Installation
        │
        ▼
┌─────────────────┐
│   Directories   │ ◄── Must exist first
│   (755/750)     │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  SSL Setup      │ ◄── Needs directories for /etc/elasticsearch
│  (Node 1 gen,   │
│   All nodes     │
│   receive)      │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Keystore       │ ◄── Needs certificates in place
│  (Passwords)    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Configuration  │ ◄── Needs keystore for SSL passwords
│  (yml, jvm,     │
│   log4j2)       │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Service Start  │ ◄── All config must be in place
└─────────────────┘
```

## 🗂️ Directory Structure (After Automation)

```
/
├── etc/
│   └── elasticsearch/
│       ├── elasticsearch.yml           # Main config with SSL settings
│       ├── jvm.options                 # Fixed gc.log path
│       ├── log4j2.properties          # Logging config
│       ├── elasticsearch.keystore     # Secure passwords
│       ├── elastic-stack-ca.p12       # CA certificate (660)
│       └── elastic-certificates.p12   # Node certificate (660)
│
├── var/
│   ├── log/
│   │   └── elasticsearch/             # (755, elasticsearch:elasticsearch)
│   │       ├── gc.log                 # GC logs
│   │       └── monitoring-cluster.log # Main logs
│   │
│   └── lib/
│       └── elasticsearch/             # Data directory (from template)
│
└── usr/
    └── share/
        └── elasticsearch/
            ├── logs/                  # (755, elasticsearch:elasticsearch)
            └── data/                  # (750, elasticsearch:elasticsearch)
```

## 🔐 Permission Matrix

| Path | Owner | Group | Mode | Critical? |
|------|-------|-------|------|-----------|
| `/var/log/elasticsearch` | elasticsearch | elasticsearch | 755 | ✅ gc.log writes here |
| `/usr/share/elasticsearch/logs` | elasticsearch | elasticsearch | 755 | ✅ App logs |
| `/usr/share/elasticsearch/data` | elasticsearch | elasticsearch | 750 | ✅ Index data |
| `/etc/elasticsearch/*.p12` | root | elasticsearch | 660 | ✅ Certs readable by ES |
| `/etc/elasticsearch/elasticsearch.keystore` | elasticsearch | elasticsearch | 660 | ✅ Passwords |

## 🎛️ Configuration Flow

```
deploy-elasticsearch.yml
    │
    ├─► elasticsearch_security_enabled: true/false
    │   │
    │   ├─► TRUE  ──► ssl-setup.yml runs    ──► Certs generated
    │   │            keystore.yml runs     ──► Passwords added
    │   │            elasticsearch.yml.j2  ──► xpack.security.enabled: true
    │   │
    │   └─► FALSE ──► ssl-setup.yml skipped
    │                keystore.yml skipped
    │                elasticsearch.yml.j2  ──► xpack.security.enabled: false
    │
    └─► elasticsearch_ssl_enabled: true/false
        │
        ├─► TRUE  ──► xpack.security.http.ssl.enabled: true
        │
        └─► FALSE ──► xpack.security.http.ssl.enabled: false
```

## 🔄 Idempotency Logic

```
Check if cert exists
    │
    ├─► EXISTS     ──► Skip generation
    │
    └─► NOT EXISTS ──► Generate cert

Check if keystore password exists
    │
    ├─► EXISTS     ──► Skip adding
    │
    └─► NOT EXISTS ──► Add password

Check if HTTP SSL password exists + HTTP SSL disabled
    │
    └─► YES ──► Remove password (cleanup)
```

## 📈 Multi-Node Scaling

```
1 Node Cluster:
  elasticsearch_discovery_seed_hosts: ["12.0.1.176"]
  elasticsearch_initial_master_nodes: ["staging-elk-cold-node-0"]

3 Node Cluster:
  elasticsearch_discovery_seed_hosts: ["12.0.1.176", "12.0.2.10", "12.0.3.15"]
  elasticsearch_initial_master_nodes: ["node-0", "node-1", "node-2"]

Auto-detected by:
  {{ groups['app_monitoring'] | length }}
```

## 🚦 Error Handling Flow

```
Task Execution
    │
    ├─► Directory creation
    │   │
    │   ├─► Exists? ──► Set permissions anyway
    │   └─► Missing ──► Create with correct permissions
    │
    ├─► Certificate generation (Node 1)
    │   │
    │   ├─► Exists? ──► Skip (creates: directive)
    │   └─► Missing ──► Generate
    │
    ├─► Certificate distribution (Others)
    │   │
    │   ├─► Exists? ──► Overwrite if different
    │   └─► Missing ──► Copy
    │
    ├─► Keystore password
    │   │
    │   ├─► Exists? ──► Skip
    │   └─► Missing ──► Add
    │
    └─► Service start
        │
        ├─► Config valid? ──► Start/Restart
        └─► Config error ──► Fail with logs
```

## 📋 Checklist (What to Verify)

```
□ All nodes have certificates
  ls -la /etc/elasticsearch/*.p12

□ Keystore contains correct entries
  elasticsearch-keystore list
  
□ Directories have correct permissions
  ls -ld /var/log/elasticsearch /usr/share/elasticsearch/{logs,data}

□ Service is running
  systemctl status elasticsearch

□ Cluster is formed
  curl localhost:9200/_cluster/health?pretty

□ Transport SSL is active
  grep "xpack.security.transport.ssl.enabled: true" /etc/elasticsearch/elasticsearch.yml

□ No HTTP SSL password error
  journalctl -u elasticsearch | grep -i keystore
```

## 🎯 Success Indicators

```
✅ Green cluster status
✅ All nodes visible in cluster
✅ No permission errors in logs
✅ gc.log is being written
✅ Keystore list shows transport passwords only
✅ No "Failed to bind" errors
✅ No "Permission denied" errors
```
