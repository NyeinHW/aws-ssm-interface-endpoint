### Build the Packer image

```bash
cd ami
packer init .
packer validate -var-file="variables.pkrvars.hcl" .
packer build -var-file="variables.pkrvars.hcl" .
```


### created ami - hub-spoke-demo-ubuntu-no-ssm-agent