provider "aws" {

  region = "ap-south-1"

}



data "aws_vpc" "default" {

  default = true

}



data "aws_subnets" "default" {

  filter {

    name   = "vpc-id"

    values = [data.aws_vpc.default.id]

  }

}



resource "aws_security_group" "ec2_sg" {

  name        = "ec2-http-sg"

  description = "Allow HTTP and SSH"

  vpc_id      = data.aws_vpc.default.id



  ingress {

    from_port   = 22

    to_port     = 22

    protocol    = "tcp"

    cidr_blocks = ["0.0.0.0/0"] # For demo only

  }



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



resource "aws_security_group" "alb_sg" {

  name        = "alb-http-sg"

  description = "Allow HTTP"

  vpc_id      = data.aws_vpc.default.id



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



locals {

  user_data = <<-EOF

              #!/bin/bash

              sudo apt-get update

              sudo apt-get install -y nginx

              sudo systemctl enable --now nginx

              echo "Hai Jagadeeswari" > /var/www/html/index.html

              EOF

}



resource "aws_instance" "ec2_instance" {

  count         = 2

  ami           = "ami-0f5ee92e2d63afc18"

  instance_type = "t3.micro"

  subnet_id     = data.aws_subnets.default.ids[count.index]

  vpc_security_group_ids = [aws_security_group.ec2_sg.id]

  user_data     = local.user_data



  tags = {

    Name = "ec2_instance-${count.index + 1}"

  }

}



resource "aws_lb_target_group" "web_tg" {

  name     = "web-targets"

  port     = 80

  protocol = "HTTP"

  vpc_id   = data.aws_vpc.default.id



  health_check {

    path                = "/"

    protocol            = "HTTP"

    interval            = 30

    timeout             = 5

    healthy_threshold   = 2

    unhealthy_threshold = 2

  }

}



resource "aws_lb_target_group_attachment" "web_attach" {

  count            = 2

  target_group_arn = aws_lb_target_group.web_tg.arn

  target_id        = aws_instance.ec2_instance[count.index].id

  port             = 80

}



resource "aws_lb" "web_alb" {

  name               = "web-loadbalancer"

  load_balancer_type = "application"

  subnets            = data.aws_subnets.default.ids

  security_groups    = [aws_security_group.alb_sg.id]

}



resource "aws_lb_listener" "web_listener" {

  load_balancer_arn = aws_lb.web_alb.arn

  port              = 80

  protocol          = "HTTP"



  default_action {

    type             = "forward"

    target_group_arn = aws_lb_target_group.web_tg.arn

  }

}



output "alb_dns_name" {

  value = aws_lb.web_alb.dns_name

}
