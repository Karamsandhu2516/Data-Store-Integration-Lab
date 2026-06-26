variable "aws_region" {
    type = string
    description = "region to deploy resources"
    default = "us-east-1"
}

variable "environment" {
    type = string
    description = "deployment stage"
    default = "dev"
}

variable "db_username" {
    type = string
    description = "username for RDS database"
    default = "dbadmin"
}

variable "db_password" {
     type = string
     description = "password for RDS database"
     sensitive = true   
}

variable "rds_instance" {
  type        = string
  description = "The instance size for the RDS database"
  default     = "db.t3.small" 
}

variable "redis_instance" {
  type        = string
  description = "The instance size for the ElastiCache Redis cluster"
  default     = "cache.t3.small" 
}
