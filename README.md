
# Terraform Infrastructure for js-fastify-blog

Инфраструктура для проекта `js-fastify-blog` (Node.js + Fastify + PostgreSQL) в Yandex Cloud. Реализовано горизонтальное масштабирование веб‑слоя.
подняты 2 веб-сервера (blog-web1, blog-web2) в изолированной сети.

## Архитектура

*   **Yandex VPC Network & Subnet**: изолированная сеть `10.5.0.0/24` для всех ресурсов.
*   **Веб‑серверы (x2)**: `blog-web1`, `blog-web2` (2 vCPU, 4 GB RAM). Масштабирование реализовано через `count = 2` в Terraform.
*   **Диски (x2)**: отдельные `network-ssd` диски для каждого сервера.
*   **SSH**: доступ через ключи, передаваемые через `metadata`.

Цель: подготовить инфраструктуру для деплоя `js-fastify-blog` через Ansible и последующего подключения управляемой БД (Yandex Managed PostgreSQL).

## Как запустить

1.  Установите Terraform и CLI Yandex Cloud.
2.  Создайте сервисный аккаунт и скачайте `key.json`.
3.  Скопируйте `secrets.auto.tfvars.example` в `secrets.auto.tfvars`, заполните своими данными.
4.  Инициализируйте провайдер: `terraform init`
5.  Проверьте план: `terraform plan`
6.  Примените: `terraform apply`

## Важные замечания

*   Файлы `key.json` и `secrets.auto.tfvars` добавлены в `.gitignore`.
*   Для масштабирования достаточно изменить `count = 2` на нужное значение в `main.tf`.
