# ----------------------------
# Route53 Hosted Zone
# ----------------------------
resource "aws_route53_zone" "demo_zone" {
  name = "devops-demo.com"

  tags = {
    Name = "DevOps-Demo-Zone"
  }
}

# ----------------------------
# Health Check (Mumbai Primary)
# ----------------------------
resource "aws_route53_health_check" "mumbai_hc" {
  fqdn              = aws_lb.mumbai_alb.dns_name
  port              = 80
  type              = "HTTP"
  resource_path     = "/"
  failure_threshold = 3
  request_interval  = 30
}

# ----------------------------
# Primary Record (Mumbai)
# ----------------------------
resource "aws_route53_record" "primary" {
  zone_id = aws_route53_zone.demo_zone.zone_id
  name    = "devops-demo.com"
  type    = "A"

  set_identifier = "Mumbai-Primary"

  failover_routing_policy {
    type = "PRIMARY"
  }

  alias {
    name                   = aws_lb.mumbai_alb.dns_name
    zone_id                = aws_lb.mumbai_alb.zone_id
    evaluate_target_health = true
  }

  health_check_id = aws_route53_health_check.mumbai_hc.id
}

# ----------------------------
# Secondary Record (Singapore)
# ----------------------------
resource "aws_route53_record" "secondary" {
  zone_id = aws_route53_zone.demo_zone.zone_id
  name    = "devops-demo.com"
  type    = "A"

  set_identifier = "Singapore-Secondary"

  failover_routing_policy {
    type = "SECONDARY"
  }

  alias {
    name                   = aws_lb.singapore_alb.dns_name
    zone_id                = aws_lb.singapore_alb.zone_id
    evaluate_target_health = true
  }
}