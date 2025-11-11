#!/bin/bash
# Test script for AWS connectivity and EC2 instance discovery
# Run with: wsl bash test-aws-setup.sh

echo "🔍 Testing AWS Setup and EC2 Instance Discovery"
echo "==============================================="

# Activate virtual environment
source ../ansible-venv/bin/activate

echo "1. Testing AWS Credentials..."
if aws sts get-caller-identity >/dev/null 2>&1; then
    echo "✅ AWS credentials are working"
    aws sts get-caller-identity --output table
else
    echo "❌ AWS credentials not configured or not working"
    echo ""
    echo "🔧 To configure AWS credentials, run ONE of the following:"
    echo ""
    echo "Option 1 - Using AWS CLI:"
    echo "  aws configure"
    echo ""
    echo "Option 2 - Using environment variables:"
    echo "  export AWS_ACCESS_KEY_ID='your-access-key-id'"
    echo "  export AWS_SECRET_ACCESS_KEY='your-secret-access-key'"
    echo "  export AWS_DEFAULT_REGION='us-east-1'"
    echo ""
    echo "Option 3 - Using AWS credentials file:"
    echo "  mkdir -p ~/.aws"
    echo "  echo '[default]' > ~/.aws/credentials"
    echo "  echo 'aws_access_key_id = YOUR_ACCESS_KEY' >> ~/.aws/credentials"
    echo "  echo 'aws_secret_access_key = YOUR_SECRET_KEY' >> ~/.aws/credentials"
    echo "  echo '[default]' > ~/.aws/config"
    echo "  echo 'region = us-east-1' >> ~/.aws/config"
    exit 1
fi

echo ""
echo "2. Testing EC2 Instance Discovery..."
INSTANCES=$(aws ec2 describe-instances --query 'Reservations[].Instances[?State.Name==`running`].[InstanceId,Tags[?Key==`Name`].Value|[0],Tags[?Key==`application`].Value|[0]]' --output table)

if [ -n "$INSTANCES" ]; then
    echo "✅ Found running EC2 instances:"
    echo "$INSTANCES"
else
    echo "⚠️  No running EC2 instances found"
fi

echo ""
echo "3. Looking for instances with application=monitoring tag..."
MONITORING_INSTANCES=$(aws ec2 describe-instances \
    --filters "Name=tag:application,Values=monitoring" "Name=instance-state-name,Values=running" \
    --query 'Reservations[].Instances[].[InstanceId,Tags[?Key==`Name`].Value|[0],PrivateIpAddress,InstanceType]' \
    --output table)

if [ -n "$MONITORING_INSTANCES" ] && [ "$MONITORING_INSTANCES" != "None" ]; then
    echo "✅ Found monitoring instances:"
    echo "$MONITORING_INSTANCES"
    
    echo ""
    echo "4. Looking for cold storage nodes (name contains 'cold')..."
    COLD_INSTANCES=$(aws ec2 describe-instances \
        --filters "Name=tag:application,Values=monitoring" "Name=instance-state-name,Values=running" \
        --query 'Reservations[].Instances[?contains(Tags[?Key==`Name`].Value|[0], `cold`)].[InstanceId,Tags[?Key==`Name`].Value|[0],PrivateIpAddress,InstanceType]' \
        --output table)
    
    if [ -n "$COLD_INSTANCES" ] && [ "$COLD_INSTANCES" != "None" ]; then
        echo "✅ Found cold storage nodes:"
        echo "$COLD_INSTANCES"
    else
        echo "⚠️  No instances found with 'cold' in the name"
        echo "   Make sure your instances have names like: 'monitoring-cold-node-1', 'cold-storage-1', etc."
    fi
else
    echo "⚠️  No instances found with application=monitoring tag"
    echo "   Make sure to tag your EC2 instances with: application=monitoring"
fi

echo ""
echo "5. Testing Ansible Dynamic Inventory..."
echo "📋 Running: ansible-inventory --list"
ansible-inventory --list

echo ""
echo "🎯 If you see your instances above, you can proceed with:"
echo "   wsl bash -c \"source ../ansible-venv/bin/activate && ansible elasticsearch_cold_nodes -m ping\""
echo "   wsl bash -c \"source ../ansible-venv/bin/activate && ansible-playbook deploy-elasticsearch.yml\""