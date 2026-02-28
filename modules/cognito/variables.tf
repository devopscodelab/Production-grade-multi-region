variable "project_name" {
  type = string
}

variable "email" {
  type = string
}

variable "password" {
  type      = string
  sensitive = true
}
