provider "aws" {
    region = "us-east-1"
  
}
//----------------creacion de los sg
//sg para las instancias
resource "aws_security_group" "SG-EC2" {
    description = "grupo de seguridad para las instancias"
    name = "SG-EC2"
    vpc_id = "vpc-086f0051e99707f6f"
}
//sg para el alb
resource "aws_security_group" "SG-ELB" {
    description = "grupo de seguridad para el alb"
    name = "SG-ELB"
    vpc_id = "vpc-086f0051e99707f6f"
  
}
//------------------reglas de entrada para las instancias
//entrada para el balanceador por http
resource "aws_vpc_security_group_ingress_rule" "entrada_http_instancias" {
    security_group_id = aws_security_group.SG-EC2.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.SG-ELB.id

}
//entrada para ssh (para pruebas)
resource "aws_vpc_security_group_ingress_rule" "entrada_ssh_instancias" {
    security_group_id = aws_security_group.SG-EC2.id
    ip_protocol = "tcp"
    from_port = 22
    to_port = 22
    cidr_ipv4 = "0.0.0.0/0"
  
}
//------------------reglas de salida para las instancias
//salida a internet
resource "aws_vpc_security_group_egress_rule" "salida_internet_instancias" {
    security_group_id = aws_security_group.SG-EC2.id
    ip_protocol = "-1"
    cidr_ipv4 = "0.0.0.0/0"
  
}
//-------------------reglas de entrada para el alb
//necesita que las personas entren a traves de http
resource "aws_vpc_security_group_ingress_rule" "entrada_http_alb" {
    security_group_id = aws_security_group.SG-ELB.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_ipv4 = "0.0.0.0/0"
}
//--------------------reglas de salida para el alb
//necesita conectarse con las instancias
resource "aws_vpc_security_group_egress_rule" "salida_http_alb" {
    security_group_id = aws_security_group.SG-ELB.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.SG-EC2.id
  
}
//creacion de las instancias
resource "aws_instance" "mis_instancias" {
    ami = "ami-00be561c77abfcb70"
    key_name = "mi-primera-llaves-js"
    instance_type = "t2.micro"
    count = 3
    vpc_security_group_ids = [aws_security_group.SG-EC2.id] //-----------------

    tags = {
      Name = "EC2-${count.index+1}"
    }
    user_data = <<-USERDATA
    #!/bin/bash
    dnf install -y git
    git clone https://github.com/edison-89/app-web-cloud.git /tmp/aplicacion
    cp -r /tmp/aplicacion/. /var/www/html/
    sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html
    echo "ok" > /var/www/html/health.html
    USERDATA
  
}

//creacion del alb
resource "aws_lb" "mi_alb" {
    internal = false
    name = "mi-alb"
    load_balancer_type = "application"
    ip_address_type = "ipv4"
    security_groups = [aws_security_group.SG-ELB.id] //-----------------------
    subnets = [
        "subnet-099a8be9337e3a4c6",
        "subnet-02c3ba239e5f8f3fc",
        "subnet-05d075f22b44c328c",
        "subnet-06cfbfee958fec771",
        "subnet-03af8e0e7f31cc10f",
        "subnet-05372cce05fe1c078"
    ]
    tags = {
      Name = "mi-alb"
    }
  
}
//creacion del target group
resource "aws_lb_target_group" "mi_target_group" {
    load_balancing_algorithm_type = "round_robin"
    name = "mi-target-group"
    port = 80
    protocol = "HTTP"
    protocol_version = "HTTP1"
    vpc_id = "vpc-086f0051e99707f6f"
    target_type = "instance"
    tags = {
      Name = "mi-target-group"
    }

    health_check {
        enabled = true
        healthy_threshold = 2
        interval = 30
        matcher = "200"
        path = "/"
        port = 80
        protocol = "HTTP"
        timeout = 5
        unhealthy_threshold = 2
      
    }
  
}
//creacion de la asociacion del target group a las instancias
resource "aws_lb_target_group_attachment" "mi_asociacion" {
    target_group_arn = aws_lb_target_group.mi_target_group.arn
    target_id = aws_instance.mis_instancias[count.index].id
    count = 3
    port = 80

  
}
//creacion del listener
resource "aws_lb_listener" "mi_listener" {
    load_balancer_arn = aws_lb.mi_alb.arn
    port = 80
    protocol = "HTTP"
    default_action {
        type = "forward"
        target_group_arn = aws_lb_target_group.mi_target_group.arn
      
    }
  
}


