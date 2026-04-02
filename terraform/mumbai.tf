# ----------------------------
# Provider - Mumbai Region
# ----------------------------
provider "aws" {
  alias  = "mumbai"
  region = "ap-south-1"
}

# ----------------------------
# VPC
# ----------------------------
resource "aws_vpc" "mumbai_vpc" {
  provider   = aws.mumbai
  cidr_block = "10.10.0.0/16"

  tags = {
    Name = "Mumbai-VPC"
  }
}

# ----------------------------
# Internet Gateway
# ----------------------------
resource "aws_internet_gateway" "mumbai_igw" {
  provider = aws.mumbai
  vpc_id   = aws_vpc.mumbai_vpc.id

  tags = {
    Name = "Mumbai-IGW"
  }
}

# ----------------------------
# Public Subnet 1
# ----------------------------
resource "aws_subnet" "mumbai_public_subnet1" {
  provider                = aws.mumbai
  vpc_id                  = aws_vpc.mumbai_vpc.id
  cidr_block              = "10.10.1.0/24"
  availability_zone       = "ap-south-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "Mumbai-Public-Subnet-1"
  }
}

# ----------------------------
# Public Subnet 2
# ----------------------------
resource "aws_subnet" "mumbai_public_subnet2" {
  provider                = aws.mumbai
  vpc_id                  = aws_vpc.mumbai_vpc.id
  cidr_block              = "10.10.2.0/24"
  availability_zone       = "ap-south-1b"
  map_public_ip_on_launch = true

  tags = {
    Name = "Mumbai-Public-Subnet-2"
  }
}

# ----------------------------
# Route Table
# ----------------------------
resource "aws_route_table" "mumbai_rt" {
  provider = aws.mumbai
  vpc_id   = aws_vpc.mumbai_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.mumbai_igw.id
  }

  tags = {
    Name = "Mumbai-Route-Table"
  }
}

# Associate Route Table
resource "aws_route_table_association" "mumbai_rt_assoc1" {
  provider       = aws.mumbai
  subnet_id      = aws_subnet.mumbai_public_subnet1.id
  route_table_id = aws_route_table.mumbai_rt.id
}

resource "aws_route_table_association" "mumbai_rt_assoc2" {
  provider       = aws.mumbai
  subnet_id      = aws_subnet.mumbai_public_subnet2.id
  route_table_id = aws_route_table.mumbai_rt.id
}

# ----------------------------
# ALB Security Group
# ----------------------------
resource "aws_security_group" "mumbai_alb_sg" {
  provider = aws.mumbai
  name     = "Mumbai-ALB-SG"
  vpc_id   = aws_vpc.mumbai_vpc.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ----------------------------
# EC2 Security Group
# ----------------------------
resource "aws_security_group" "mumbai_ec2_sg" {
  provider = aws.mumbai
  name     = "Mumbai-EC2-SG"
  vpc_id   = aws_vpc.mumbai_vpc.id

  # Allow traffic from ALB only
  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.mumbai_alb_sg.id]
  }

  # SSH (for testing)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ----------------------------
# Application Load Balancer
# ----------------------------
resource "aws_lb" "mumbai_alb" {
  provider           = aws.mumbai
  name               = "Mumbai-ALB"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.mumbai_alb_sg.id]
  subnets = [
    aws_subnet.mumbai_public_subnet1.id,
    aws_subnet.mumbai_public_subnet2.id
  ]
}

# ----------------------------
# Target Group
# ----------------------------
resource "aws_lb_target_group" "mumbai_tg" {
  provider = aws.mumbai
  name     = "Mumbai-TG"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.mumbai_vpc.id

  health_check {
    path = "/"
    port = "80"
  }
}

# ----------------------------
# Listener
# ----------------------------
resource "aws_lb_listener" "mumbai_listener" {
  provider          = aws.mumbai
  load_balancer_arn = aws_lb.mumbai_alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.mumbai_tg.arn
  }
}

# ----------------------------
# Launch Template
# ----------------------------
resource "aws_launch_template" "mumbai_lt" {
  provider      = aws.mumbai
  name_prefix   = "Mumbai-LT"
  image_id      = "ami-045443a70fafb8bbc" 
  instance_type = "t3.micro"

  vpc_security_group_ids = [aws_security_group.mumbai_ec2_sg.id]

  user_data = base64encode(<<EOF
#!/bin/bash
yum update -y
curl -sL https://rpm.nodesource.com/setup_18.x | bash -
yum install -y nodejs git

cd /home/ec2-user
git clone https://github.com/yoginigavali035-ux/multi-region-project.git
cd multi-region-project/app
npm install
node app.js
EOF
  )
}

# ----------------------------
# Auto Scaling Group
# ----------------------------
resource "aws_autoscaling_group" "mumbai_asg" {
  provider = aws.mumbai
  desired_capacity = 2
  max_size         = 3
  min_size         = 1

  vpc_zone_identifier = [
    aws_subnet.mumbai_public_subnet1.id,
    aws_subnet.mumbai_public_subnet2.id
  ]

  launch_template {
    id      = aws_launch_template.mumbai_lt.id
    version = "$Latest"
  }

  target_group_arns = [aws_lb_target_group.mumbai_tg.arn]
}