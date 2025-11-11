#!/bin/bash
# Activation script for Ansible virtual environment
# Usage: source activate-ansible.sh

echo "🚀 Activating Ansible Virtual Environment"
echo "========================================="

# Activate virtual environment
source ../ansible-venv/bin/activate

# Set environment variables for better Ansible experience
export ANSIBLE_HOST_KEY_CHECKING=False
export ANSIBLE_STDOUT_CALLBACK=yaml
export ANSIBLE_CALLBACKS_ENABLED=profile_tasks,timer

# Display versions
echo "✅ Virtual environment activated!"
echo "📦 Python: $(python --version)"
echo "🔧 Ansible: $(ansible --version | head -n1)"
echo "☁️  boto3: $(python -c 'import boto3; print("v" + boto3.__version__)')"

echo ""
echo "🔑 AWS Configuration Status:"
if [ -f ~/.aws/credentials ] || [ -n "$AWS_ACCESS_KEY_ID" ]; then
    echo "✅ AWS credentials are configured"
else
    echo "⚠️  AWS credentials not found. Configure with:"
    echo "   export AWS_ACCESS_KEY_ID='your-access-key'"
    echo "   export AWS_SECRET_ACCESS_KEY='your-secret-key'"
    echo "   export AWS_DEFAULT_REGION='us-east-1'"
fi

echo ""
echo "🎯 Quick Commands:"
echo "   ansible-inventory --list                    # List discovered instances"
echo "   ansible elasticsearch_cold_nodes -m ping   # Test connectivity"
echo "   ansible-playbook deploy-elasticsearch.yml  # Deploy Elasticsearch"
echo ""
echo "💡 To deactivate: deactivate"