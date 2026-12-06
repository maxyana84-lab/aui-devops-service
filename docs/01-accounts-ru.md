# Шаг 1. Аккаунты: GitHub и Docker Hub

## A. GitHub (здесь будет лежать весь код)

У тебя уже есть аккаунт GitHub `maxyana84-lab`, поэтому регистрироваться не нужно.

1. Открой https://github.com/new
2. **Repository name:** `aui-devops-assignment`
3. Выбери **Public**.
4. Галочки "Add a README", ".gitignore" и "license" **не ставь**: репозиторий должен быть пустым, код я залью сам.
5. Нажми **Create repository**.
6. Подключи GitHub к Claude: https://claude.ai/connect-github (разреши доступ к этому репозиторию).
7. Напиши мне в чат "репо готово".

> Примечание: в задании сказано отдать *приватный* репозиторий с доступом для devops-assignment@aui.io.
> Мы делаем публичный, как ты решил. Если позже передумаешь, это меняется за минуту:
> Settings → General → Danger Zone → Change visibility.

## B. Docker Hub (сюда Jenkins будет пушить образ)

1. Открой https://hub.docker.com/signup и зарегистрируйся (можно через тот же Google или GitHub).
   Запомни свой **Docker ID** (имя пользователя), он понадобится.
2. Создай репозиторий: https://hub.docker.com/repository/create
   - **Name:** `aui-devops-service`
   - **Visibility:** **Private** (по заданию образ должен лежать в приватном registry;
     в бесплатном плане один приватный репозиторий есть).
   - Нажми **Create**.
3. Создай токен доступа для Jenkins (пароль в Jenkins класть нельзя, это плохая практика):
   - Аватар справа сверху → **Account settings** → **Personal access tokens** → **Generate new token**
   - **Description:** `jenkins`
   - **Access permissions:** `Read & Write`
   - Нажми **Generate** и **сразу скопируй токен** (он показывается один раз).
     Сохрани его у себя, например в менеджере паролей. **Не присылай токен мне в чат:**
     мы положим его в Jenkins Credentials позже, своими руками.
4. Напиши мне свой **Docker ID** (только имя, без токена).

## Что дальше

Когда оба пункта готовы, я залью код в GitHub, и мы перейдём к Google Cloud (GCP):
создание проекта, включение биллинга (есть бесплатные $300 для новых аккаунтов) и установка инструментов.
