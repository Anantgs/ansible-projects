#!/bin/bash
# Quick deployment script for Elasticsearch cold storage nodes

set -e

echo "🚀 Starting Elasticsearch Cold Storage Deployment"
echo "================================================="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
print_status "Checking prerequisites..."

# Check if ansible is installed
if ! command -v ansible &> /dev/null; then
    print_error "Ansible is not installed. Please install Ansible 2.14 or higher."
    exit 1
fi

# Check ansible version
ANSIBLE_VERSION=$(ansible --version | head -n1 | cut -d' ' -f3)
print_success "Ansible version: $ANSIBLE_VERSION"

# Check if AWS CLI is configured
if ! command -v aws &> /dev/null; then
    print_warning "AWS CLI not found. Make sure AWS credentials are configured."
else
    print_success "AWS CLI found"
fi

# Check if boto3 is available
if ! python3 -c "import boto3" 2>/dev/null; then
    print_error "boto3 not found. Installing..."
    pip3 install boto3
fi

# Install required collections
print_status "Installing required Ansible collections..."
if ansible-galaxy collection install -r requirements.yml; then
    print_success "Collections installed successfully"
else
    print_error "Failed to install collections"
    exit 1
fi

# Test dynamic inventory
print_status "Testing dynamic inventory..."
if ansible-inventory --list > /dev/null 2>&1; then
    print_success "Dynamic inventory working"
    
    # Show discovered cold nodes
    COLD_NODES=$(ansible-inventory --list | grep -A 20 "elasticsearch_cold_nodes" | grep -E '^\s+"[0-9]' | wc -l)
    if [ "$COLD_NODES" -gt 0 ]; then
        print_success "Found $COLD_NODES cold storage nodes"
        echo "Cold nodes:"
        ansible-inventory --list | grep -A 20 "elasticsearch_cold_nodes" | grep -E '^\s+"[0-9]' | sed 's/^[[:space:]]*/  - /'
    else
        print_warning "No cold storage nodes found. Make sure your EC2 instances have:"
        echo "  - Tag: application=monitoring"
        echo "  - Name containing 'cold'"
        echo "  - Running state"
    fi
else
    print_error "Dynamic inventory failed. Check AWS credentials and permissions."
    exit 1
fi

# Test connectivity
print_status "Testing SSH connectivity to cold nodes..."
if ansible elasticsearch_cold_nodes -m ping > /dev/null 2>&1; then
    print_success "SSH connectivity test passed"
else
    print_warning "SSH connectivity test failed. Check:"
    echo "  - SSH key path in ansible.cfg"
    echo "  - Security groups allow SSH from your IP"
    echo "  - Instance status is running"
fi

# Option to run deployment
echo ""
read -p "Do you want to proceed with Elasticsearch deployment? (y/N): " -n 1 -r
echo ""

if [[ $REPLY =~ ^[Yy]$ ]]; then
    print_status "Starting Elasticsearch deployment..."
    
    # Ask for confirmation for production
    echo ""
    print_warning "This will install and configure Elasticsearch on all cold storage nodes."
    read -p "Are you sure you want to continue? (y/N): " -n 1 -r
    echo ""
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        # Run the playbook
        if ansible-playbook deploy-elasticsearch.yml; then
            print_success "Elasticsearch deployment completed successfully!"
            echo ""
            print_status "Next steps:"
            echo "  1. Verify cluster health: curl http://node-ip:9200/_cluster/health"
            echo "  2. Check node info: curl http://node-ip:9200/_nodes/_local"
            echo "  3. Monitor logs: tail -f /var/log/elasticsearch/monitoring-cluster.log"
        else
            print_error "Deployment failed. Check the error messages above."
            exit 1
        fi
    else
        print_status "Deployment cancelled."
    fi
else
    print_status "Deployment skipped. You can run it manually with:"
    echo "  ansible-playbook deploy-elasticsearch.yml"
fi

echo ""
print_success "Script completed!"