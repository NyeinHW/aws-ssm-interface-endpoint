packer {
  required_plugins {
    amazon = {
      version = ">= 1.3.0"
      source   = "github.com/hashicorp/amazon"
    }
  }
}

source "amazon-ebs" "no_ssm_agent" {
  ami_name      = "${var.owner}-ubuntu-no-ssm-agent-{{timestamp}}"
  region        = var.aws_region
  instance_type = var.aws_instance_type
  # ami_groups = ["all"] # makes the AMI public - leave commented out

  tags = {
    Name = "${var.owner}-ubuntu-no-ssm-agent"
  }

  source_ami_filter {
    filters = {
      virtualization-type = "hvm"
      name                = "ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"
      root-device-type    = "ebs"
    }
    owners      = ["099720109477"] # Canonical
    most_recent = true
  }

  communicator = "ssh"
  ssh_username = "ubuntu"
}

build {
  sources = [
    "source.amazon-ebs.no_ssm_agent"
  ]

  provisioner "shell" {
    inline = [
      "sleep 10",
      "sudo snap remove amazon-ssm-agent"
    ]
  }
}
