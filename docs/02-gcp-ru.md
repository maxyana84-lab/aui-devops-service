# Шаг 2. Google Cloud и запуск инфраструктуры

Все команды ниже выполняются в терминале.
Проще всего выполнять их в Google Cloud Shell (см. 2.2): это терминал прямо в браузере.
Где написано `<...>`, подставь своё значение.

## 2.1. Аккаунт и проект GCP

1. Открой https://console.cloud.google.com и войди Google-аккаунтом.
   Новым аккаунтам дают пробный период с кредитом $300: этого с запасом хватит на задание.
   Нужно будет привязать карту, но в пробном периоде деньги сами не списываются.
2. Сверху слева нажми на выбор проекта → **New project** → имя `aui-devops` → **Create**.
3. Запиши **Project ID** (он показан под именем, например `aui-devops-123456`).

## 2.2. Терминал: Google Cloud Shell (ничего устанавливать не нужно)

Удобнее всего работать прямо в браузере, в **Cloud Shell**: там уже есть
`gcloud`, `kubectl` и `git`, и вход в GCP выполнен автоматически.

1. В консоли GCP нажми значок терминала `>_` справа сверху (**Activate Cloud Shell**).
2. Внизу откроется терминал. Если спросит **Authorize**, нажми **Authorize**.
3. Выполни:

```bash
gcloud config set project <PROJECT_ID>
git clone https://github.com/maxyana84-lab/aui-devops-service.git
cd aui-devops-service
```

Terraform в Cloud Shell нет: вместо него стоит заглушка, которая только печатает
инструкцию по установке (и `apt install` её не убирает). Установи настоящий Terraform
в домашнюю папку (она сохраняется, так что это делается один раз):

```bash
bash scripts/install-terraform.sh
source ~/.bashrc && hash -r
terraform version        # должно показать "Terraform v1.17.3"
```

Файлы в Cloud Shell (в том числе state-файлы Terraform) хранятся в домашней папке и
не пропадают между сессиями. Скачать файл к себе: меню `⋮` в Cloud Shell → **Download**.

<details><summary>Вариант со своим компьютером (если не хочешь Cloud Shell)</summary>

Установи gcloud CLI (https://cloud.google.com/sdk/docs/install), Terraform
(https://developer.hashicorp.com/terraform/install) и
`gcloud components install kubectl gke-gcloud-auth-plugin`, затем:

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project <PROJECT_ID>
git clone https://github.com/maxyana84-lab/aui-devops-service.git
cd aui-devops-service
```
</details>

## 2.3. Включить API (один раз)

В новом проекте нужные сервисы GCP выключены. Включи их (займёт около минуты):

```bash
gcloud services enable cloudresourcemanager.googleapis.com serviceusage.googleapis.com \
  iam.googleapis.com compute.googleapis.com container.googleapis.com
```

## 2.4. Создать кластер (Terraform, этап 1)

```bash
cd terraform/01-gke
cp terraform.tfvars.example terraform.tfvars
# открой terraform.tfvars и впиши свой project_id
terraform init
terraform plan        # показывает, что будет создано
terraform apply       # введи yes. Займёт ~10-15 минут
```

**Скриншот:** вывод `terraform apply` (строка `Apply complete!`) и страницы
Kubernetes Engine → Clusters и VPC network в консоли GCP.

Подключи kubectl к кластеру (команду печатает сам Terraform):

```bash
terraform output -raw get_credentials_command | bash
kubectl get nodes
```

## 2.5. Установить Traefik, cert-manager, Jenkins, мониторинг (этап 2)

```bash
cd ../02-platform
cp terraform.tfvars.example terraform.tfvars
# впиши project_id и свой e-mail (репозиторий maxyana/aui-devops-service уже указан по умолчанию)
terraform init
terraform apply       # ~10 минут
terraform output                          # адреса Jenkins, сервиса и Grafana
terraform output -raw jenkins_admin_password; echo
```

## 2.6. Секреты для Jenkins (токены не попадают ни в Git, ни в Terraform)

Docker Hub (вставь токен, когда терминал попросит; символы видны не будут):

```bash
DH_USER=maxyana; read -s -p "Docker Hub token: " DH_TOKEN; echo
kubectl -n jenkins create secret generic dockerhub \
  --from-literal=username="$DH_USER" --from-literal=password="$DH_TOKEN"
kubectl -n jenkins label secret dockerhub jenkins.io/credentials-type=usernamePassword
unset DH_TOKEN
```

Токен для вебхука GitHub (его же вставишь в GitHub в шаге 2.7):

```bash
WEBHOOK_TOKEN=$(openssl rand -hex 20); echo "$WEBHOOK_TOKEN"
kubectl -n jenkins create secret generic github-webhook-token --from-literal=text="$WEBHOOK_TOKEN"
kubectl -n jenkins label secret github-webhook-token jenkins.io/credentials-type=secretText
```

## 2.7. Вебхук GitHub → Jenkins (запуск CI/CD при merge PR)

1. В репозитории GitHub: **Settings → Webhooks → Add webhook**
2. **Payload URL:** `https://jenkins.<ip>.sslip.io/generic-webhook-trigger/invoke?token=<WEBHOOK_TOKEN>`
3. **Content type:** `application/json`
4. **Which events:** *Let me select individual events* → только **Pull requests**
5. **Add webhook**

## 2.8. Первый запуск

1. Открой Jenkins (`terraform output jenkins_url`), логин `admin`.
2. Там уже есть три задачи: `app-ci-cd`, `app-scale`, `app-inject-file`.
3. Запусти `app-ci-cd` один раз вручную (**Build Now**): так Jenkins запомнит
   триггер вебхука. Дальше он будет запускаться сам при каждом merge PR в `main`.

## Когда всё сдано: удалить ресурсы, чтобы не тратить кредит

```bash
cd terraform/02-platform && terraform destroy
cd ../01-gke && terraform destroy
```
