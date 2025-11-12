#!/bin/bash

# Elasticsearch Hot/Cold Cluster - One-Go Deployment Script
# =========================================================

echo "🚀 Starting Elasticsearch Hot/Cold Cluster Deployment..."
echo "========================================================="

# Change to the correct directory
cd /mnt/d/ALL-DEVOPS/NOTES/devops-notes-extended/ansible-projects/Ansible-elk-prometheus-grafana-alertmgr

# Check if inventory file exists
if [ ! -f "inventory/aws_ec2.yml" ]; then
    echo "❌ Error: inventory/aws_ec2.yml not found!"
    exit 1
fi

# Check if template file exists
if [ ! -f "elasticsearch-simple.yml.j2" ]; then
    echo "❌ Error: elasticsearch-simple.yml.j2 template not found!"
    exit 1
fi

# Run the deployment
echo "📋 Running Ansible playbook..."
echo "Command: ansible-playbook deploy-elasticsearch-one-go.yml -i inventory/aws_ec2.yml -e ansible_python_interpreter=/usr/bin/python3.8"
echo ""

ansible-playbook deploy-elasticsearch-one-go.yml \
    -i inventory/aws_ec2.yml \
    -e ansible_python_interpreter=/usr/bin/python3.8

# Check deployment result
if [ $? -eq 0 ]; then
    echo ""
    echo "✅ Deployment completed successfully!"
    echo "🔗 Your Elasticsearch cluster is ready!"
    echo ""
    echo "Quick health check:"
    echo "curl http://12.0.1.91:9200/_cluster/health"
    echo ""
else
    echo ""
    echo "❌ Deployment failed! Check the logs above for details."
    exit 1
fi