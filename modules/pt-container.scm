;; PractiTest dev container: Postgres 13 + Redis (+ optional RabbitMQ).
;; Module version of ~/code/work/pt-container.scm, so the host system can
;; build it via `container-script' (see pt-container-service in services.scm).

(define-module (pt-container)
  #:use-module (gnu)
  #:use-module (gnu services)
  #:use-module (gnu services base)
  #:use-module (gnu services shepherd)
  #:use-module (gnu services databases)
  #:use-module (gnu system shadow)
  #:use-module (gnu packages admin)
  #:use-module (gnu packages databases)
  #:use-module (gnu packages high-availability) ; rabbitmq
  #:use-module (guix gexp)
  #:export (pt-container-os))

(define pt-postgresql-config
  (postgresql-configuration
   (postgresql postgresql-13)
   (data-directory "/var/lib/postgresql/data")
   (config-file
    (postgresql-config-file
     (extra-config '(("listen_addresses" "0.0.0.0")))
     (hba-file
      (plain-file "pg_hba.conf"
                  "host all all 0.0.0.0/0 trust\nlocal all all trust"))))))

(define pt-postgres-roles
  (service postgresql-role-service-type
           (postgresql-role-configuration
            (roles
             (list (postgresql-role
                    (name "practitest")
                    (create-database? #t)
                    (permissions '(superuser createdb login))))))))

(define pt-redis-config
  (redis-configuration
   (bind "0.0.0.0")
   (port 6379)))

;; Not in the services list yet; add it to pt-services-list to enable.
(define pt-rabbitmq-service
  (simple-service 'pt-rabbitmq shepherd-root-service-type
    (list (shepherd-service
           (provision '(rabbitmq))
           (requirement '(loopback))
           (start #~(make-forkexec-constructor
                     (list #$(file-append rabbitmq "/sbin/rabbitmq-server"))
                     #:environment-variables
                     (list "RABBITMQ_ERLANG_COOKIE=secret"
                           "RABBITMQ_NODENAME=rabbit@localhost"
                           "HOME=/var/lib/rabbitmq")
                     #:user "rabbitmq"
                     #:group "rabbitmq"))
           (stop #~(make-kill-destructor))))))

(define pt-activation
  (simple-service 'pt-activation activation-service-type
                  #~(begin
                      (use-modules (guix build utils))
                      (let ((user (getpwnam "rabbitmq")))
                        (unless user (error "RabbitMQ user missing")))
                      (mkdir-p "/var/lib/rabbitmq/mnesia")
                      (chmod "/var/lib/rabbitmq" #o755)
                      (chown "/var/lib/rabbitmq"
                             (passwd:uid (getpwnam "rabbitmq"))
                             (group:gid (getgrnam "rabbitmq"))))))

(define pt-services-list
  (cons*
   (service postgresql-service-type pt-postgresql-config)
   (service redis-service-type pt-redis-config)
   pt-postgres-roles
   pt-activation
   %base-services))

(define pt-container-os
  (operating-system
    (host-name "pt-container")
    (timezone "Etc/UTC")
    (locale "en_US.utf8")

    (users (cons (user-account
                  (name "rabbitmq")
                  (group "rabbitmq")
                  (system? #t)
                  (comment "RabbitMQ Server User")
                  (home-directory "/var/lib/rabbitmq")
                  (shell (file-append shadow "/sbin/nologin")))
                 %base-user-accounts))

    (groups (cons (user-group (name "rabbitmq") (system? #t))
                  %base-groups))

    (bootloader (bootloader-configuration
                 (bootloader grub-bootloader)
                 (targets '("/dev/null"))))

    (file-systems (list (file-system
                          (mount-point "/")
                          (device "none")
                          (type "tmpfs"))))

    (services pt-services-list)))
