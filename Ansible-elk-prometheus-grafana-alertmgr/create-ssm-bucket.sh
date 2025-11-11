#!/bin/bash
# Script to create S3 bucket for SSM session logging

# Configuration
BUCKET_NAME="ssm-session-logs-$(aws sts get-caller-identity --query Account --output text)-us-east-1"
REGION="us-east-1"

echo "Creating S3 bucket: $BUCKET_NAME"

# Create the bucket
aws s3api create-bucket \
    --bucket "$BUCKET_NAME" \
    --region "$REGION" \
    2>/dev/null || echo "Bucket might already exist or error occurred"

# Enable versioning
aws s3api put-bucket-versioning \
    --bucket "$BUCKET_NAME" \
    --versioning-configuration Status=Enabled

# Enable encryption
aws s3api put-bucket-encryption \
    --bucket "$BUCKET_NAME" \
    --server-side-encryption-configuration '{
        "Rules": [{
            "ApplyServerSideEncryptionByDefault": {
                "SSEAlgorithm": "AES256"
            }
        }]
    }'

# Block public access
aws s3api put-public-access-block \
    --bucket "$BUCKET_NAME" \
    --public-access-block-configuration \
        "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# Add lifecycle policy to clean up old logs (30 days)
aws s3api put-bucket-lifecycle-configuration \
    --bucket "$BUCKET_NAME" \
    --lifecycle-configuration '{
        "Rules": [{
            "Id": "DeleteOldSSMLogs",
            "Status": "Enabled",
            "Prefix": "",
            "Expiration": {
                "Days": 30
            }
        }]
    }'

echo "S3 bucket created successfully: $BUCKET_NAME"
echo ""
echo "Add this to your ansible configuration:"
echo "ansible_aws_ssm_bucket_name: $BUCKET_NAME"
