terraform {
  required_providers {
    yandex = {
      source = "yandex-cloud/yandex"
    }
  }
  required_version = ">= 0.13"
}

// Определение переменных, которые нужно будет задать
variable "service_account_key_file" {
  type = string
}

variable "folder_id" {
  type = string
}

provider "yandex" {
  zone = "ru-central1-a"
  service_account_key_file = var.service_account_key_file
}

resource "yandex_vpc_network" "default" {
  folder_id = var.folder_id
}

resource "yandex_vpc_subnet" "default" {
  zone           = "ru-central1-a"
  network_id     = "${yandex_vpc_network.default.id}"
  v4_cidr_blocks = ["10.5.0.0/24"]
  folder_id      = var.folder_id
}

# Диски: 2, по одному на каждый сервер
resource "yandex_compute_disk" "blog_disk" {
  count    = 2
  // name     = "disk-name"
  name     = "disk-blog-web${count.index + 1}"
  type     = "network-ssd"
  zone     = "ru-central1-a"
  image_id = "fd83s8u085j3mq231ago" // идентификатор образа Ubuntu
  folder_id = var.folder_id
  size     = 15

  labels = {
    environment = "test"
    project = "js-fastify-blog"
  }
}

# Виртуальные машины: 2 сервера для горизонтального масштабирования
resource "yandex_compute_instance" "blog_web" {
  count       = 2
  name        = "blog-web${count.index + 1}"
  platform_id = "standard-v1"
  zone        = "ru-central1-a"
  folder_id   = var.folder_id

  resources {
    cores  = 2
    memory = 4
  }

  boot_disk {
    # привязываем каждый сервер к своему диску по индексу
    disk_id = yandex_compute_disk.blog_disk[count.index].id
  }

  network_interface {
    subnet_id = yandex_vpc_subnet.default.id
    # Если нужен публичный IP
    # nat = true
  }

  metadata = {
    "ssh-keys" = "t_admin:${file("~/.ssh/id_ed25519.pub")}"
  }
}