# Встановлення та запуск

Стенд запускається з облікового запису звичайного користувача Linux. Контролер, агент та служби розгортання працюють окремими процесами в межах одного хоста. Потрібні Java 21, Python 3 з venv і pip, Git із git-daemon, Bash, curl, OpenSSL, OpenSSH client і server та доступ до PyPI і серверів завантаження Jenkins. На Debian або Ubuntu компоненти OpenSSH постачають пакети `openssh-client` та `openssh-server`. Порти 18081, 18080, 19418, 19001 та 22224 мають бути вільними.

## 1. Підготовка

Виконайте з кореня Git-репозиторію, де гілка `main` містить Jenkinsfile. Для копії із ZIP спочатку виконайте `git init -b main`, `git add .` та `git commit -m "Import LifeDays"`.

```bash
export LAB_DIR="$(mktemp -d)"
export LAB_BIN="$(mktemp -d)"
python3 lab/install.py "$LAB_BIN"
export JENKINS_WAR="$LAB_BIN/jenkins.war"
export PLUGIN_DIR="$LAB_BIN/plugins"
bash lab/start.sh
```

Інсталятор завантажує Jenkins і плагіни за списком у `jenkins-lock.json` та звіряє SHA-256. Залиште термінал відкритим. Скрипт виведе адресу Jenkins і шлях до файлу з одноразово створеним паролем користувача `student`. Для наступного незалежного запуску створіть новий `LAB_DIR`.

## 2. Збірка

1. Відкрийте `http://127.0.0.1:18081` і увійдіть як `student`.
2. Відкрийте **Manage Jenkins → Nodes**. У вузла `agent-linux` має бути один вільний виконавець. Скрипт підключає його через WebSocket.
3. Відкрийте **LifeDays → Build Now**. У **Console Output** перевірте назву агента і підсумок `Finished: SUCCESS`.
4. На сторінці збірки відкрийте **Test Result** і завантажте архів `lifedays.tar.gz`.
5. Перевірте `curl -fsS http://127.0.0.1:18080/health`. Відкрийте `http://127.0.0.1:18080/`, введіть минулу дату та натисніть **Розрахувати**.
6. Щоб завершити демонстрацію, натисніть Ctrl+C у терміналі стенда.

За замовчуванням Git-демон на loopback обслуговує знімок локальної гілки на момент старту. Щоб Jenkins відстежував зміни в опублікованому репозиторії, задайте `export LAB_SCM=https://github.com/MudrovaD/DEVopsMudrova.git` **перед** запуском стенда. Для першого запуску натисніть Build Now. Після цього Jenkins перевірятиме Git приблизно раз на дві хвилини.

## 3. Варіант з окремою ВМ розгортання

В архіві завдання є конфігурації Nginx та systemd. На сервері створіть користувача `deploy`, каталоги `/opt/lifedays/{incoming,releases}` із правом запису для нього та додайте публічний ключ розгортання в його `authorized_keys`. Встановіть Python із venv, Nginx і OpenSSH Server. Скопіюйте `config/lifedays.service` у `/etc/systemd/system/`, виконайте `systemctl daemon-reload`. Використайте `config/nginx.conf` як конфігурацію єдиного default-сайту, перевірте `nginx -t` та перезавантажте конфігурацію Nginx. Дозвольте користувачу deploy через sudoers лише безпарольний перезапуск `/usr/bin/systemctl restart lifedays.service`. Перший реліз створить каталог current та запустить службу.

На агенті задайте `DEPLOY_BASE=/opt/lifedays`, `DEPLOY_URL=http://192.168.56.104` (або власну адресу ВМ) і `DEPLOY_SSH_CONFIG` зі шляхом до клієнтського SSH-конфігу. У ньому визначте Host `lifedays-deploy`, HostName ВМ, User `deploy` та StrictHostKeyChecking yes. Додайте звірений публічний ключ вузла до known_hosts. У Jenkins збережіть відповідний приватний ключ як SSH credential `deploy-ssh`. Для цього варіанта на ВМ залиште LIFEDAYS_SUPERVISOR_CONFIG невстановленою.
