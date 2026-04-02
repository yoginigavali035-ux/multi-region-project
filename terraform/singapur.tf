# ----------------------------
# Provider - Singapore Region
# ----------------------------

provider "aws" {
  alias  = "singapore"
  region = "ap-southeast-1"
}

# ----------------------------
# VPC
# ----------------------------

resource "aws_vpc" "singapore_vpc" {
  provider   = aws.singapore
  cidr_block = "10.20.0.0/16"

  tags = {
    Name = "Singapore-VPC"
  }
}

# ----------------------------
# Internet Gateway
# ----------------------------

resource "aws_internet_gateway" "singapore_igw" {
  provider = aws.singapore
  vpc_id   = aws_vpc.singapore_vpc.id

  tags = {
    Name = "Singapore-IGW"
  }
}

# ----------------------------
# Public Subnet 1
# ----------------------------

resource "aws_subnet" "singapore_public_subnet1" {
  provider                  = aws.singapore
  vpc_id                    = aws_vpc.singapore_vpc.id
  cidr_block                = "10.20.1.0/24"
  availability_zone         = "ap-southeast-1a"
  map_public_ip_on_launch   = true

  tags = {
    Name = "Singapore-Public-Subnet-1"
  }
}

# ----------------------------
# Public Subnet 2
# ----------------------------

resource "aws_subnet" "singapore_public_subnet2" {
  provider                  = aws.singapore
  vpc_id                    = aws_vpc.singapore_vpc.id
  cidr_block                = "10.20.2.0/24"
  availability_zone         = "ap-southeast-1b"
  map_public_ip_on_launch   = true

  tags = {
    Name = "Singapore-Public-Subnet-2"
  }
}

# ----------------------------
# Route Table
# ----------------------------

resource "aws_route_table" "singapore_rt" {
  provider = aws.singapore
  vpc_id   = aws_vpc.singapore_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.singapore_igw.id
  }

  tags = {
    Name = "Singapore-Route-Table"
  }
}

# Associate Route Table
resource "aws_route_table_association" "singapore_rt_assoc1" {
  provider       = aws.singapore
  subnet_id      = aws_subnet.singapore_public_subnet1.id
  route_table_id = aws_route_table.singapore_rt.id
}

resource "aws_route_table_association" "singapore_rt_assoc2" {
  provider       = aws.singapore
  subnet_id      = aws_subnet.singapore_public_subnet2.id
  route_table_id = aws_route_table.singapore_rt.id
}

# ----------------------------
# ALB Security Group
# ----------------------------

resource "aws_security_group" "singapore_alb_sg" {
  provider = aws.singapore
  name     = "Singapore-ALB-SG"
  vpc_id   = aws_vpc.singapore_vpc.id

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

resource "aws_security_group" "singapore_ec2_sg" {
  provider = aws.singapore
  name     = "Singapore-EC2-SG"
  vpc_id   = aws_vpc.singapore_vpc.id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.singapore_alb_sg.id]
  }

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
resource "aws_lb" "singapore_alb" {
  provider           = aws.singapore
  name               = "Singapore-ALB"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.singapore_alb_sg.id]
  subnets            = [
    aws_subnet.singapore_public_subnet1.id,
    aws_subnet.singapore_public_subnet2.id
  ]
}

# ----------------------------
# Target Group
# ----------------------------

resource "aws_lb_target_group" "singapore_tg" {
  provider = aws.singapore
  name     = "Singapore-TG"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.singapore_vpc.id

  health_check {
    path = "/"
    port = "80"
  }
}

# ----------------------------
# Listener
# ----------------------------
resource "aws_lb_listener" "singapore_listener" {
  provider          = aws.singapore
  load_balancer_arn = aws_lb.singapore_alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.singapore_tg.arn
  }
}

# ----------------------------
# Launch Template
# ----------------------------
resource "aws_launch_template" "singapore_lt" {
  provider      = aws.singapore
  name_prefix   = "Singapore-LT"
  image_id      = "ami-0c0292c4186d3d1ec" 
  instance_type = "t3.micro"

  vpc_security_group_ids = [aws_security_group.singapore_ec2_sg.id]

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
resource "aws_autoscaling_group" "singapore_asg" {
  provider = aws.singapore
  desired_capacity     = 2
  max_size             = 3
  min_size             = 1

  vpc_zone_identifier = [
    aws_subnet.singapore_public_subnet1.id,
    aws_subnet.singapore_public_subnet2.id
  ]

  launch_template {
    id      = aws_launch_template.singapore_lt.id
    version = "$Latest"
  }

  target_group_arns = [aws_lb_target_group.singapore_tg.arn]
}