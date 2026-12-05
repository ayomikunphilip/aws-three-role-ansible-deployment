# These are the facts Terraform prints when it finishes.
# The database password is NOT listed here on purpose.

output "public_ip" {
  description = "Public IP address of the web server"
  value       = aws_instance.web.public_ip
}

output "admin_user" {
  description = "Username to log in to the server with SSH"
  value       = var.admin_user
}

output "db_host" {
  description = "Address of the MySQL database"
  value       = aws_db_instance.database.address
}

output "db_name" {
  description = "Name of the database"
  value       = aws_db_instance.database.db_name
}
