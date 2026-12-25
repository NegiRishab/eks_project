resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "random_id" "final_snapshot" {
  byte_length = 4
}

resource "aws_db_subnet_group" "postgres" {
  name        = "${var.db_identifier}-subnets"
  description = "Private subnet group for DevSync PostgreSQL RDS."
  subnet_ids  = data.terraform_remote_state.networking.outputs.private_subnet_ids
  tags = {
    Name = "${var.db_identifier}-subnets"
  }
}

resource "aws_security_group" "postgres" {
  name        = "${var.db_identifier}-sg"
  description = "Allow PostgreSQL only from the EKS worker-node security group."
  vpc_id      = data.terraform_remote_state.networking.outputs.vpc_id
  tags = {
    Name = "${var.db_identifier}-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "postgres_from_eks_workers" {
  security_group_id            = aws_security_group.postgres.id
  referenced_security_group_id = data.terraform_remote_state.eks.outputs.node_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "Allow PostgreSQL from the DevSync EKS worker nodes."
}

resource "aws_vpc_security_group_egress_rule" "postgres_egress" {
  security_group_id = aws_security_group.postgres.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "Default outbound traffic."
}

resource "aws_db_instance" "postgres" {
  identifier     = var.db_identifier
  engine         = "postgres"
  engine_version = data.aws_rds_engine_version.postgres.version_actual
  instance_class = var.db_instance_class

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result
  port     = 5432

  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = var.db_max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  db_subnet_group_name   = aws_db_subnet_group.postgres.name
  vpc_security_group_ids = [aws_security_group.postgres.id]
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period    = var.backup_retention_period
  copy_tags_to_snapshot      = true
  auto_minor_version_upgrade = true

  deletion_protection       = false
  skip_final_snapshot       = false
  final_snapshot_identifier = "${var.db_identifier}-final-${random_id.final_snapshot.hex}"
  delete_automated_backups  = true

  apply_immediately = true

  tags = {
    Name = var.db_identifier
  }

  depends_on = [
    aws_vpc_security_group_ingress_rule.postgres_from_eks_workers
  ]
}
