# How the Elasticsearch Hot/Cold Cluster Ansible Module Works

## 🏗️ Architecture Overview

This Ansible module automates the deployment of a 2-node Elasticsearch hot/cold cluster using Terraform-provided node names for role assignment.

### Infrastructure Flow
```
Terraform → EC2 Instances → Ansible Discovery → Role Assignment → Cluster Formation
```

## 📁 Module Structure

```
ansible-projects/Ansible-elk-prometheus-grafana-alertmgr/
├── deploy-elasticsearch-fixed.yml    # Main deployment playbook
├── deploy-cluster.sh                  # Deployment script wrapper
├── elasticsearch-simple.yml.j2       # Elasticsearch configuration template
├── inventory/
│   └── aws_ec2.yml                   # Dynamic AWS inventory
├── ansible.cfg                       # Ansible configuration
└── requirements.yml                  # Ansible collection requirements
```

## 🔄 Deployment Workflow

### Phase 1: Discovery and Planning
1. **Dynamic Inventory**: Queries AWS EC2 API for instances with `application=monitoring` tag
2. **Node Identification**: Uses Terraform `node_name` attribute from EC2 tags
3. **Role Assignment**: Determines node roles based on naming convention

### Phase 2: Prerequisites Installation
1. **Python Setup**: Installs Python 3.8 (required) and 3.9 (if available) for SSM connectivity
2. **Java Installation**: Installs Amazon Corretto JDK 11
3. **Repository Setup**: Adds Elasticsearch 8.x repository and GPG keys

### Phase 3: Elasticsearch Installation
1. **Package Installation**: Installs Elasticsearch 8.12.0 via YUM
2. **Directory Creation**: Sets up configuration and data directories
3. **Permission Setup**: Configures proper ownership and permissions

### Phase 4: Configuration Generation
1. **Template Processing**: Generates node-specific elasticsearch.yml from Jinja2 template
2. **JVM Configuration**: Sets heap sizes and performance parameters
3. **System Limits**: Configures systemd service limits and overrides

### Phase 5: Cluster Formation
1. **Service Startup**: Enables and starts Elasticsearch services
2. **Discovery Process**: Nodes discover each other using seed hosts
3. **Master Election**: Hot-node-0 becomes the cluster master

### Phase 6: Kibana Installation (Hot Nodes Only)
1. **Conditional Installation**: Installs Kibana 8.12.0 only on nodes containing "hot" in their name
2. **Configuration Setup**: Generates Kibana configuration optimized for hot node operations
3. **Service Management**: Enables and starts Kibana service
4. **Health Verification**: Confirms Kibana API accessibility on port 5601
4. **Health Verification**: Validates cluster formation and node roles

## 🎯 Node Role Assignment Logic

### Terraform Node Names → Elasticsearch Roles

```yaml
# Node type determination
node_type: "{{ 'hot' if 'hot' in node_name else 'cold' }}"
is_master_node: "{{ 'hot-node-0' in node_name }}"

# Role assignment
elasticsearch_node_roles: >-
  {{
    ['master', 'data_hot', 'data_content', 'ingest'] if is_master_node
    else ['data_hot', 'data_content', 'ingest'] if node_type == 'hot'  
    else ['data_cold', 'ingest']
  }}
```

### Mapping Table
| Terraform Name | Node Type | Elasticsearch Roles | Master | 
|----------------|-----------|---------------------|--------|
| staging-elk-hot-node-0 | HOT | master, data_hot, data_content, ingest | ✅ |
| staging-elk-cold-node-0 | COLD | data_cold, ingest | ❌ |

## ⚙️ Configuration Template

### Key Configuration Elements

```yaml
# Network binding - uses actual node IP
network.host: {{ ansible_default_ipv4.address }}

# Node identification - uses Terraform name
node.name: {{ node_name }}

# Role assignment - based on node type
node.roles: {{ elasticsearch_node_roles | to_json }}

# Cluster discovery - all monitoring nodes
discovery.seed_hosts: ["12.0.1.46", "12.0.1.141"]

# Master election - hot-node-0 only
cluster.initial_master_nodes: ["staging-elk-hot-node-0"]
```

### Security Configuration
```yaml
# Disabled for testing environment
xpack.security.enabled: false
xpack.security.http.ssl.enabled: false
xpack.security.transport.ssl.enabled: false
```

## 📊 Kibana Integration (Hot Nodes Only)

### Installation Logic
```yaml
# Kibana is only installed when node name contains "hot"
when: "'hot' in node_name"
```

### Kibana Configuration Template
```yaml
# Basic Settings
server.port: 5601
server.host: "0.0.0.0"
server.name: "{{ inventory_hostname }}"

# Elasticsearch Integration
elasticsearch.hosts: ["http://{{ ansible_default_ipv4.address }}:{{ elasticsearch_http_port }}"]

# Hot Node Optimization
kibana.index: ".kibana-{{ node_type }}"  # Creates .kibana-hot index
path.data: /var/lib/kibana
```

### Why Only Hot Nodes?
- **Performance**: Hot nodes have faster storage and better performance for UI operations
- **Data Access**: Kibana primarily visualizes recent data (stored on hot nodes)
- **Resource Efficiency**: Avoids redundant Kibana installations on cold storage nodes
- **Architecture Clarity**: Single point of access for data visualization

## 🔧 Dynamic Inventory Mechanism

### AWS EC2 Plugin Configuration
```yaml
# inventory/aws_ec2.yml
plugin: aws_ec2
regions:
  - us-east-1
filters:
  - tag:application=monitoring
hostnames:
  - private-ip-address
compose:
  ansible_host: instance_id
  node_name: tags.Name
```

### Key Variables Extracted
- `node_name`: From EC2 Name tag (Terraform-provided)
- `ansible_default_ipv4.address`: Instance private IP
- `instance_id`: For SSM connectivity
- `ec2_availability_zone`: For rack awareness

## 🚀 Service Management

### Systemd Integration
```yaml
# Service enablement
systemd:
  name: elasticsearch
  enabled: yes
  state: started
  daemon_reload: yes

# Custom overrides
/etc/systemd/system/elasticsearch.service.d/override.conf:
  LimitMEMLOCK=infinity
  LimitNOFILE=65535
```

### Health Monitoring
```yaml
# Port availability check
wait_for:
  port: 9200
  host: "{{ ansible_default_ipv4.address }}"
  timeout: 300

# API health verification  
uri:
  url: "http://{{ ansible_default_ipv4.address }}:9200/_cluster/health"
  method: GET
```

## 🎨 Template Variables

### Node-Specific Variables
```yaml
elasticsearch_cluster_name: "monitoring-cluster"
elasticsearch_node_name: "{{ node_name }}"
elasticsearch_node_roles: # Calculated based on node type
elasticsearch_heap_size: "1g"
elasticsearch_discovery_seed_hosts: # All cluster IPs
elasticsearch_initial_master_nodes: # Hot-node-0 only
```

### Template Processing Flow
1. **Gather Facts**: Collects system information
2. **Calculate Variables**: Determines roles and configuration
3. **Template Rendering**: Generates elasticsearch.yml
4. **File Deployment**: Places configuration file with proper permissions

## 🔄 Idempotency Design

### Safe Re-execution
- **Creates Condition**: Uses `creates` parameter for package installations
- **Configuration Validation**: Only updates when changes detected
- **Service Handling**: Graceful restarts via handlers
- **State Verification**: Confirms successful deployment

### Handler System
```yaml
handlers:
  - name: reload systemd
    systemd:
      daemon_reload: yes
      
  - name: restart elasticsearch
    systemd:
      name: elasticsearch
      state: restarted
```

## 📊 Monitoring and Validation

### Health Checks Implemented
1. **Service Status**: systemd service verification
2. **Port Listening**: TCP port 9200/9300 checks
3. **API Responsiveness**: HTTP health endpoint validation
4. **Cluster State**: Node count and role verification

### Success Criteria
- ✅ All services running
- ✅ Cluster status: GREEN
- ✅ Node count: 2
- ✅ Master elected: hot-node-0
- ✅ Roles assigned correctly

## 🛡️ Error Handling

### Built-in Resilience
- **Retry Logic**: API calls with backoff
- **Timeout Management**: Prevents hanging operations
- **Cleanup Procedures**: Data directory reset capability
- **Rollback Safety**: Idempotent operations allow re-runs

### Failure Points Addressed
1. **Network timeouts**: Extended wait periods
2. **Service startup delays**: Staged health checks
3. **Configuration errors**: Template validation
4. **Permission issues**: Explicit ownership setting

## 🔮 Extension Points

### Scalability Options
- **Multi-node support**: Extend role assignment logic
- **Security hardening**: SSL/TLS configuration templates
- **Performance tuning**: JVM and OS parameter optimization
- **Monitoring integration**: Prometheus metrics collection

This modular design ensures reliable, repeatable deployments while maintaining flexibility for future enhancements.