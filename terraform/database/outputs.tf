output "db_endpoint" {
  description = "Private DNS endpoint of the DevSync PostgreSQL RDS instance."
  value       = aws_db_instance.postgres.address
}
output "db_port" {
  description = "PostgreSQL listener port."
  value       = aws_db_instance.postgres.port
}
output "db_name" {
  description = "Initial DevSync database name."
  value       = aws_db_instance.postgres.db_name
}
output "db_username" {
  description = "RDS master username."
  value       = aws_db_instance.postgres.username
}
output "db_url" {
  description = "Sensitive PostgreSQL connection URL. Retrieve with terraform output -raw db_url."
  value       = "postgresql://${aws_db_instance.postgres.username}:${urlencode(random_password.db.result)}@${aws_db_instance.postgres.address}:${aws_db_instance.postgres.port}/${aws_db_instance.postgres.db_name}?sslmode=verify-full"
  sensitive   = true
}
output "db_security_group_id" {
  description = "Security group attached to private PostgreSQL RDS."
  value       = aws_security_group.postgres.id
}