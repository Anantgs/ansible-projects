#!/bin/bash

echo "🔍 Checking SSM status for discovered instances..."

# Get instance IDs from inventory
if [ -f "inventory/hosts" ]; then
    INSTANCE_IDS=$(grep "ansible_host=" inventory/hosts | awk -F'=' '{print $2}' | awk '{print $1}' | tr '\n' ' ')
    echo "Found instances: $INSTANCE_IDS"
else
    echo "❌ No inventory/hosts file found. Run inventory generation first."
    exit 1
fi

# Check SSM status for each instance
echo ""
echo "📊 SSM Status Check:"
echo "===================="

for instance_id in $INSTANCE_IDS; do
    echo -n "Checking $instance_id... "
    
    status=$(aws ssm describe-instance-information \
        --instance-information-filter-list "key=InstanceIds,valueSet=$instance_id" \
        --profile Vindicia_RNDQA \
        --region us-west-2 \
        --query 'InstanceInformationList[0].PingStatus' \
        --output text 2>/dev/null)
    
    if [ "$status" = "Online" ]; then
        echo "✅ SSM Online"
    elif [ "$status" = "None" ] || [ "$status" = "" ]; then
        echo "❌ Not registered with SSM"
    else
        echo "⚠️  Status: $status"
    fi
done

echo ""
echo "🚀 To test SSM connectivity with Ansible:"
echo "ansible-playbook test-ssm-after-inventory.yml"
