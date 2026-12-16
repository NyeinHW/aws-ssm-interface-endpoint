#!/bin/bash
# Log everything with timestamps
exec > /var/log/user-data.log 2>&1

echo "$(date): ${instance_name} - installing SSM Agent (not pre-installed on this AMI)..."
cd /tmp

echo "$(date): Downloading SSM Agent from S3..."
s3_url="https://s3.${s3_region}.amazonaws.com/amazon-ssm-${s3_region}/latest/debian_amd64/amazon-ssm-agent.deb"
if curl --fail --silent --show-error --location "$s3_url" --output amazon-ssm-agent.deb; then
  echo "$(date): Downloaded SSM Agent successfully"

  echo "$(date): Installing SSM Agent..."
  dpkg -i amazon-ssm-agent.deb

  echo "$(date): Starting SSM Agent..."
  systemctl enable --now amazon-ssm-agent

  systemctl status amazon-ssm-agent --no-pager
else
  echo "$(date): Failed to download SSM Agent from S3"
  exit 1
fi

echo "$(date): ${instance_name} user-data complete"
