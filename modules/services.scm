;; Service and helper definitions for the lightweight desktop config.
;; Imported from system.scm via (use-modules (services)).
;; Reconfigure with: sudo guix system reconfigure -L ~/.config/guix/modules ~/.config/guix/system.scm

(define-module (services)
  #:use-module (srfi srfi-1)
  #:use-module (guix)
  #:use-module (guix gexp)
  #:use-module (gnu)
  #:use-module (gnu services)
  #:use-module (gnu services base)
  #:use-module (gnu services desktop)
  #:use-module (gnu services xorg)
  #:use-module (gnu services sysctl)
  #:use-module (gnu services shepherd)
  #:use-module (gnu services databases)
  #:use-module (gnu packages databases)
  #:use-module (gnu packages window-management)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages haskell-apps)
  #:export (nonguix-authorized-key
            pt-container-service
            keyboard-udev-rule
            base-desktop-services
            pt-postgres-roles
            redis-service
            postgres-service
            increase-inotify-watches
            all-services))

(define nonguix-authorized-key
  (plain-file "nonguix.pub"
              "(public-key
                (ecc
                 (curve Ed25519)
                 (q #C1FD53E5D4CE971933EC50C9F307AE2171A2D3B52C804642A7A35F84F3A4EA98#)
                 )
                )"))

(define pt-container-service
  (simple-service 'pt-container-service
                  shepherd-root-service-type
                  (list
                   (shepherd-service
                    (provision '(practitest)) ;; This is the name you will use with 'herd start ...'
                    (requirement '(networking)) ;; Wait for network before starting
                    (documentation "Runs the specific Guix container script.")
                    ;; Shepherd runs as root by default.
                    ;; We use make-forkexec-constructor to run the executable.
                    (start #~(make-forkexec-constructor
                              '("/gnu/store/l0adc3dcm08rvbisjwq0ws83gxzwh18v-run-container")
                              ;; Optional: Log stdout/stderr to a file
                              #:log-file "/var/log/practitest-container.log"))
                    (stop #~(make-kill-destructor))))))

;; Starts the user's kmonad-blue Shepherd service when the Keychron connects.
;; Matches only the event node (not the parent input device) so RUN fires once,
;; and talks to the user's Shepherd socket directly since udev runs as root.
(define %kmonad-user "moon")
(define %kmonad-uid "1000")

(define keyboard-udev-rule
  (udev-rule
   "90-keychron.rules"
   (string-append
    "ACTION==\"add\", SUBSYSTEM==\"input\", KERNEL==\"event*\", "
    "ATTRS{uniq}==\"6c:93:08:62:b0:d7\", "
    "ATTRS{name}==\"Keychron K6 Pro Keyboard\", "
    "SYMLINK+=\"keychorn\", "
    "RUN+=\"/home/" %kmonad-user "/.guix-home/profile/bin/herd"
    " -s /run/user/" %kmonad-uid "/shepherd/socket"
    " start kmonad-blue\"\n")))

(define base-desktop-services
  (modify-services %desktop-services
		   ;; greetd (below) launches sway directly instead of GDM.
		   (delete gdm-service-type)
		   (guix-service-type config =>
				      (guix-configuration
				       (inherit config)
				       (substitute-urls (append (list "https://substitutes.nonguix.org")
								%default-substitute-urls))
				       (authorized-keys (append (list nonguix-authorized-key)
								%default-authorized-guix-keys))))
		   (udev-service-type
		    config =>
		    (udev-configuration
		     (inherit config)
		     (rules
		      (cons keyboard-udev-rule
			    (cons kmonad
				  (udev-configuration-rules config))))))))

(define pt-postgres-roles
  (service postgresql-role-service-type
           (postgresql-role-configuration
            (roles
             (list (postgresql-role
                    (name "practitest")
		    (create-database? #t)
                    (permissions '(superuser createdb login))))))))

(define redis-service
  (service redis-service-type
           (redis-configuration
             (bind "127.0.0.1")
             (port 6379))))

(define postgres-service
  (service postgresql-service-type
	   (postgresql-configuration
	    (postgresql postgresql-14)
	    ;; (data-directory "/var/lib/postgres/pg-data")
	    (config-file
	     (postgresql-config-file
	      (extra-config '(("listen_addresses" "0.0.0.0")))
	      (hba-file
	       (plain-file "pg_hba.conf"
			   "host all all 0.0.0.0/0 trust\nlocal all all trust")))))))

(define increase-inotify-watches
  (simple-service 'increase-inotify-watches
                  sysctl-service-type
                  '(("fs.inotify.max_user_watches" . "524288"))))

(define all-services
  (append
   base-desktop-services
   (list
    increase-inotify-watches
    ;; Text login on VT7 that starts sway straight away; sway's stderr goes
    ;; to ~/.sway.log so a failed start can be debugged from a TTY.
    (service greetd-service-type
             (greetd-configuration
              (terminals
               (list (greetd-terminal-configuration
                      (terminal-vt "7")
                      (terminal-switch #t)
                      (default-session-command
                       (greetd-agreety-session
                        (command
                         (greetd-user-session
                          (command (file-append bash "/bin/bash"))
                          (command-args
                           (list "-lc"
                                 #~(string-append
                                    "exec " #$sway "/bin/sway"
                                    " 2>\"$HOME/.sway.log\"")))
                          (xdg-session-type "wayland")
                          (extra-env '(("XDG_CURRENT_DESKTOP" . "sway"))))))))))))
    (simple-service 'my-ibus-ch-env session-environment-service-type
                    '(("XDG_CURRENT_DESKTOP" . "sway")))
    ;; (service sddm-service-type
    ;;          (sddm-configuration
    ;;           (display-server "wayland")
    ;; 	      (session-command (local-file
    ;;                             "../wayland-session"
    ;;                             #:recursive? #t))))
    (service screen-locker-service-type
             (screen-locker-configuration
               (name "swaylock")
               (program (file-append swaylock "/bin/swaylock"))
               (using-pam? #t)
               (using-setuid? #f)))
    (service bluetooth-service-type
             (bluetooth-configuration
               (auto-enable? #t))))))
