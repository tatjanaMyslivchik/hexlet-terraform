variable "folder_id" {
  description = "ID папки Yandex Cloud, где создаются ресурсы"
  type        = string
}

variable "service_account_key_file" {
  description = "Путь к файлу сервисного аккаунта (JSON)"
  type        = string
  default     = "./key.json"
}

variable "instance_count" {
  description = "Количество веб‑серверов (горизонтальное масштабирование)"
  type        = number
  default     = 2
}

variable "vm_platform_id" {
  description = "Платформа виртуальной машины (например, standard-v3)"
  type        = string
  default     = "standard-v3"
}

variable "vm_cores" {
  description = "Количество ядер CPU"
  type        = number
  default     = 2
}

variable "vm_memory" {
  description = "Объём RAM в ГБ"
  type        = number
  default     = 4
}

variable "disk_size_gb" {
  description = "Размер диска в ГБ"
  type        = number
  default     = 20
}

variable "subnet_id" {
  description = "ID подсети, куда будут помещены ВМ"
  type        = string
}

variable "datadog_api_key" { 
    description = "API-ключ для авторизации в Datadog"
    type = string 
}
variable "datadog_app_key" { 
    description = "Application-ключ для управления ресурсами в Datadog"
    type = string 
}

variable "datadog_api_url" {
  type        = string
  description = "Региональный API URL Datadog (.eu для Европы, .com для США)"
  default     = "https://datadoghq.eu"
}

variable "ssh_public_key" {
  description = "SSH публичный ключ для доступа к ВМ"
  type        = string
}
