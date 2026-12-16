resource "aws_iam_role" "session_manager" {
  provider = aws.sg
  name     = var.session_manager_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "session_manager" {
  provider   = aws.sg
  role       = aws_iam_role.session_manager.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "session_manager" {
  provider = aws.sg
  name     = var.session_manager_role_name
  role     = aws_iam_role.session_manager.name
}
