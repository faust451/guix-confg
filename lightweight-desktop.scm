;; This is an operating system configuration template
;; for a "desktop" setup without full-blown desktop
;; environments.

(use-modules
 (srfi srfi-1)
 (gnu)
 (gnu services databases)
 (gnu packages databases)
 (gnu services sysctl)
 (gnu services shepherd)
 (gnu packages shells)
 (gnu packages xfce)
 (gnu packages lxde)
 (gnu packages terminals)
 (gnu services sddm)
 (gnu services xorg)
 (gnu packages audio)
 (gnu packages linux)
 (gnu services docker)   ;; <--- 1. Add this import
 (gnu packages docker)
 (gnu home services sound)
 (gnu packages networking)
 (gnu packages freedesktop)
 (gnu packages web-browsers)
 (gnu packages haskell-apps)
 (nongnu packages linux)
 (nongnu system linux-initrd))

(use-service-modules desktop)
(use-package-modules bootloaders certs emacs emacs-xyz ratpoison suckless wm
                     xorg)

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
(define keyboard-udev-rule
  (udev-rule
   "101-annepro.rules"
   (string-append
    "ACTION==\"add\", SUBSYSTEM==\"input\", "
    "ATTRS{phys}==\"04:7b:cb:cb:70:e9\", "
    "ATTRS{name}==\"Keychron K6 Pro Keyboard\", "
    "RUN+=\"/run/setuid-programs/su - moon -c '/home/moon/.guix-home/profile/bin/herd enable kmonad-laptop-service; /home/moon/.guix-home/profile/bin/herd start kmonad-laptop-service'\", "
    "SYMLINK+=\"keychorn\", ")))

(define base-desktop-services
  (modify-services %desktop-services
		   ;; (delete gdm-service-type)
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
	    (postgresql postgresql-13)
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

(define sservices
  (append
   base-desktop-services
   (list
    pt-container-service
    increase-inotify-watches
    (simple-service 'my-ibus-ch-env session-environment-service-type
                    '(("XDG_CURRENT_DESKTOP" . "sway")))
    ;; (service sddm-service-type
    ;;          (sddm-configuration
    ;;           (display-server "wayland")
    ;; 	      (session-command (local-file
    ;;                             "./wayland-session"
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

 
;; (display (length (cdr (cdr sservices))))


(operating-system
 (kernel linux-6.19)
 (initrd microcode-initrd)
 (firmware (list linux-firmware radeon-firmware))
 (kernel-arguments
  (append '("acpi_mask_gpe=0x0b"
	    "acpi.ec_no_wakeup=1"
            "nvme.noacpi=1")
          %default-kernel-arguments))
 (host-name "antelope")
 (timezone "Europe/Kiev")
 (keyboard-layout
  (keyboard-layout "us,ru" #:options '("grp:ctrl_alt_toggle")))
  
 (hosts-file
  ;; Create a /etc/hosts file with aliases for "localhost"
  ;; and "mymachine", as well as for Facebook servers.
  (plain-file "hosts"
              (string-append (local-host-aliases host-name)
			     "")))
 ;; Use the UEFI variant of GRUB with the EFI System
 ;; Partition mounted on /boot/efi.
 (bootloader (bootloader-configuration
              (bootloader grub-efi-bootloader)
              (targets '("/boot/efi"))))

 ;; Assume the target root file system is la
 ;; and the EFI System Partition has UUID 1234-ABCD.
 (file-systems (append
                (list (file-system
		       (device (file-system-label "root"))
		       (mount-point "/")
		       (type "ext4"))
                      (file-system
		       (device (file-system-label "BOOT"))
		       (mount-point "/boot/efi")
		       (type "vfat")))
                %base-file-systems))

 (swap-devices
  (list
   (swap-space
    (target (file-system-label "swap")))))

 (users (cons (user-account
	       (name "moon")
	       (comment "")
	       (shell (file-append zsh "/bin/zsh")) 
	       (group "users")
	       (supplementary-groups '("wheel" "input" "netdev"
				       "audio" "video")))
              %base-user-accounts))

 ;; Add a bunch of window managers; we can choose one at
 ;; the log-in screen with F1.
 (packages (append (list
                    ;; window managers
                    ratpoison i3-wm i3status dmenu
		    stumpwm
		    zsh
		    xfce
		    lxde
		    sway
		    swayidle
		    swaylock
                    hikari
		    cagebreak
		    kmonad
		    velox
		    bluez
		    pipewire
		    wireplumber 
		    blueman
                    ;; terminal emulator
		    xdg-desktop-portal-wlr
		    xdg-desktop-portal
		    pipewire
                    foot
                    ;; for HTTPS access
                    )
                   %base-packages))

 ;; Use the "desktop" services, which include the X11
 ;; log-in service, networking with NetworkManager, and more.
 (services sservices)

 ;; Allow resolution of '.local' host names with mDNS.
 (name-service-switch %mdns-host-lookup-nss))
