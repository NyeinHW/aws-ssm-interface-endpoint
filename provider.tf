provider "aws" {
  alias  = "sg"
  region = "ap-southeast-1"
}

provider "aws" {
  alias  = "jp"
  region = "ap-northeast-1"
}

provider "aws" {
  alias  = "ie"
  region = "eu-west-1"
}
