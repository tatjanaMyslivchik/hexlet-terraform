terraform {
  required_providers {
    yandex = {
      source = "yandex-cloud/yandex",
      version = ">= 0.90.0"
    }

    datadog = {
      source = "DataDog/datadog"
    }
  }
  required_version = ">= 0.13"
}

provider "yandex" {
  zone = "ru-central1-a"
  service_account_key_file = var.service_account_key_file
}

provider "datadog" {
  api_key  = var.datadog_api_key
  app_key  = var.datadog_app_key
  api_url  = var.datadog_api_url
  validate = false
}

resource "yandex_vpc_network" "blog_network" {
  name = "blog-network"
  folder_id = var.folder_id
}

resource "yandex_vpc_subnet" "blog_subnet" {
  name = "blog-subnet"
  zone           = "ru-central1-a"
  network_id     = "${yandex_vpc_network.blog_network.id}"
  v4_cidr_blocks = ["10.5.0.0/24"]
  folder_id      = var.folder_id
}

# Диски: 2, по одному на каждый сервер
resource "yandex_compute_disk" "blog_disk" {
  count    = 2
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
  count       = var.instance_count
  name        = "blog-web${count.index + 1}"
  platform_id = var.vm_platform_id
  zone        = "ru-central1-a"
  folder_id   = var.folder_id

  resources {
    cores  = var.vm_cores
    memory = var.vm_memory
  }

  boot_disk {
    # привязываем каждый сервер к своему диску по индексу
    disk_id = yandex_compute_disk.blog_disk[count.index].id
  }

  network_interface {
    # subnet_id = var.subnet_id
    subnet_id = yandex_vpc_subnet.blog_subnet.id
    # Если нужен публичный IP
    nat = true
  }

  metadata = {
    "ssh-keys" = "t_admin:${var.ssh_public_key}"
  }
}


# resource "datadog_synthetics_test" "blog_check" {
#   count = 2
#   type    = "api"
#   name = "Fastify Blog health check $Server-${count.index + 1} (Terraform)"
#   status  = "live"

# request_definition {
#     method = "GET"
#     url    = "http://${yandex_compute_instance.blog_web[count.index].network_interface.0.nat_ip_address}:8080"
#   }


#   # Локации, откуда Datadog будет проверять сайт (Европа)
#   locations = ["aws:eu-central-1"]

#   # Самое главное: правило проверки статус-кода 200
#   assertion {
#     type     = "statusCode"
#     operator = "is"
#     target   = "200"
#   }

#   options_list {
#     tick_every = 60 # Проверять каждую минуту

#     retry {
#       count    = 2
#       interval = 300
#     }
#   }

#   message = "Сервер в Yandex Cloud упал или не отдает 200!"

#   # Важно: ждём, пока ВМ точно будут созданы
#   depends_on = [yandex_compute_instance.blog_web]
# }




# Бэкенд-группа для балансировщика: добавляем оба сервера
# resource "yandex_lb_backend_group" "blog_bg" {
#   name = "blog-bg"

#   backend {
#     name = "web-backends"
#     # Подтягиваем target_group_id у каждого сервера
#     target_groups = [
#       for inst in yandex_compute_instance.blog_web : inst.target_group_id
#     ]

#     healthcheck {
#       tcp_healthcheck {
#         port = 8080  # Важно: у твоего Fastify приложение на 8080
#       }
#       unhealthy_threshold = 2
#       healthy_threshold   = 2
#     }
#   }
# }



resource "yandex_lb_target_group" "blog_tg" {
  name = "blog-target-group"

  # Пока пустой — заполним чуть позже
  dynamic "target" {
  for_each = yandex_compute_instance.blog_web
  content {
    address   = target.value.network_interface[0].ip_address
    subnet_id = target.value.network_interface[0].subnet_id
  }
}
}

# 2. Network Load Balancer — твой балансировщик
resource "yandex_lb_network_load_balancer" "blog_lb" {
  name = "blog-lb"

  listener {
    name = "http-listener"
    port = 80
    protocol = "tcp"
    target_port = 8080

    # Обязательно: без этого у балансировщика не будет публичного IP
    external_address_spec {
      ip_version = "ipv4"
    }
  }

  # ЕДИНСТВЕННЫЙ правильный блок для NLB: attached_target_group
  attached_target_group {
    target_group_id = yandex_lb_target_group.blog_tg.id

    healthcheck {
      name = "tcp-healthcheck"
      tcp_options {
        port = 8080
      }
      interval             = 2
      timeout              = 1
      healthy_threshold    = 2
      unhealthy_threshold  = 2
    }
  }
}

# Синтетический тест уже НЕ на отдельные сервера, а на балансировщик
locals {
  # Сначала собираем все адреса: слушатель → external_address_spec (set) → address
  all_lb_addresses = flatten([
    for l in yandex_lb_network_load_balancer.blog_lb.listener : [
      for e in l.external_address_spec : e.address
    ]
  ])

  # Теперь берём единственный адрес (у тебя один listener и один адрес)
  lb_public_ip = one(local.all_lb_addresses)
}

resource "datadog_synthetics_test" "blog_check_lb" {
  type   = "api"
  name   = "Fastify Blog health check via Load Balancer (Terraform)"
  status = "live"

  request_definition {
    method = "GET"
    url    = "http://${local.lb_public_ip}:80"
  }

  locations = ["aws:eu-central-1"]

  assertion {
    type     = "statusCode"
    operator = "is"
    target   = 200
  }

  options_list {
    tick_every = 60

    retry {
      count    = 2
      interval = 300
    }
  }

  message = "Load Balancer не отдаёт 200 OK!"

  depends_on = [yandex_lb_network_load_balancer.blog_lb]
}

