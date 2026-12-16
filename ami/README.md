### Build the Singapore Packer image

Packer launches one temporary EC2 builder in Singapore and creates one
region-specific Ubuntu AMI.

```bash
cd ami
packer init .
packer validate -var-file="variables.pkrvars.hcl" .
packer build -var-file="variables.pkrvars.hcl" .
cd ..
```

The AMI is tagged `hub-spoke-demo-ubuntu-no-ssm-agent` and is used by the
Singapore Spoke instance. Japan and Ireland use Amazon Linux 2023 instead.

AMI IDs are region-specific and cannot be launched directly in another region.
