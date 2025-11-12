#!/bin/bash
# Elasticsearch + Kibana Cluster Verification Script
# Usage: ./verify-cluster.sh

echo "🔍 Elasticsearch + Kibana Cluster Verification"
echo "==============================================="

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Get inventory hosts
echo "📋 Discovering cluster nodes..."
HOSTS=$(ansible-inventory -i inventory/aws_ec2.yml --list | jq -r '.app_monitoring.hosts[]' 2>/dev/null || echo "Error: Could not get inventory")

if [[ "$HOSTS" == "Error"* ]]; then
    echo -e "${RED}❌ Failed to get inventory. Check AWS credentials and inventory configuration.${NC}"
    exit 1
fi

echo "Found nodes: $HOSTS"
echo ""

# Function to check service on specific nodes
check_service() {
    local service=$1
    local port=$2
    local filter=$3
    
    echo "🔍 Checking $service service..."
    
    for host in $HOSTS; do
        # Skip if filter is specified and host doesn't match
        if [[ -n "$filter" && "$host" != *"$filter"* ]]; then
            continue
        fi
        
        echo -n "  $host ($service): "
        
        # Check if service is running
        result=$(ansible $host -m shell -a "curl -s http://localhost:$port/_cluster/health 2>/dev/null || curl -s http://localhost:$port/api/status 2>/dev/null || echo 'FAILED'" -i inventory/aws_ec2.yml 2>/dev/null | grep -A1 "SUCCESS" | tail -1 | sed 's/^[ \t]*//')
        
        if [[ "$result" == *"green"* ]] || [[ "$result" == *"yellow"* ]] || [[ "$result" == *"available"* ]]; then
            echo -e "${GREEN}✅ HEALTHY${NC}"
        elif [[ "$result" == "FAILED" ]] || [[ "$result" == "" ]]; then
            echo -e "${RED}❌ DOWN${NC}"
        else
            echo -e "${YELLOW}⚠️ UNKNOWN${NC}"
        fi
    done
    echo ""
}

# Check Elasticsearch (all nodes)
check_service "Elasticsearch" "9200" ""

# Check Kibana (hot nodes only)  
check_service "Kibana" "5601" "hot"

# Detailed cluster health
echo "📊 Detailed Cluster Information"
echo "==============================="

# Get first host for cluster-wide queries
FIRST_HOST=$(echo $HOSTS | cut -d' ' -f1)

echo "🔍 Cluster Health:"
ansible $FIRST_HOST -m shell -a 'curl -s http://localhost:9200/_cluster/health?pretty' -i inventory/aws_ec2.yml 2>/dev/null | grep -A20 "SUCCESS" | tail -20

echo ""
echo "🗂️ Node Roles:"
ansible $FIRST_HOST -m shell -a 'curl -s http://localhost:9200/_cat/nodes?v&h=name,node.role,master' -i inventory/aws_ec2.yml 2>/dev/null | grep -A10 "SUCCESS" | tail -10

# Check Kibana access (hot nodes only)
echo ""
echo "🌐 Kibana Access Points:"
for host in $HOSTS; do
    if [[ "$host" == *"hot"* ]]; then
        echo "  🔗 http://$host:5601 (Kibana Dashboard)"
    fi
done

echo ""
echo "✅ Verification Complete!"
echo ""
echo "💡 Tips:"
echo "  - Green cluster status = All good"
echo "  - Yellow cluster status = Functional but check logs"  
echo "  - Red cluster status = Issues need attention"
echo "  - Access Kibana via the URLs listed above"